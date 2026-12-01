param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = "Stop"
$rows = Import-Csv -LiteralPath (Join-Path $ProjectRoot "translations\ui.csv") -Encoding utf8
function Escape-GdString([string]$value) {
    $value = $value.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
    return '"' + $value + '"'
}
$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add('extends RefCounted')
$lines.Add('')
$lines.Add('## Generated from ui.csv. Rebuild with scripts/generate_translation_catalog.ps1.')
foreach ($locale in @('es', 'en')) {
    $name = if ($locale -eq 'es') { 'ES' } else { 'EN' }
    $lines.Add("const ${name}: Dictionary = {")
    foreach ($row in $rows) {
        if ([string]::IsNullOrWhiteSpace($row.keys)) { continue }
        $value = [string]$row.$locale
        $lines.Add("`t$(Escape-GdString $row.keys): $(Escape-GdString $value),")
    }
    $lines.Add('}')
    $lines.Add('')
}
[IO.File]::WriteAllText((Join-Path $ProjectRoot "translations\TranslationCatalog.gd"), ($lines -join "`n"), [Text.UTF8Encoding]::new($false))