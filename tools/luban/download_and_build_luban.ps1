$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$dotnetDir = Join-Path $scriptDir ".dotnet"
$sourceDir = Join-Path $scriptDir "luban-v4.5.0"
$zipFile = Join-Path $scriptDir "luban-v4.5.0.zip"
$installPs1 = Join-Path $scriptDir "dotnet-install.ps1"
$repoRoot = (Resolve-Path (Join-Path $scriptDir "..\..")).Path
$pythonRoot = Join-Path $repoRoot "tools\python"
$pythonDir = Join-Path $pythonRoot "py312"
$pythonExe = Join-Path $pythonDir "python.exe"

$lubanUrl = "https://gitee.com/focus-creative-games/luban/repository/archive/v4.5.0.zip"
$dotnetInstallUrl = "https://dot.net/v1/dotnet-install.ps1"
$pythonEmbedUrl = "https://www.python.org/ftp/python/3.12.8/python-3.12.8-embed-amd64.zip"
$getPipUrl = "https://bootstrap.pypa.io/get-pip.py"

if (!(Test-Path $dotnetDir)) {
    New-Item -ItemType Directory -Path $dotnetDir | Out-Null
}
if (!(Test-Path $pythonRoot)) {
    New-Item -ItemType Directory -Path $pythonRoot | Out-Null
}

Write-Host "[INFO] download dotnet-install.ps1..."
curl.exe -L $dotnetInstallUrl -o $installPs1
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] download dotnet-install.ps1 failed"
}

Write-Host "[INFO] install local .NET SDK..."
powershell -ExecutionPolicy Bypass -File $installPs1 -Channel 8.0 -InstallDir $dotnetDir
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] install .NET SDK failed"
}

Write-Host "[INFO] download Luban source..."
curl.exe -L $lubanUrl -o $zipFile
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] download Luban source failed"
}

if (Test-Path $sourceDir) {
    Remove-Item -Recurse -Force $sourceDir
}

Write-Host "[INFO] extract Luban source..."
7z x $zipFile "-o$scriptDir" -y | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] extract Luban source failed"
}

Write-Host "[INFO] build Luban.dll..."
$dotnetExe = Join-Path $dotnetDir "dotnet.exe"
& $dotnetExe build (Join-Path $sourceDir "src\Luban.sln") -c Release
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] build Luban failed"
}

# Upstream docs/ is a Docusaurus site; not needed for Luban.dll. Removing it avoids Godot importing images under res://.
$docsDir = Join-Path $sourceDir "docs"
if (Test-Path $docsDir) {
    Remove-Item -Recurse -Force $docsDir
}
$gdignorePath = Join-Path $sourceDir ".gdignore"
[System.IO.File]::WriteAllText($gdignorePath, "")

Write-Host "[DONE] Luban download/build success"

Write-Host "[INFO] setup local Python runtime..."
$pythonZip = Join-Path $pythonRoot "python-3.12.8-embed-amd64.zip"
$getPipFile = Join-Path $pythonDir "get-pip.py"
$pthFile = Join-Path $pythonDir "python312._pth"

curl.exe -L $pythonEmbedUrl -o $pythonZip
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] download embedded Python failed"
}

if (Test-Path $pythonDir) {
    Remove-Item -Recurse -Force $pythonDir
}
New-Item -ItemType Directory -Path $pythonDir | Out-Null
7z x $pythonZip "-o$pythonDir" -y | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] extract embedded Python failed"
}

# Enable site-packages for embedded Python.
$pthText = (Get-Content $pthFile -Raw).Replace("#import site", "import site")
$pthText | Set-Content -Path $pthFile -Encoding UTF8

curl.exe -L $getPipUrl -o $getPipFile
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] download get-pip.py failed"
}

& $pythonExe $getPipFile
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] install pip failed"
}
& $pythonExe -m pip install openpyxl
if ($LASTEXITCODE -ne 0) {
    throw "[ERROR] install openpyxl failed"
}

Write-Host "[DONE] local Python + openpyxl ready"
