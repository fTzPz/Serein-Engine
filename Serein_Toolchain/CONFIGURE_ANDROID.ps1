# Requires Android Studio SDK Manager with cmdline-tools and JDK 17.
$ErrorActionPreference='Stop'
$root=$PSScriptRoot; $haxeBin=Join-Path $root 'installed\haxe437'
$env:HAXEPATH=$haxeBin; $env:HAXELIB_PATH=Join-Path $root 'installed\haxelib'; $env:PATH="$haxeBin;$env:PATH"
$lib=Join-Path $haxeBin 'haxelib.exe'
if(!(Test-Path $lib)){throw 'Install Haxe and Lime first (INSTALL.cmd)'}
if(!$env:ANDROID_SDK_ROOT){
  if($env:ANDROID_HOME){$env:ANDROID_SDK_ROOT=$env:ANDROID_HOME}
  else{$env:ANDROID_SDK_ROOT=Join-Path $env:LOCALAPPDATA 'Android\Sdk'}
}
$env:ANDROID_HOME=$env:ANDROID_SDK_ROOT
if(!(Test-Path $env:ANDROID_SDK_ROOT)){throw 'Android SDK not found. Install Android Studio, open SDK Manager, install SDK and cmdline-tools.'}
$sdkManager=Get-ChildItem (Join-Path $env:ANDROID_SDK_ROOT 'cmdline-tools') -Filter sdkmanager.bat -File -Recurse -ErrorAction SilentlyContinue|Select-Object -First 1
if(!$sdkManager){throw 'Android SDK Command-line Tools (latest) missing: install with Android Studio SDK Manager.'}
if(!$env:JAVA_HOME -or !(Test-Path (Join-Path $env:JAVA_HOME 'bin\javac.exe'))){
  $search=@('C:\Program Files\Eclipse Adoptium','C:\Program Files\Java')
  foreach($p in $search){
    $f=Get-ChildItem $p -Directory -Filter 'jdk-17*' -ErrorAction SilentlyContinue|Select-Object -First 1
    if($f){$env:JAVA_HOME=$f.FullName;break}
  }
}
if(!$env:JAVA_HOME -or !(Test-Path (Join-Path $env:JAVA_HOME 'bin\javac.exe'))){throw 'JDK 17 missing; install Temurin JDK 17 and set JAVA_HOME.'}
$javacVersion=(& (Join-Path $env:JAVA_HOME 'bin\javac.exe') -version 2>&1|Out-String)
if($javacVersion -notmatch '17\.'){throw "Expected JDK 17, got $javacVersion"}
& $sdkManager.FullName ('--sdk_root='+$env:ANDROID_SDK_ROOT) '--install' 'platforms;android-36' 'build-tools;36.0.0' 'platform-tools' 'ndk;27.3.13750724'
if($LASTEXITCODE -ne 0){throw 'SDK Manager install failed. Review licenses and SDK permissions.'}
$ndk=Join-Path $env:ANDROID_SDK_ROOT 'ndk\27.3.13750724'
if(!(Test-Path $ndk)){throw 'NDK 27.3.13750724 missing'}
$env:ANDROID_NDK_ROOT=$ndk; $env:ANDROID_NDK_HOME=$ndk
foreach($pair in @(@('ANDROID_SDK',$env:ANDROID_SDK_ROOT),@('ANDROID_NDK_ROOT',$ndk),@('JAVA_HOME',$env:JAVA_HOME),@('ANDROID_SETUP','true'))){
  & $lib run lime config $pair[0] $pair[1]
  if($LASTEXITCODE -ne 0){throw "Lime config failed for $($pair[0])"}
}
$project=Split-Path $root -Parent
if(Test-Path (Join-Path $project 'Project.xml')){
  $devKey=Join-Path $project 'android-development.keystore'
  if(!(Test-Path $devKey)){
    & (Join-Path $env:JAVA_HOME 'bin\keytool.exe') -genkeypair -keystore $devKey -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 3650 -storepass android -keypass android -dname 'CN=Android Debug,O=Android,C=US' -noprompt
    if($LASTEXITCODE -ne 0){throw 'Cannot create Android debug signing key'}
    Write-Host '[Serein] Local debug signing key created; NOT suitable for release publication.'
  }
}
Write-Host '[Serein] Android SDK/NDK/JDK configured for Lime.' -ForegroundColor Green
