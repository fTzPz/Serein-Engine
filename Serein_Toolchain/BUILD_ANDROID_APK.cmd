@echo off
setlocal
call "%~dp0ENV.cmd" || exit /b 1
set "PROJECT=%~dp0.."
if not exist "%PROJECT%\Project.xml" (echo [FAIL] Put Serein_Toolchain beside Project.xml & exit /b 1)
if not defined ANDROID_SDK_ROOT if defined ANDROID_HOME set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
if not defined ANDROID_SDK_ROOT set "ANDROID_SDK_ROOT=%LOCALAPPDATA%\Android\Sdk"
set "ANDROID_HOME=%ANDROID_SDK_ROOT%"
set "ANDROID_NDK_ROOT=%ANDROID_SDK_ROOT%\ndk\27.3.13750724"
set "ANDROID_NDK_HOME=%ANDROID_NDK_ROOT%"
if not exist "%ANDROID_NDK_ROOT%" (echo [FAIL] Android NDK missing; run INSTALL_WINDOWS_AND_ANDROID.cmd & exit /b 1)
if not defined JAVA_HOME (echo [FAIL] JAVA_HOME missing: set to JDK 17 installation & exit /b 1)
cd /d "%PROJECT%"
if not exist "Serein_Toolchain\logs" mkdir "Serein_Toolchain\logs"
haxelib run lime build android -release > "Serein_Toolchain\logs\android-build.log" 2>&1
set "rc=%ERRORLEVEL%"
if not "%rc%"=="0" (echo [FAIL] APK build error: see Serein_Toolchain\logs\android-build.log & exit /b %rc%)
where /r export *.apk
if errorlevel 1 (echo [FAIL] No verified APK file in export & exit /b 1)
echo [OK] APK file found. This does not prove runtime compatibility with mods.
