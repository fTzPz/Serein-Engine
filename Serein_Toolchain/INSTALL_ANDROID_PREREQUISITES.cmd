@echo off
setlocal
where winget >nul 2>&1 || (echo Install Windows App Installer for winget first. & exit /b 1)
winget install --id EclipseAdoptium.Temurin.17.JDK --exact --accept-source-agreements --accept-package-agreements
if errorlevel 1 echo Warning: JDK not installed or is already present.
winget install --id Google.AndroidStudio --exact --accept-source-agreements --accept-package-agreements
if errorlevel 1 echo Warning: Android Studio not installed or is already present.
echo Open Android Studio, complete first-run setup and install Android SDK Command-line Tools.
echo Then run INSTALL_WINDOWS_AND_ANDROID.cmd.
pause
