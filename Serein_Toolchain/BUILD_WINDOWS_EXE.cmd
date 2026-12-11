@echo off
setlocal
call "%~dp0ENV.cmd" || exit /b 1
set "PROJECT=%~dp0.."
if not exist "%PROJECT%\Project.xml" (echo [FAIL] Put Serein_Toolchain folder beside Project.xml & exit /b 1)
cd /d "%PROJECT%"
if not exist "Serein_Toolchain\logs" mkdir "Serein_Toolchain\logs"
haxelib run lime build windows -release > "Serein_Toolchain\logs\windows-build.log" 2>&1
set "rc=%ERRORLEVEL%"
if not "%rc%"=="0" (echo [FAIL] Windows build error: see Serein_Toolchain\logs\windows-build.log & exit /b %rc%)
where /r export SereinEngine.exe
if errorlevel 1 (echo [FAIL] No verified SereinEngine.exe in export & exit /b 1)
echo [OK] Windows EXE found. Copy entire output bin directory, not just the EXE.
