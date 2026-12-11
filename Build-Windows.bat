@echo off
setlocal
cd /d "%~dp0"
where haxe >nul 2>nul
if errorlevel 1 (
 echo Install Haxe 4.3.6 and Neko 2.4.1, then run this builder again.
 exit /b 1
)
python tools\setup_deps.py
if errorlevel 1 exit /b 1
pushd .haxelib\hxcpp\pinned\tools\hxcpp
haxe compile.hxml
if errorlevel 1 (
 popd
 exit /b 1
)
popd
python tools\test_content.py
if errorlevel 1 exit /b 1
python tools\test_mainmenu.py
if errorlevel 1 exit /b 1
python tools\test_compat.py
if errorlevel 1 exit /b 1
python tools\test_codename.py
if errorlevel 1 exit /b 1
python tools\test_codename_scripts.py
if errorlevel 1 exit /b 1
python tools\test_codename_runtime.py
if errorlevel 1 exit /b 1
python tools\test_codename_audio.py
if errorlevel 1 exit /b 1
python tools\test_codename_architecture.py
if errorlevel 1 exit /b 1
python tools\test_codename_structure.py
if errorlevel 1 exit /b 1
python tools\test_mod_runtime.py
if errorlevel 1 exit /b 1
haxelib run lime build windows -release -64 -DofficialBuild
if errorlevel 1 exit /b 1
copy /Y README_RU.md export\release\windows\bin\ >nul
copy /Y LICENSE export\release\windows\bin\ >nul
copy /Y vendor\SScript-7.7.0\LICENSE export\release\windows\bin\LICENSE-SScript.txt >nul
copy /Y vendor\hscript-improved\LICENSE export\release\windows\bin\LICENSE-hscript-improved.txt >nul
python tools\verify_pslice_plugins.py export\release\windows\bin
if errorlevel 1 exit /b 1
echo EXE: export\release\windows\bin\PsychEngine.exe
endlocal
