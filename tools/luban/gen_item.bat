@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "REPO_ROOT=%SCRIPT_DIR%..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"

call "%SCRIPT_DIR%_resolve_dotnet.bat"
if errorlevel 1 exit /b 1
set "GEN_CLIENT=%REPO_ROOT%\tools\luban\luban-v4.5.0\src\Luban\bin\Release\net8.0\Luban.dll"
set "CONF_FILE=%REPO_ROOT%\tools\luban\item_luban.conf"
set "OUT_DIR=%REPO_ROOT%\tools\luban\generated_item"

set "PYTHON_EXE=%REPO_ROOT%\tools\python\py312\python.exe"
set "MERGE_SCRIPT=%REPO_ROOT%\tools\luban\merge_luban_json_to_item_db.py"
set "SYNC_TRES_SCRIPT=%REPO_ROOT%\tools\luban\sync_item_json_to_tres.py"

if not exist "%GEN_CLIENT%" (
  echo [ERROR] Luban.dll not found: %GEN_CLIENT%
  exit /b 1
)
if not exist "%CONF_FILE%" (
  echo [ERROR] item_luban.conf not found: %CONF_FILE%
  exit /b 1
)
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%PYTHON_EXE%" (
  echo [ERROR] python not found: %PYTHON_EXE%
  exit /b 1
)

echo [INFO] run Luban item export...
"%DOTNET_EXE%" "%GEN_CLIENT%" -t all -d json --conf "%CONF_FILE%" -x outputDataDir="%OUT_DIR%"
if errorlevel 1 (
  echo [ERROR] Luban item export failed
  exit /b 1
)

if not exist "%MERGE_SCRIPT%" (
  echo [ERROR] merge script not found: %MERGE_SCRIPT%
  exit /b 1
)

"%PYTHON_EXE%" "%MERGE_SCRIPT%"
if errorlevel 1 (
  echo [ERROR] merge to item_db.json failed
  exit /b 1
)

if exist "%SYNC_TRES_SCRIPT%" (
  echo [INFO] sync item json to .tres...
  "%PYTHON_EXE%" "%SYNC_TRES_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] sync item to .tres failed
    exit /b 1
  )
)

echo [DONE] Luban item export success
exit /b 0
