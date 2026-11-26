param(
    [string]$GodotPath = $env:DEATHDOKU_GODOT_EXECUTABLE,
    [string]$DeploymentConfig,
    [ValidateRange(5, 120)]
    [int]$SmokeTimeoutSeconds = 30
)

$ErrorActionPreference = 'Stop'
$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location -LiteralPath $ProjectRoot
$OutputDirectory = Join-Path $ProjectRoot 'export\windows'
$OutputExe = Join-Path $OutputDirectory 'DeathDoku.exe'
$OutputPck = [System.IO.Path]::ChangeExtension($OutputExe, '.pck')
$ExportLog = Join-Path $OutputDirectory 'export-godot.log'
$SmokeRoot = Join-Path $env:TEMP ("deathdoku-windows-smoke-{0}" -f [guid]::NewGuid().ToString('N'))
$SavedEnvironment = @{}
$EnvironmentNames = @(
    'DEATHDOKU_API_BASE',
    'DEATHDOKU_KEYCLOAK_BASE',
    'DEATHDOKU_REALM',
    'DEATHDOKU_CLIENT_ID',
    'DEATHDOKU_HTTP_TIMEOUT_SECONDS',
    'DEATHDOKU_HTTP_REFRESH_MARGIN_SECONDS'
)

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    $GodotCommand = Get-Command godot -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $GodotCommand) {
        $GodotPath = $GodotCommand.Source
    }
}
if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    $GodotPath = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-full\Godot_v4.7.2-stable_win64.exe'
}
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    throw 'Godot 4.7.2 executable not found. Set DEATHDOKU_GODOT_EXECUTABLE or pass -GodotPath.'
}

$GodotVersion = (& $GodotPath --headless --version | Select-Object -First 1).Trim()
if (-not $GodotVersion.StartsWith('4.7.2.')) {
    throw "Expected Godot 4.7.2; found '$GodotVersion'."
}
$TemplatePath = Join-Path $env:APPDATA 'Godot\export_templates\4.7.2.stable\windows_release_x86_64.exe'
if (-not (Test-Path -LiteralPath $TemplatePath -PathType Leaf)) {
    throw "Windows release template missing: $TemplatePath. Install the official Godot 4.7.2 export templates, then rerun."
}

New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
New-Item -ItemType Directory -Path $SmokeRoot -Force | Out-Null
foreach ($Name in $EnvironmentNames) {
    $SavedEnvironment[$Name] = [Environment]::GetEnvironmentVariable($Name, 'Process')
    [Environment]::SetEnvironmentVariable($Name, $null, 'Process')
}

try {
    Write-Host "Exporting Windows x86_64 with Godot $GodotVersion..."
    Remove-Item -LiteralPath $OutputExe, $OutputPck -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $ExportLog -Force -ErrorAction SilentlyContinue
    $ExportArguments = '--headless --editor --verbose --log-file "{0}" --path "." --export-release "Windows Desktop" "export/windows/DeathDoku.exe"' -f $ExportLog
    $ExportProcess = Start-Process -FilePath $GodotPath -ArgumentList $ExportArguments `
        -WorkingDirectory $ProjectRoot -Wait -PassThru -NoNewWindow
    if ($ExportProcess.ExitCode -ne 0) {
        throw "Godot export failed with exit code $($ExportProcess.ExitCode). See $ExportLog."
    }
    if (-not (Test-Path -LiteralPath $OutputExe -PathType Leaf)) {
        throw "Export completed without creating $OutputExe."
    }

    $SmokeExe = Join-Path $SmokeRoot 'DeathDoku.exe'
    Copy-Item -LiteralPath $OutputExe -Destination $SmokeExe
    if (Test-Path -LiteralPath $OutputPck -PathType Leaf) {
        Copy-Item -LiteralPath $OutputPck -Destination (Join-Path $SmokeRoot 'DeathDoku.pck')
    }

    $SmokeUserData = Join-Path $SmokeRoot 'fresh-user-data'
    New-Item -ItemType Directory -Path (Join-Path $SmokeUserData 'logs') -Force | Out-Null
    $SmokeLog = Join-Path $SmokeRoot 'smoke-godot.log'
    $StartInfo = [System.Diagnostics.ProcessStartInfo]::new()
    $StartInfo.FileName = $SmokeExe
    $StartInfo.WorkingDirectory = $SmokeRoot
    $StartInfo.Arguments = '--headless --quit-after 30 --user-data-dir "{0}" --log-file "{1}"' -f $SmokeUserData, $SmokeLog
    $StartInfo.UseShellExecute = $false
    $StartInfo.CreateNoWindow = $true
    $StartInfo.RedirectStandardOutput = $true
    $StartInfo.RedirectStandardError = $true
    $Process = [System.Diagnostics.Process]::new()
    $Process.StartInfo = $StartInfo
    if (-not $Process.Start()) {
        throw 'Could not start the exported Windows build in the clean-profile smoke test.'
    }
    $StdoutTask = $Process.StandardOutput.ReadToEndAsync()
    $StderrTask = $Process.StandardError.ReadToEndAsync()
    $Exited = $Process.WaitForExit($SmokeTimeoutSeconds * 1000)
    if (-not $Exited) {
        try { $Process.Kill() } catch {}
        throw "Clean-profile smoke test timed out after $SmokeTimeoutSeconds seconds."
    }
    $SmokeLogOutput = if (Test-Path -LiteralPath $SmokeLog) { Get-Content -LiteralPath $SmokeLog -Raw } else { '' }
    $SmokeOutput = $StdoutTask.Result + [Environment]::NewLine + $StderrTask.Result + [Environment]::NewLine + $SmokeLogOutput
    if ($Process.ExitCode -ne 0) {
        throw "Clean-profile smoke test failed with exit code $($Process.ExitCode):`n$SmokeOutput"
    }
    if ($SmokeOutput -match '(?i)SCRIPT ERROR|Parse Error|Failed to load resource|ERROR:') {
        throw "Clean-profile smoke test logged an engine or resource error:`n$SmokeOutput"
    }

    if (-not [string]::IsNullOrWhiteSpace($DeploymentConfig)) {
        $ResolvedConfig = (Resolve-Path -LiteralPath $DeploymentConfig).Path
        $ConfigDocument = Get-Content -LiteralPath $ResolvedConfig -Raw | ConvertFrom-Json
        foreach ($RequiredProperty in @('api_base', 'keycloak_base', 'realm', 'client_id')) {
            if ([string]::IsNullOrWhiteSpace([string]$ConfigDocument.$RequiredProperty)) {
                throw "Deployment config is missing '$RequiredProperty': $ResolvedConfig"
            }
        }
        if ($ConfigDocument.api_base -notmatch '^https://' -or $ConfigDocument.keycloak_base -notmatch '^https://') {
            throw 'Deployment API and Keycloak URLs must both use HTTPS.'
        }
        Copy-Item -LiteralPath $ResolvedConfig -Destination (Join-Path $OutputDirectory 'deathdoku.json') -Force
    }

    $SizeMiB = [math]::Round((Get-Item -LiteralPath $OutputExe).Length / 1MB, 1)
    Write-Host "PASS Windows export: $OutputExe ($SizeMiB MiB)"
    Write-Host 'PASS clean-profile smoke: portable files only, new Godot user data, no DEATHDOKU_* overrides.'
    if (-not [string]::IsNullOrWhiteSpace($DeploymentConfig)) {
        Write-Host 'PASS deployment configuration copied beside the Windows executable.'
    }
}
finally {
    foreach ($Name in $EnvironmentNames) {
        [Environment]::SetEnvironmentVariable($Name, $SavedEnvironment[$Name], 'Process')
    }
    if (Test-Path -LiteralPath $SmokeRoot) {
        Remove-Item -LiteralPath $SmokeRoot -Recurse -Force
    }
}
