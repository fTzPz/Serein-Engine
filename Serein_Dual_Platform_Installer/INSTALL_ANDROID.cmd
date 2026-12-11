@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL_CORE.ps1" -Action InstallAndroid %*
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" echo [Serein] ERROR InstallAndroid: read logs for details.
pause
exit /b %RESULT%
