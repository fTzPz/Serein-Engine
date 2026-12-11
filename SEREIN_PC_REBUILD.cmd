@echo off
setlocal
cd /d "%~dp0"
echo Serein Engine Windows x64: REBUILD using installed toolchain.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0SEREIN_PC_BUILD.ps1"
set "rc=%ERRORLEVEL%"
if not "%rc%"=="0" echo [FAIL] Read Serein_Toolchain\logs\serein-pc-build.txt and windows-build.log
pause
exit /b %rc%
