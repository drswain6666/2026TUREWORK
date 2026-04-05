@echo off
setlocal
chcp 65001 >nul 2>&1
set "PYTHONUTF8=1"

set "SCRIPT_DIR=%~dp0"
set "REPO_ROOT=%SCRIPT_DIR%..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"
set "PYTHON_EXE=%REPO_ROOT%\tools\python\py312\python.exe"
set "SCRIPT=%REPO_ROOT%\tools\luban\run_all_tres_sync.py"

if not exist "%PYTHON_EXE%" (
  echo [ERROR] python not found: %PYTHON_EXE%
  exit /b 1
)
if not exist "%SCRIPT%" (
  echo [ERROR] script not found: %SCRIPT%
  exit /b 1
)

"%PYTHON_EXE%" "%SCRIPT%"
exit /b %errorlevel%
