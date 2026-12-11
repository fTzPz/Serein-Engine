@echo off
setlocal EnableExtensions
cd /d "%~dp0"
where haxelib >nul 2>&1 || (echo [ERROR] Install Haxe 4.3.7 first: https://haxe.org/download/version/4.3.7/ & exit /b 1)
where git >nul 2>&1 || (echo [ERROR] Install Git for Windows first: https://git-scm.com/downloads/win & exit /b 1)
echo Installing Haxelib dependencies from Project.xml and original setup/windows.bat...
call :pkg hxcpp 4.3.2 || exit /b 1
call :pkg lime 8.1.2 || exit /b 1
call :pkg openfl 9.3.3 || exit /b 1
call :pkg flixel 5.6.1 || exit /b 1
call :pkg flixel-addons 3.2.2 || exit /b 1
call :pkg flixel-tools 1.5.1 || exit /b 1
call :pkg hscript-iris 1.1.3 || exit /b 1
call :pkg tjson 1.4.0 || exit /b 1
call :pkg hxdiscord_rpc 1.2.4 || exit /b 1
call :pkg hxvlc 2.0.1 || exit /b 1
call :pkg flixel-ui 2.6.2 || exit /b 1
call :pkg moonchart 0.5.1 || exit /b 1
haxelib set lime 8.1.2 || exit /b 1
haxelib set openfl 9.3.3 || exit /b 1
call :gitpkg flxanimate https://github.com/Dot-Stuff/flxanimate 768740a56b26aa0c072720e0d1236b94afe68e3e || exit /b 1
call :gitpkg linc_luajit https://github.com/superpowers04/linc_luajit 1906c4a96f6bb6df66562b3f24c62f4c5bba14a7 || exit /b 1
call :gitpkg funkin.vis https://github.com/FunkinCrew/funkVis 22b1ce089dd924f15cdc4632397ef3504d464e90 || exit /b 1
call :gitpkg grig.audio https://gitlab.com/haxe-grig/grig.audio.git cbf91e2180fd2e374924fe74844086aab7891666 || exit /b 1
haxelib run lime setup windows
if errorlevel 1 echo [WARN] Lime setup did not complete. Recheck compiler, SDK and permissions.
echo Dependencies installation commands finished. This does NOT mean the engine compiles.
exit /b 0
:pkg
haxelib install %1 %2 --always
exit /b %errorlevel%
:gitpkg
haxelib git %1 %2 %3
exit /b %errorlevel%
