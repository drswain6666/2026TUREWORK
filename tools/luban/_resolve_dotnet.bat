@echo off
REM Requires REPO_ROOT (absolute). Sets DOTNET_EXE for Luban gen_*.bat.
REM Prefer repo-local SDK; fall back to dotnet on PATH if present.

set "DOTNET_EXE=%REPO_ROOT%\tools\luban\.dotnet\dotnet.exe"
if exist "%DOTNET_EXE%" exit /b 0

where dotnet >nul 2>&1
if errorlevel 1 (
  echo [ERROR] dotnet not found.
  echo [ERROR] Missing: tools/luban/.dotnet/dotnet.exe
  echo [HINT] Run: tools\luban\download_and_build_luban.bat
  echo [HINT] Or: git pull if .dotnet was committed for your team.
  echo [HINT] REPO_ROOT=%REPO_ROOT%
  exit /b 1
)

for /f "delims=" %%I in ('where dotnet') do (
  set "DOTNET_EXE=%%I"
  goto _resolve_dotnet_done
)
:_resolve_dotnet_done
echo [WARN] Using dotnet from PATH (local tools/luban/.dotnet missing^).
echo [WARN] DOTNET_EXE=%DOTNET_EXE%
exit /b 0
