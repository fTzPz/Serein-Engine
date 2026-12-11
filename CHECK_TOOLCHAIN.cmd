@echo off
setlocal
cd /d "%~dp0"
set "HAXEPATH=%~dp0installed\haxe-4.3.7"
set "HAXELIB_PATH=%~dp0installed\haxelib"
set "PATH=%HAXEPATH%;%PATH%"
echo === Haxe ===
"%HAXEPATH%\haxe.exe" -version || exit /b 1
echo === Haxelib / Lime / hxcpp ===
"%HAXEPATH%\haxelib.exe" list || exit /b 1
echo === Microsoft Visual Studio C++ toolchain ===
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" (echo MSVC not found & exit /b 1)
for /f "usebackq delims=" %%I in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VSROOT=%%I"
if not defined VSROOT (echo C++ workload not found & exit /b 1)
call "%VSROOT%\Common7\Tools\VsDevCmd.bat" -arch=x64 || exit /b 1
where cl.exe || exit /b 1
cl.exe /Bv || exit /b 1
echo SUCCESS: Toolchain components detected.
pause
