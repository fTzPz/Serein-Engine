@echo off
setlocal
cd /d "%~dp0"
echo Installing Haxe 4.3.7, Lime 8.1.2, engine libs and Android SDK/NDK.
echo Before this, launch Android Studio once and install SDK Command-line Tools.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL.ps1" -AllEngineLibraries -Android
set "rc=%ERRORLEVEL%"
if not "%rc%"=="0" echo Setup FAILED. See logs\last-install-error.txt
pause
exit /b %rc%
