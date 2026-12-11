@echo off
setlocal
cd /d "%~dp0"
echo Installs all Git-pinned Serein libraries from tools\dependency-lock.json.
echo Copy this folder's files to Serein-Engine project root before running.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL_HAXE_LIME_MSVC.ps1" -InstallProjectLibraries
set "result=%errorlevel%"
pause
exit /b %result%
