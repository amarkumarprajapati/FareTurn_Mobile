@echo off
setlocal
cd /d "%~dp0"
set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "PATH=%ANDROID_HOME%\platform-tools;%USERPROFILE%\BusDev\flutter\bin;%PATH%"
set "FLUTTER_WINDOWS=false"
set "AVD=Medium_Phone_API_37.0"
set "DEVICE="
adb start-server
call :detect
if defined DEVICE goto ready
adb devices | findstr /b "emulator-" >nul
if errorlevel 1 start "" "%ANDROID_HOME%\emulator\emulator.exe" -avd "%AVD%"
echo Waiting for Android to start...
for /l %%n in (1,1,90) do (
  call :detect
  if defined DEVICE goto ready
  powershell.exe -NoProfile -Command "Start-Sleep -Seconds 2"
)
echo Could not find %AVD%. Check Android Studio Device Manager.
adb devices
exit /b 1
:detect
for /f "tokens=1,2" %%a in ('adb devices') do if "%%b"=="device" (
  (
    for /f %%v in ('adb -s %%a shell getprop ro.boot.qemu.avd_name') do if "%%v"=="%AVD%" (
      for /f %%s in ('adb -s %%a shell getprop sys.boot_completed') do if "%%s"=="1" set "DEVICE=%%a"
    )
  )
)
exit /b 0
:ready
echo Running Bus Connect on %DEVICE%
set "ANDROID_HOME=%USERPROFILE%\BusDev\android"
set "API_BASE_URL=https://fareturn.online/v1"
if /i "%~1"=="local" set "API_BASE_URL=http://10.0.2.2:8080/v1"
call flutter run -d %DEVICE% --dart-define=API_BASE_URL=%API_BASE_URL%
exit /b %errorlevel%

