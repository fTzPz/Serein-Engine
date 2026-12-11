@echo off
set "HAXEPATH=%~dp0installed\haxe437"
set "HAXELIB_PATH=%~dp0installed\haxelib"
set "PATH=%HAXEPATH%;%PATH%"
if not exist "%HAXEPATH%\haxe.exe" (echo [FAIL] Haxe 4.3.7 not installed here. Run INSTALL.cmd & exit /b 1)
if not exist "%HAXEPATH%\haxelib.exe" (echo [FAIL] haxelib.exe missing & exit /b 1)
exit /b 0
