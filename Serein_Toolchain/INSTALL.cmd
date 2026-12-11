@echo off
setlocal
cd /d "%~dp0"
echo Installing Haxe 4.3.7, Lime 8.1.2 and all locked Serein Engine libraries.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL.ps1" -AllEngineLibraries
set "rc=%ERRORLEVEL%"
if not "%rc%"=="0" echo Installation FAILED. See logs\last-install-error.txt
pause
exit /b %rc%
