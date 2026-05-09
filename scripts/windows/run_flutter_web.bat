@echo off
setlocal

set "REPO_ROOT=%~dp0..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"
set "APP_DIR=%REPO_ROOT%\app"
set "FLUTTER_BIN=C:\flutter\bin"
set "FLUTTER_CMD=%FLUTTER_BIN%\flutter.bat"

if not exist "%FLUTTER_CMD%" (
  echo flutter.bat was not found at "%FLUTTER_CMD%".
  echo Install Flutter and reopen the terminal.
  exit /b 1
)

set "PATH=%FLUTTER_BIN%;%PATH%"
cd /d "%APP_DIR%" || exit /b 1

if not exist ".dart_tool" (
  echo Installing Flutter dependencies...
  call "%FLUTTER_CMD%" pub get || exit /b 1
)

call "%FLUTTER_CMD%" run -d chrome
