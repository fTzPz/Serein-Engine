@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL_CORE.ps1" -Action BuildAndroid %*
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" echo [Serein] ERROR BuildAndroid: read logs for details.
pause
exit /b %RESULT%
