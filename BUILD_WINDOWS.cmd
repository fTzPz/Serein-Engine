@echo off
setlocal EnableExtensions
cd /d "%~dp0"
if not exist Project.xml (echo [ERROR] Project.xml missing & pause & exit /b 1)
where haxelib >nul 2>&1 || (echo [ERROR] Haxe/haxelib missing. Run INSTALL_LIBRARIES.cmd after installing Haxe. & pause & exit /b 1)
if not exist build-logs mkdir build-logs
haxelib run lime build windows -release > build-logs\windows.log 2>&1
set "CODE=%errorlevel%"
type build-logs\windows.log
if not "%CODE%"=="0" (echo [ERROR] Compilation failed. Send build-logs\windows.log for diagnosis. & pause & exit /b %CODE%)
echo [OK] Lime build reported success. Check export\release\windows\bin for EXE, required libraries and assets.
pause
