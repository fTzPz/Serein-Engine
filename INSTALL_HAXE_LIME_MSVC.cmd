@echo off
setlocal
cd /d "%~dp0"
echo Serein Engine: Haxe 4.3.7 + Lime 8.1.2 + hxcpp + Microsoft Visual C++ Build Tools
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0INSTALL_HAXE_LIME_MSVC.ps1"
set "result=%errorlevel%"
if not "%result%"=="0" (echo Installation failed. See logs\install-result.txt) else (echo Installation reported success. Verify with CHECK_TOOLCHAIN.cmd)
pause
exit /b %result%
