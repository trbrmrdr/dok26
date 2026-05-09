@echo off
setlocal

set "REPO_ROOT=%~dp0..\.."
for %%I in ("%REPO_ROOT%") do set "REPO_ROOT=%%~fI"
set "APP_DIR=%REPO_ROOT%\app"
set "FLUTTER_BIN=C:\flutter\bin"
set "FLUTTER_CMD=%FLUTTER_BIN%\flutter.bat"

if "%ANDROID_HOME%"=="" (
  if exist "C:\AndroidSDK\platform-tools\adb.exe" (
    set "ANDROID_HOME=C:\AndroidSDK"
  ) else (
    set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
  )
)
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
set "PLATFORM_TOOLS=%ANDROID_HOME%\platform-tools"
set "ADB_CMD=%PLATFORM_TOOLS%\adb.exe"

if not exist "%FLUTTER_CMD%" (
  echo flutter.bat was not found at "%FLUTTER_CMD%".
  echo Install Flutter and reopen the terminal.
  exit /b 1
)

if not exist "%ADB_CMD%" (
  echo adb.exe was not found at "%ADB_CMD%".
  echo Install Android SDK Platform-Tools first.
  exit /b 1
)

set "PATH=%PLATFORM_TOOLS%;%FLUTTER_BIN%;%PATH%"

"%ADB_CMD%" devices
"%ADB_CMD%" devices | findstr /R /C:"[0-9A-Za-z._:-][ 	]*device$" >nul
if errorlevel 1 (
  echo.
  echo No authorized Android phone found.
  echo Enable Developer options and USB debugging on the phone, connect USB, accept the RSA prompt, then run this file again.
  exit /b 1
)

cd /d "%APP_DIR%" || exit /b 1

if not exist ".dart_tool" (
  echo Installing Flutter dependencies...
  call "%FLUTTER_CMD%" pub get || exit /b 1
)

call "%FLUTTER_CMD%" run -d android
