@echo off
setlocal

set "SCRIPT_DIR=%~dp0"
set "REPO_ROOT=%SCRIPT_DIR%..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"

call "%SCRIPT_DIR%_resolve_dotnet.bat"
if errorlevel 1 exit /b 1
set "GEN_CLIENT=%REPO_ROOT%\tools\luban\luban-v4.5.0\src\Luban\bin\Release\net8.0\Luban.dll"
set "CONF_FILE=%REPO_ROOT%\tools\luban\stats_luban.conf"
set "OUT_DIR=%REPO_ROOT%\tools\luban\generated_stats"

set "PYTHON_EXE=%REPO_ROOT%\tools\python\py312\python.exe"
set "VALIDATE_SCRIPT=%REPO_ROOT%\tools\luban\validate_stats_tables.py"
set "MERGE_SCRIPT=%REPO_ROOT%\tools\luban\merge_luban_json_to_stats_db.py"
set "SYNC_TRES_SCRIPT=%REPO_ROOT%\tools\luban\sync_stats_json_to_tres.py"
set "TRES_LEVEL_VALIDATE_SCRIPT=%REPO_ROOT%\tools\luban\validate_stats_tres_level_entries.py"

if not exist "%GEN_CLIENT%" (
  echo [ERROR] Luban.dll not found: %GEN_CLIENT%
  exit /b 1
)
if not exist "%CONF_FILE%" (
  echo [ERROR] stats_luban.conf not found: %CONF_FILE%
  exit /b 1
)
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"
if not exist "%PYTHON_EXE%" (
  echo [ERROR] python not found: %PYTHON_EXE%
  exit /b 1
)

if exist "%VALIDATE_SCRIPT%" (
  echo [INFO] validate stats excel tables...
  "%PYTHON_EXE%" "%VALIDATE_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] stats excel validation failed
    exit /b 1
  )
)

echo [INFO] run Luban stats export...
"%DOTNET_EXE%" "%GEN_CLIENT%" -t all -d json --conf "%CONF_FILE%" -x outputDataDir="%OUT_DIR%"
if errorlevel 1 (
  echo [ERROR] Luban stats export failed
  exit /b 1
)

if not exist "%MERGE_SCRIPT%" (
  echo [ERROR] stats merge script not found: %MERGE_SCRIPT%
  exit /b 1
)

"%PYTHON_EXE%" "%MERGE_SCRIPT%"
if errorlevel 1 (
  echo [ERROR] merge to split db json failed
  exit /b 1
)

if exist "%SYNC_TRES_SCRIPT%" (
  echo [INFO] sync stats excel/json to stats tres...
  "%PYTHON_EXE%" "%SYNC_TRES_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] sync stats to .tres failed
    exit /b 1
  )
)

if exist "%TRES_LEVEL_VALIDATE_SCRIPT%" (
  echo [INFO] validate stats .tres level entries ^(anti-default trap^)...
  "%PYTHON_EXE%" "%TRES_LEVEL_VALIDATE_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] stats .tres level entry validation failed - re-run sync or fix sparse tables
    exit /b 1
  )
)

set "TRES_DB_PARITY_SCRIPT=%REPO_ROOT%\tools\luban\validate_stats_tres_vs_merged_db.py"
if exist "%TRES_DB_PARITY_SCRIPT%" (
  echo [INFO] validate stats .tres vs merged db ^(speed / max_health parity^)...
  "%PYTHON_EXE%" "%TRES_DB_PARITY_SCRIPT%"
  if errorlevel 1 (
    echo [ERROR] stats .tres vs merged db parity failed - re-run sync or refresh luban_json
    exit /b 1
  )
)

echo [DONE] stats export success
exit /b 0
