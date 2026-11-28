param(
	[ValidateRange(1024, 65535)]
	[int]$Port = 18180,
	[ValidateRange(5, 600)]
	[int]$TimeoutSeconds = 90,
	[string[]]$AdditionalScript = @()
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$OutputRoot = Join-Path $PSScriptRoot 'out'
$GodotCandidates = @(
	$env:DEATHDOKU_GODOT_EXECUTABLE,
	(Get-Command godot -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source),
	(Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-full\Godot_v4.7.2-stable_win64.exe'),
	(Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe')
) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
$Godot = $GodotCandidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
$ForbiddenPattern = '(?i)SCRIPT ERROR|Invalid assignment|Nonexistent function|Invalid call'
$Failures = 0
$SuiteTimer = [System.Diagnostics.Stopwatch]::StartNew()
$StubProcess = $null
$StubContainerName = ''
$DockerCommand = $null
$InitialUidFiles = @{}
Get-ChildItem -LiteralPath $PSScriptRoot -Recurse -File -Filter '*.gd.uid' | ForEach-Object { $InitialUidFiles[$_.FullName] = $true }
$EnvironmentNames = @('DEATHDOKU_TEST_STUB_BASE', 'DEATHDOKU_API_BASE', 'DEATHDOKU_KEYCLOAK_BASE')
$SavedEnvironment = @{}
foreach ($environmentName in $EnvironmentNames) {
	$SavedEnvironment[$environmentName] = [Environment]::GetEnvironmentVariable($environmentName, 'Process')
}

function ConvertTo-ArgumentString([string[]]$Items) {
	$quoted = foreach ($item in $Items) {
		'"' + ($item -replace '"', '\"') + '"'
	}
	return [string]::Join(' ', $quoted)
}

function Invoke-CapturedProcess([string]$FilePath, [string[]]$Arguments, [int]$Timeout) {
	$info = [System.Diagnostics.ProcessStartInfo]::new()
	$info.FileName = $FilePath
	$info.WorkingDirectory = $ProjectRoot
	$info.Arguments = ConvertTo-ArgumentString $Arguments
	$info.UseShellExecute = $false
	$info.CreateNoWindow = $true
	$info.RedirectStandardOutput = $true
	$info.RedirectStandardError = $true
	$process = [System.Diagnostics.Process]::new()
	$process.StartInfo = $info
	[void]$process.Start()
	$stdoutTask = $process.StandardOutput.ReadToEndAsync()
	$stderrTask = $process.StandardError.ReadToEndAsync()
	$completed = $process.WaitForExit($Timeout * 1000)
	if (-not $completed) {
		try { $process.Kill() } catch {}
		$process.WaitForExit()
	}
	return @{
		TimedOut = -not $completed
		ExitCode = if ($completed) { $process.ExitCode } else { 124 }
		Stdout = $stdoutTask.Result
		Stderr = $stderrTask.Result
	}
}

function Save-RunOutput([string]$Name, [string]$Stdout, [string]$Stderr, [string]$Extra = '') {
	$content = $Stdout + [Environment]::NewLine + $Stderr + [Environment]::NewLine + $Extra
	[System.IO.File]::WriteAllText((Join-Path $OutputRoot ($Name + '.log')), $content, [System.Text.Encoding]::UTF8)
	return $content
}

function Invoke-GodotCheck([string]$Name, [string[]]$GodotArgs, [string]$ExpectedMarker = '') {
	$arguments = @('--headless', '--path', $ProjectRoot, '--log-file', (Join-Path $OutputRoot ($Name + '-godot.log'))) + $GodotArgs
	try {
		$result = Invoke-CapturedProcess $Godot $arguments $TimeoutSeconds
	} catch {
		Write-Host "FAIL $Name - Godot could not start: $($_.Exception.Message)"
		$script:Failures++
		return
	}
	$godotLogPath = Join-Path $OutputRoot ($Name + '-godot.log')
	$godotLog = if (Test-Path -LiteralPath $godotLogPath) { Get-Content -LiteralPath $godotLogPath -Raw } else { '' }
	$allOutput = Save-RunOutput $Name $result.Stdout $result.Stderr $godotLog
	$bad = [regex]::IsMatch($allOutput, $ForbiddenPattern)
	$missingMarker = (-not [string]::IsNullOrEmpty($ExpectedMarker)) -and (-not $allOutput.Contains($ExpectedMarker))
	$failed = $result.TimedOut -or $result.ExitCode -ne 0 -or $bad -or $missingMarker
	if ($failed) {
		$script:Failures++
		$reasons = @()
		if ($result.TimedOut) { $reasons += 'timeout' }
		if ($result.ExitCode -ne 0) { $reasons += "exit $($result.ExitCode)" }
		if ($bad) { $reasons += 'forbidden engine error pattern' }
		if ($missingMarker) { $reasons += "missing final marker '$ExpectedMarker'" }
		Write-Host "FAIL $Name - $($reasons -join ', ') (full output: tests/out/$Name.log)"
	} else {
		Write-Host "PASS $Name - exit 0; output captured (tests/out/$Name.log)"
	}
}

New-Item -ItemType Directory -Path $OutputRoot -Force | Out-Null
$PythonCommand = Get-Command python -ErrorAction SilentlyContinue
if ($null -ne $PythonCommand -and $PythonCommand.Source -like '*\WindowsApps\*') {
	$PythonCommand = $null
}
if ($null -eq $Godot) {
	Write-Host 'Godot executable not found. Set DEATHDOKU_GODOT_EXECUTABLE to its full path.'
	exit 2
}
if ($null -eq $PythonCommand) {
	$DockerCommand = Get-Command docker -ErrorAction SilentlyContinue
	if ($null -eq $DockerCommand) {
		Write-Host 'Python 3 or Docker Desktop with the partidas-service image is required for the local HTTP stub.'
		exit 2
	}
}

try {
	$stubPath = Join-Path $PSScriptRoot 'stub_http.py'
	$stubStdout = Join-Path $OutputRoot 'stub.stdout.log'
	$stubStderr = Join-Path $OutputRoot 'stub.stderr.log'
	$stubArgs = '"{0}" --host 127.0.0.1 --port {1}' -f $stubPath, $Port
	if ($null -ne $PythonCommand) {
		$StubProcess = Start-Process -FilePath $PythonCommand.Source -ArgumentList $stubArgs -WorkingDirectory $ProjectRoot -WindowStyle Hidden -PassThru -RedirectStandardOutput $stubStdout -RedirectStandardError $stubStderr
	} else {
		$StubContainerName = "deathdoku-godot-test-$PID-$Port"
		$testsMount = 'type=bind,source={0},target=/tests,readonly' -f $PSScriptRoot.Replace('\', '/')
		$dockerArgs = @(
			'run', '--rm', '--detach', '--name', $StubContainerName,
			'--publish', "127.0.0.1:${Port}:18180",
			'--mount', $testsMount,
			'--entrypoint', 'python', 'thedeathdoku-partidas-service:latest',
			'/tests/stub_http.py', '--host', '0.0.0.0', '--port', '18180'
		)
		$containerResult = & $DockerCommand.Source @dockerArgs 2>&1
		if ($LASTEXITCODE -ne 0) { throw "Docker could not start the test stub: $containerResult" }
	}
	$stubReady = $false
	$readyTimer = [System.Diagnostics.Stopwatch]::StartNew()
	while ($readyTimer.Elapsed.TotalSeconds -lt 20) {
		if ($null -ne $StubProcess -and $StubProcess.HasExited) { break }
		try {
			Invoke-RestMethod -Uri "http://127.0.0.1:$Port/__state" -TimeoutSec 1 | Out-Null
			$stubReady = $true
			break
		} catch { Start-Sleep -Milliseconds 250 }
	}
	if (-not $stubReady) { throw "HTTP stub did not respond on 127.0.0.1:$Port. See tests/out/stub.stderr.log" }

	$env:DEATHDOKU_TEST_STUB_BASE = "http://127.0.0.1:$Port"
	$env:DEATHDOKU_API_BASE = "http://127.0.0.1:$Port"
	$env:DEATHDOKU_KEYCLOAK_BASE = "http://127.0.0.1:$Port"

	Invoke-GodotCheck 'import' @('--import')
	$scripts = @(
		@{ Path = 'res://tests/audit_classdb.gd'; Name = 'audit_classdb' },
		@{ Path = 'res://tests/verify_logout.gd'; Name = 'verify_logout' },
		@{ Path = 'res://tests/verify_refresh.gd'; Name = 'verify_refresh' },
		@{ Path = 'res://tests/verify_ui_strict.gd'; Name = 'verify_ui_strict' },
		@{ Path = 'res://tests/verify_main_menu.gd'; Name = 'verify_main_menu' },
		@{ Path = 'res://tests/verify_audio_settings.gd'; Name = 'verify_audio_settings' },
		@{ Path = 'res://tests/verify_journal_screens.gd'; Name = 'verify_journal_screens' },
		@{ Path = 'res://tests/verify_case_library.gd'; Name = 'verify_case_library' },
		@{ Path = 'res://tests/verify_case_admin.gd'; Name = 'verify_case_admin' },
		@{ Path = 'res://tests/verify_board.gd'; Name = 'verify_board' },
		@{ Path = 'res://tests/verify_classic.gd'; Name = 'verify_classic' },
		@{ Path = 'res://tests/verify_timed_versus.gd'; Name = 'verify_timed_versus' }
	)
	foreach ($extra in $AdditionalScript) {
		$shortName = [System.IO.Path]::GetFileNameWithoutExtension($extra.Replace('res://', ''))
		$scripts += @{ Path = $extra; Name = $shortName }
	}
	foreach ($test in $scripts) {
		Invoke-GodotCheck $test.Name @('--script', $test.Path) "SUITE OK: $($test.Name)"
	}
} catch {
	$Failures++
	Write-Host "FAIL runner setup - $($_.Exception.Message)"
} finally {
	foreach ($environmentName in $EnvironmentNames) {
		[Environment]::SetEnvironmentVariable($environmentName, $SavedEnvironment[$environmentName], 'Process')
	}
	if ($null -ne $StubProcess -and -not $StubProcess.HasExited) {
		try { Stop-Process -Id $StubProcess.Id -Force -ErrorAction Stop } catch {}
		try { $StubProcess.WaitForExit() } catch {}
	}
	if (-not [string]::IsNullOrEmpty($StubContainerName) -and $null -ne $DockerCommand) {
		try { & $DockerCommand.Source stop $StubContainerName | Out-Null } catch {}
	}
	Get-ChildItem -LiteralPath $PSScriptRoot -Recurse -File -Filter '*.gd.uid' | ForEach-Object {
		if (-not $InitialUidFiles.ContainsKey($_.FullName)) { Remove-Item -LiteralPath $_.FullName -Force }
	}
}

$SuiteTimer.Stop()
Write-Host ("Runner duration: {0:N2} seconds" -f $SuiteTimer.Elapsed.TotalSeconds)
if ($Failures -gt 0) {
	Write-Host "RUNNER FAILED: $Failures failure(s)"
	exit 1
}
Write-Host 'RUNNER OK'
exit 0
