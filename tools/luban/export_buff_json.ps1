$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = (Resolve-Path (Join-Path $scriptDir "..\..")).Path

$dotnetExe = Join-Path $scriptDir ".dotnet\dotnet.exe"
$lubanDll = Join-Path $scriptDir "luban-v4.5.0\src\Luban\bin\Release\net8.0\Luban.dll"
$confFile = Join-Path $repoRoot "tools\luban\luban.conf"
$outputDir = Join-Path $repoRoot "tools\luban\generated"
$finalJsonPath = Join-Path $repoRoot "resources\luban_json\buff_db.json"
$pythonExe = Join-Path $repoRoot "tools\python\py312\python.exe"
$validateScript = Join-Path $scriptDir "validate_buff_tables.py"
$mergeScript = Join-Path $scriptDir "merge_luban_json_to_buff_db.py"
$conflictScript = Join-Path $scriptDir "check_excel_tres_conflicts.py"

if (!(Test-Path $dotnetExe)) {
    throw "[ERROR] dotnet not found: $dotnetExe`nRun tools\luban\download_and_build_luban.bat first."
}
if (!(Test-Path $lubanDll)) {
    throw "[ERROR] Luban.dll not found: $lubanDll`nRun tools\luban\download_and_build_luban.bat first."
}
if (!(Test-Path $confFile)) {
    throw "[ERROR] config not found: $confFile"
}
if (!(Test-Path $outputDir)) {
    New-Item -ItemType Directory -Path $outputDir | Out-Null
}

Write-Host "[INFO] run Luban export..."
& $dotnetExe $lubanDll -t all -d json --conf $confFile -x "outputDataDir=$outputDir"
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] Luban export failed"
}

if (!(Test-Path $pythonExe)) {
    throw "[ERROR] Python runtime not found: $pythonExe"
}
if (Test-Path $validateScript) {
    Write-Host "[INFO] validate excel tables..."
    & $pythonExe $validateScript
    if ($LASTEXITCODE -ne 0) {
        throw "[ERROR] excel validation failed"
    }
}
if (Test-Path $conflictScript) {
    Write-Host "[INFO] check excel/tres conflicts..."
    & $pythonExe $conflictScript
    if ($LASTEXITCODE -ne 0) {
        throw "[ERROR] excel/tres conflict check failed"
    }
}
if (!(Test-Path $mergeScript)) {
    throw "[ERROR] merge script not found: $mergeScript"
}

& $pythonExe $mergeScript
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] merge to buff_db.json failed"
}

Write-Host "[DONE] Luban export success"
Write-Host "[INFO] output dir: $outputDir"
Write-Host "[INFO] updated: $finalJsonPath"
