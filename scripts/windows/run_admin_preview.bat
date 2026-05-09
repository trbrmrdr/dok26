@echo off
setlocal

set "REPO_ROOT=%~dp0..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"
set "ADMIN_DIR=%REPO_ROOT%\server\admin_panel"
set "NODE_DIR=C:\Program Files\nodejs"
set "NPM_CMD=%NODE_DIR%\npm.cmd"

if not exist "%NPM_CMD%" (
  echo npm.cmd was not found at "%NPM_CMD%".
  echo Install Node.js LTS and reopen the terminal.
  exit /b 1
)

set "PATH=%NODE_DIR%;%PATH%"
if "%PORT%"=="" set "PORT=5174"
if "%VITE_ADMIN_API_URL%"=="" set "VITE_ADMIN_API_URL=https://api.dok26.z4m.online/admin-api"

netstat -ano -p tcp | findstr /R /C:":%PORT% .*LISTENING" >nul
if not errorlevel 1 (
  echo Admin panel is already running at http://localhost:%PORT%
  exit /b 0
)

cd /d "%ADMIN_DIR%" || exit /b 1

if not exist "node_modules" (
  echo Installing admin panel dependencies...
  call "%NPM_CMD%" ci || exit /b 1
)

echo Starting admin panel at http://localhost:%PORT%
echo API: %VITE_ADMIN_API_URL%
call "%NPM_CMD%" run dev -- --host 0.0.0.0 --port %PORT%
