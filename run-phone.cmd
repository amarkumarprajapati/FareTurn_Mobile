@echo off
setlocal
set FLUTTER_WINDOWS=false
cd /d "%~dp0"
set "DEV=%USERPROFILE%\BusDev"
set "ANDROID_HOME=%DEV%\android"
set "JAVA_HOME=%DEV%\java\jdk17.0.21_1"
set "PATH=%DEV%\flutter\bin;%ANDROID_HOME%\platform-tools;%JAVA_HOME%\bin;%PATH%"
adb devices -l
for /f "tokens=1" %%i in ('adb -d get-serialno') do (
  call flutter run -d %%i --debug
  exit /b
)
echo Connect one Android phone by USB and accept the USB debugging prompt.
exit /b 1
