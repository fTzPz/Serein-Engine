@echo off
setlocal
cd /d "%~dp0"
echo Serein Engine Windows x64: FIRST BUILD (downloads Haxe, Lime and locked libraries).
echo Requires Windows 10/11 x64, internet, Git, Visual Studio 2022 C++ Build Tools.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0SEREIN_PC_BUILD.ps1" -Install
set "rc=%ERRORLEVEL%"
if not "%rc%"=="0" echo [FAIL] Read Serein_Toolchain\logs\serein-pc-build.txt and windows-build.log
if "%rc%"=="0" echo [OK] dist\Serein-Engine-Windows.zip created from real compiled EXE
pause
exit /b %rc%
