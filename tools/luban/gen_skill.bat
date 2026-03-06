@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "REPO_ROOT=%SCRIPT_DIR%..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"

set "DOTNET_EXE=%REPO_ROOT%\tools\luban\.dotnet\dotnet.exe"
set "GEN_CLIENT=%REPO_ROOT%\tools\luban\luban-v4.5.0\src\Luban\bin\Release\net8.0\Luban.dll"
set "CONF_FILE=%REPO_ROOT%\tools\luban\skill_luban.conf"
set "OUT_DIR=%REPO_ROOT%\tools\luban\generated_skill"

set "PYTHON_EXE=%REPO_ROOT%\tools\python\py312\python.exe"
set "VALIDATE_SCRIPT=%REPO_ROOT%\tools\luban\validate_skill_tables.py"
set "CHECK_SCRIPT=%REPO_ROOT%\tools\luban\check_excel_skill_tres_conflicts.py"
set "MERGE_SCRIPT=%REPO_ROOT%\tools\luban\merge_luban_json_to_skill_db.py"
set "SYNC_TRES_SCRIPT=%REPO_ROOT%\tools\luban\sync_skill_json_to_tres.py"

if not exist "%DOTNET_EXE%" (
  echo [ERROR] dotnet not found: %DOTNET_EXE%
  exit /b 1
)
if not exist "%GEN_CLIENT%" (
  echo [ERROR] Luban.dll not found: %GEN_CLIENT%
  exit /b 1
)
if not exist "%CONF_FILE%" (
  echo [ERROR] skill_luban.conf not found: %CONF_FILE%
  exit /b 1
)
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%PYTHON_EXE%" (
  echo [ERROR] python not found: %PYTHON_EXE%
  exit /b 1
)

if exist "%VALIDATE_SCRIPT%" (
  echo [INFO] validate skill excel tables...
  "%PYTHON_EXE%" "%VALIDATE_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] skill excel validation failed
    exit /b 1
  )
)

echo [INFO] run Luban skill export...
"%DOTNET_EXE%" "%GEN_CLIENT%" -t all -d json --conf "%CONF_FILE%" -x outputDataDir="%OUT_DIR%"
if errorlevel 1 (
  echo [ERROR] Luban skill export failed
  exit /b 1
)

if exist "%CHECK_SCRIPT%" (
  echo [INFO] check skill excel/tres conflicts...
  "%PYTHON_EXE%" "%CHECK_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] skill excel/tres conflict check failed
    exit /b 1
  )
)

if not exist "%MERGE_SCRIPT%" (
  echo [ERROR] skill merge script not found: %MERGE_SCRIPT%
  exit /b 1
)

"%PYTHON_EXE%" "%MERGE_SCRIPT%"
if errorlevel 1 (
  echo [ERROR] merge to skill_db.json failed
  exit /b 1
)

if exist "%SYNC_TRES_SCRIPT%" (
  echo [INFO] sync skill excel/json to stats tres...
  "%PYTHON_EXE%" "%SYNC_TRES_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] sync skill to .tres failed
    exit /b 1
  )
)

echo [DONE] skill export success
exit /b 0
