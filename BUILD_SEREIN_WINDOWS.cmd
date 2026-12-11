@echo off
setlocal
cd /d "%~dp0"
if not exist "Project.xml" (
  echo Project.xml not found. Copy these installer scripts into Serein-Engine project ROOT.
  pause
  exit /b 1
)
set "HAXEPATH=%~dp0installed\haxe-4.3.7"
set "HAXELIB_PATH=%~dp0installed\haxelib"
set "PATH=%HAXEPATH%;%PATH%"
if not exist "%HAXEPATH%\haxelib.exe" (echo Run INSTALL_HAXE_LIME_MSVC.cmd first & pause & exit /b 1)
if exist "SEREIN_PC_BUILD.ps1" (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0SEREIN_PC_BUILD.ps1"
) else (
  "%HAXEPATH%\haxelib.exe" run lime build windows -release
)
set "rc=%errorlevel%"
if not "%rc%"=="0" echo BUILD FAILED: check compiler output.
pause
exit /b %rc%
