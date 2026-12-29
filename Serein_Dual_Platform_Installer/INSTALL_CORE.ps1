# Serein Engine native Windows + Android build environment installer.
# Windows 10/11 x64, PowerShell 5.1+, network, Git. It does NOT contain built EXE/APK.
[CmdletBinding()]
param(
  [ValidateSet('InstallWindows','InstallAndroid','InstallBoth','BuildWindows','BuildAndroid','InstallApk','Verify')]
  [string]$Action = 'Verify',
  [string]$ApkPath = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitOperatingSystem) {
  throw 'Run this installer on a Windows 10/11 64-bit PC.'
}
$ToolsRoot = $PSScriptRoot
$ProjectRoot = Split-Path -Path $ToolsRoot -Parent
$Store = Join-Path $ToolsRoot 'installed'
$HaxeHome = Join-Path $Store 'haxe-4.3.7'
$NekoHome = Join-Path $Store 'neko-2.4.1'
$HaxelibHome = Join-Path $Store 'haxelib'
$Downloads = Join-Path $Store 'downloads'
$LibSources = Join-Path $Store 'pinned-sources'
$Logs = Join-Path $ToolsRoot 'logs'
$HaxeExe = Join-Path $HaxeHome 'haxe.exe'
$HaxelibExe = Join-Path $HaxeHome 'haxelib.exe'
New-Item -ItemType Directory -Force -Path $Store,$HaxelibHome,$Downloads,$LibSources,$Logs | Out-Null
$Log = Join-Path $Logs ("$Action-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
function Note([string]$Message) {
  $line = '[' + (Get-Date -Format 's') + '] ' + $Message
  Write-Host $line
  Add-Content -Path $Log -Value $line -Encoding UTF8
}
function Run([string]$Exe,[string[]]$Argv) {
  Note ("RUN: " + $Exe + ' ' + ($Argv -join ' '))
  & $Exe @Argv 2>&1 | Tee-Object -FilePath $Log -Append
  if ($LASTEXITCODE -ne 0) { throw "Command failed ($LASTEXITCODE): $Exe" }
}
function Init-HaxeEnv {
  $env:HAXEPATH = $HaxeHome
  $env:HAXELIB_PATH = $HaxelibHome
  $env:NEKOPATH = $NekoHome
  $env:PATH = "$HaxeHome;$NekoHome;$env:PATH"
}
function Require-Project {
  if (!(Test-Path -LiteralPath (Join-Path $ProjectRoot 'Project.xml'))) {
    throw "Project.xml not found in $ProjectRoot. Put Serein_Dual_Platform_Installer folder inside the extracted Serein-Engine project folder."
  }
}
function Ensure-Neko {
  $exe = Join-Path $NekoHome 'neko.exe'
  $dll = Join-Path $NekoHome 'neko.dll'
  if (!(Test-Path $exe) -or !(Test-Path $dll)) {
    $url = 'https://github.com/HaxeFoundation/neko/releases/download/v2-4-1/neko-2.4.1-win64.zip'
    $archive = Join-Path $Downloads 'neko-2.4.1-win64.zip'
    Note 'Installing the Neko x64 runtime required by haxelib.exe.'
    Invoke-WebRequest -Uri $url -OutFile $archive -UseBasicParsing
    $actual = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne '3902933da42320e8bc04dbee07959ee9ff09a7848e9af48072396400cc3618c9') { throw "Neko 2.4.1 checksum mismatch: $actual" }
    $tmp = Join-Path $Downloads 'neko-unpacked'
    Expand-Archive -LiteralPath $archive -DestinationPath $tmp -Force
    $found = Get-ChildItem $tmp -Recurse -File -Filter 'neko.exe' | Select-Object -First 1
    if (!$found) { throw 'Official Neko archive has no neko.exe' }
    New-Item -ItemType Directory -Force $NekoHome | Out-Null
    Copy-Item -Path (Join-Path $found.DirectoryName '*') -Destination $NekoHome -Recurse -Force
  }
  $env:NEKOPATH = $NekoHome
  $env:PATH = "$NekoHome;$env:PATH"
  Run -Exe $exe -Argv @('-version')
}
function Ensure-Haxe {
  Ensure-Neko
  if (!(Test-Path -LiteralPath $HaxeExe) -or !(Test-Path -LiteralPath $HaxelibExe)) {
    Note 'Downloading Haxe 4.3.7 official Windows x64 binaries (checksum verified).'
    $url = 'https://github.com/HaxeFoundation/haxe/releases/download/4.3.7/haxe-4.3.7-win64.zip'
    $expected = '29f7acb0fb9fc66a2b9f6bd9453af3474ccb14ebd9fd0142f351d7311c4010c9'
    $archive = Join-Path $Downloads 'haxe-4.3.7-win64.zip'
    Invoke-WebRequest -Uri $url -OutFile $archive -UseBasicParsing
    $sha=(Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($sha -ne $expected) { throw "Haxe checksum mismatch: $sha" }
    $unpack = Join-Path $Downloads '_haxe_tmp'
    if (Test-Path -LiteralPath $unpack) { Remove-Item $unpack -Force -Recurse }
    Expand-Archive -LiteralPath $archive -DestinationPath $unpack -Force
    $found = Get-ChildItem -Path $unpack -Filter 'haxe.exe' -File -Recurse | Select-Object -First 1
    if (!$found) { throw 'Official Haxe archive did not contain haxe.exe.' }
    New-Item -ItemType Directory -Force -Path $HaxeHome | Out-Null
    Copy-Item -Path (Join-Path $found.DirectoryName '*') -Destination $HaxeHome -Recurse -Force
    Remove-Item $unpack -Recurse -Force
  }
  Init-HaxeEnv
  if (!(Test-Path -LiteralPath $HaxeExe) -or !(Test-Path -LiteralPath $HaxelibExe)) { throw 'Incomplete Haxe binaries.' }
  $version = (& $HaxeExe -version 2>&1 | Out-String).Trim()
  if ($version -ne '4.3.7') { throw "Expected Haxe 4.3.7, got $version" }
  Note "Haxe $version verified"
  Run -Exe $HaxelibExe -Argv @('setup',$HaxelibHome)
  # Install published package metadata and transitive dependencies first;
  # pinned Git checkouts from dependency-lock.json take precedence via haxelib dev later.
  Run -Exe $HaxelibExe -Argv @('install','lime','8.1.2','--always')
  Run -Exe $HaxelibExe -Argv @('install','hxcpp','4.3.2','--always')
  Run -Exe $HaxelibExe -Argv @('install','openfl','9.5.2','--always')
  Run -Exe $HaxelibExe -Argv @('install','flixel','5.6.1','--always')
}
function Ensure-Git {
  $g = Get-Command 'git.exe' -ErrorAction SilentlyContinue
  if ($g) { return $g.Source }
  $candidates=@((Join-Path $env:ProgramFiles 'Git\cmd\git.exe'),(Join-Path ${env:ProgramFiles(x86)} 'Git\cmd\git.exe'))
  foreach($p in $candidates) { if (Test-Path $p) { return $p } }
  $w=Get-Command 'winget.exe' -ErrorAction SilentlyContinue
  if (!$w) { throw 'Git is missing. Install Git for Windows from https://git-scm.com/download/win then rerun.' }
  Note 'Installing Git for Windows using winget.'
  Run -Exe $w.Source -Argv @('install','--exact','--id','Git.Git','--accept-package-agreements','--accept-source-agreements') | Out-Host
  foreach($p in $candidates) { if (Test-Path $p) { return $p } }
  throw 'Git was installed but was not found; restart Windows and rerun.'
}
function Ensure-ProjectLibraries {
  Require-Project
  $git=Ensure-Git
  if (!(Get-Command 'python.exe' -ErrorAction SilentlyContinue)) { throw 'Python 3.9 or newer is required for library preparation.' }
  Run -Exe 'python' -Argv @('-c','import sys; sys.exit(int(sys.version_info < (3,9)))')
  $lockFile=Join-Path $ProjectRoot 'tools\dependency-lock.json'
  if (!(Test-Path $lockFile)) { throw 'Missing tools/dependency-lock.json. Use the Serein source ZIP.' }
  $lock = Get-Content -LiteralPath $lockFile -Raw | ConvertFrom-Json
  foreach($item in $lock.PSObject.Properties) {
    $name=$item.Name; $v=$item.Value
    $url=[string]$v.url; $sha=[string]$v.commit
    if (!$url.StartsWith('https://github.com/') -or $sha -notmatch '^[a-fA-F0-9]{40}$') { throw "Invalid lock entry for $name" }
    $checkout=Join-Path $LibSources ($name -replace '[^a-zA-Z0-9._-]','_')
    if (!(Test-Path (Join-Path $checkout '.git'))) {
      Run -Exe $git -Argv @('clone','--filter=blob:none','--no-checkout',$url,$checkout)
    }
    $actual = (& $git -C $checkout rev-parse --verify --quiet HEAD | Out-String).Trim()
    $libSource=$checkout
    if ($v.source_subdir -and [string]$v.source_subdir -ne '.') {
      $libSource=Join-Path $checkout ([string]$v.source_subdir)
    }
    $manifest = Join-Path $libSource 'haxelib.json'
    # A --no-checkout clone may already point at the pin with an empty worktree.
    if ($actual -ne $sha -or !(Test-Path -LiteralPath $manifest -PathType Leaf)) {
      Run -Exe $git -Argv @('-C',$checkout,'fetch','--depth','1','origin',$sha)
      Run -Exe $git -Argv @('-c','core.autocrlf=false','-C',$checkout,'checkout','--detach',$sha)
      $actual = (& $git -C $checkout rev-parse --verify HEAD | Out-String).Trim()
      if ($actual -ne $sha) { throw "Git revision mismatch for $name" }
    }
    if ($name -eq 'hxdiscord_rpc') {
      Run -Exe $git -Argv @('-C',$checkout,'submodule','update','--init','--recursive','--depth','1','--','project/rapidjson')
      if (!(Test-Path (Join-Path $checkout 'project/rapidjson/include/rapidjson/document.h'))) { throw 'Missing pinned RapidJSON headers for Discord RPC.' }
    }
    foreach ($patch in $v.patches) {
      $patchedFile = Join-Path $checkout ([string]$patch.file)
      $canonical = [IO.File]::ReadAllText($patchedFile).Replace("`r`n", "`n")
      [IO.File]::WriteAllText($patchedFile, $canonical, [Text.UTF8Encoding]::new($false))
      $actualHash = (Get-FileHash -Algorithm SHA256 $patchedFile).Hash.ToLowerInvariant()
      if ($actualHash -eq [string]$patch.before_sha256) {
        $patchPath = Join-Path $ProjectRoot ([string]$patch.path)
        Run -Exe $git -Argv @('-c', 'core.autocrlf=false', '-C', $checkout, 'apply', '--check', $patchPath)
        Run -Exe $git -Argv @('-c', 'core.autocrlf=false', '-C', $checkout, 'apply', $patchPath)
      } elseif ($actualHash -ne [string]$patch.after_sha256) { throw "Unexpected dependency before patch: $name/$($patch.file)" }
      $canonical = [IO.File]::ReadAllText($patchedFile).Replace("`r`n", "`n")
      [IO.File]::WriteAllText($patchedFile, $canonical, [Text.UTF8Encoding]::new($false))
      if ((Get-FileHash -Algorithm SHA256 $patchedFile).Hash.ToLowerInvariant() -ne [string]$patch.after_sha256) { throw "Dependency patch did not match its lock: $name" }
    }
    if (!(Test-Path -LiteralPath $manifest)) { throw "Missing library manifest: $manifest" }
    $installed = Get-Content -LiteralPath $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($installed.name -ne $name -or $installed.version -ne $v.version) { throw "Library metadata mismatch for $name" }
    if ($name -eq 'lime') {
      Run -Exe 'python' -Argv @((Join-Path $ProjectRoot 'tools/setup_deps.py'),'--lime-native',$checkout,'--archive-cache',(Join-Path $Downloads 'lime-8.1.2-native.zip'))
    }
    Run -Exe $HaxelibExe -Argv @('dev',$name,$libSource)
    Note "Locked library available: $name ($($sha.Substring(0,10)))"
  }
  Run -Exe 'python' -Argv @((Join-Path $ProjectRoot 'tools/patch_flxanimate_context.py'), (Join-Path $LibSources 'flxanimate'))
  $tiled = Join-Path $LibSources 'flixel-addons/flixel/addons/display/FlxTiledSprite.hx'
  if (Test-Path $tiled) {
    $code = [IO.File]::ReadAllText($tiled)
    [IO.File]::WriteAllText($tiled, $code.Replace('getCamerasLegacy()', 'cameras').Replace('path.drawDebugOnCamera(camera)', 'path.drawDebug(camera)'), [Text.UTF8Encoding]::new($false))
  }
  $androidTemplates = Join-Path $LibSources 'lime/templates/android'
  if (Test-Path $androidTemplates) {
    $gradlePropertiesPath = Join-Path $androidTemplates 'template/gradle.properties'
    if (Test-Path $gradlePropertiesPath) {
      $settingsText = [IO.File]::ReadAllText($gradlePropertiesPath)
      foreach ($setting in @(@{ key = 'org.gradle.daemon'; value = 'false' }, @{ key = 'kotlin.compiler.execution.strategy'; value = 'in-process' }, @{ key = 'org.gradle.vfs.watch'; value = 'false' })) {
        $pattern = '(?m)^' + [regex]::Escape($setting.key) + '=.*$'
        $line = $setting.key + '=' + $setting.value
        if ([regex]::IsMatch($settingsText, $pattern)) { $settingsText = [regex]::Replace($settingsText, $pattern, $line) }
        else { $settingsText = $settingsText.TrimEnd() + "`n" + $line + "`n" }
      }
      [IO.File]::WriteAllText($gradlePropertiesPath, $settingsText, [Text.UTF8Encoding]::new($false))
    }
    Get-ChildItem $androidTemplates -Filter '*.gradle.kts' -File -Recurse | ForEach-Object {
      $code = [IO.File]::ReadAllText($_.FullName)
      [IO.File]::WriteAllText($_.FullName, $code.Replace('2.1.0', '2.2.20'), [Text.UTF8Encoding]::new($false))
    }
  }
  Run -Exe $HaxelibExe -Argv @('list')
}
function Find-MSVC {
  $vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
  if (!(Test-Path $vswhere)) { return '' }
  return (& $vswhere -latest -products '*' -requires 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64' -property installationPath 2>$null | Out-String).Trim()
}
function Ensure-MSVC {
  $installPath=Find-MSVC
  if (!$installPath) {
    Note 'Installing Visual Studio 2022 C++ Build Tools (administrative approval needed).'
    $exe=Join-Path $Downloads 'vs_buildtools.exe'
    Invoke-WebRequest -Uri 'https://aka.ms/vs/17/release/vs_buildtools.exe' -OutFile $exe -UseBasicParsing
    $sig=Get-AuthenticodeSignature -LiteralPath $exe
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'Microsoft') { throw 'Microsoft installer signature validation failed.' }
    $args=@('--quiet','--wait','--norestart','--add','Microsoft.VisualStudio.Workload.VCTools','--includeRecommended')
    $p=Start-Process -FilePath $exe -ArgumentList $args -Verb RunAs -Wait -PassThru
    if ($p.ExitCode -notin @(0,3010,1641)) { throw "MSVC installer error: $($p.ExitCode)" }
    if ($p.ExitCode -in @(3010,1641)) { Note 'Please reboot Windows before building.' }
    $installPath=Find-MSVC
    if (!$installPath) { throw 'MSVC not detected: reboot Windows and rerun.' }
  }
  $devCmd=Join-Path $installPath 'Common7\Tools\VsDevCmd.bat'
  if (!(Test-Path $devCmd)) { throw "VsDevCmd.bat not found: $devCmd" }
  Run -Exe 'cmd.exe' -Argv @('/d','/s','/c',('call "'+$devCmd+'" -arch=x64 >nul && where cl.exe >nul'))
  Note "MSVC verified at: $installPath"
}
function Find-Jdk17 {
  if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME 'bin\javac.exe'))) {
    $version=(& (Join-Path $env:JAVA_HOME 'bin\javac.exe') -version 2>&1 | Out-String).Trim()
    if ($version -match '^javac 17\.') { return $env:JAVA_HOME }
  }
  $search=@((Join-Path $env:ProgramFiles 'Eclipse Adoptium'),(Join-Path $env:ProgramFiles 'Java'))
  foreach($parent in $search) {
    if (Test-Path $parent) {
      foreach($d in (Get-ChildItem -LiteralPath $parent -Directory | Sort-Object Name -Descending)) {
        $bin=Join-Path $d.FullName 'bin\javac.exe'
        if (Test-Path $bin) {
          $version=(& $bin -version 2>&1 | Out-String).Trim()
          if ($version -match '^javac 17\.') { return $d.FullName }
        }
      }
    }
  }
  return ''
}
function Ensure-Jdk17 {
  $jdkRoot=Find-Jdk17
  if (!$jdkRoot) {
    $w=Get-Command 'winget.exe' -ErrorAction SilentlyContinue
    if (!$w) { throw 'JDK 17 missing. Install Temurin 17 from https://adoptium.net/ and rerun.' }
    Note 'Installing Temurin JDK 17 with winget (may request administrator approval).'
    Run -Exe $w.Source -Argv @('install','--exact','--id','EclipseAdoptium.Temurin.17.JDK','--accept-package-agreements','--accept-source-agreements')
    $jdkRoot=Find-Jdk17
  }
  if (!$jdkRoot) { throw 'Temurin JDK 17 not found after installation; restart Windows and rerun.' }
  $env:JAVA_HOME=$jdkRoot
  $env:PATH="$jdkRoot\bin;$env:PATH"
  Note "JDK 17 verified at: $jdkRoot"
}
function Ensure-Gradle {
  # source/mobile/include_android.xml explicitly pins gradle-version="8.11.1".
  $GradleHome=Join-Path $Store 'gradle-8.11.1'
  $GradleBat=Join-Path $GradleHome 'bin\gradle.bat'
  if(!(Test-Path $GradleBat)) {
    $url='https://services.gradle.org/distributions/gradle-8.11.1-bin.zip'
    $expected='f397b287023acdba1e9f6fc5ea72d22dd63669d59ed4a289a29b1a76eee151c6'
    $zip=Join-Path $Downloads 'gradle-8.11.1-bin.zip'
    Note 'Downloading Gradle 8.11.1 (approx. 117 MB).'
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    $actual=(Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
    if($actual -ne $expected){throw "Gradle 8.11.1 checksum mismatch: $actual"}
    Expand-Archive -LiteralPath $zip -DestinationPath $Store -Force
  }
  if(!(Test-Path $GradleBat)){throw 'Missing gradle.bat after unpacking official Gradle archive.'}
  $env:GRADLE_HOME=$GradleHome
  $env:PATH="$(Join-Path $GradleHome 'bin');$env:PATH"
  Run -Exe $GradleBat -Argv @('--version')
  Note "Gradle 8.11.1 verified at: $GradleHome"
}
function Ensure-AndroidSDK {
  Ensure-Jdk17
  Ensure-Gradle
  $sdk = if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } elseif ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
  $env:ANDROID_SDK_ROOT=$sdk; $env:ANDROID_HOME=$sdk
  $tools=Join-Path $sdk 'cmdline-tools\latest'
  $manager=Join-Path $tools 'bin\sdkmanager.bat'
  if (!(Test-Path $manager)) {
    New-Item -ItemType Directory -Force -Path $tools | Out-Null
    $url='https://dl.google.com/android/repository/commandlinetools-win-15859902_latest.zip'
    $expected='90ae805d20434428bffcb699c290860f19bb5f66a67e6b330067e3de801fb04a'
    $archive=Join-Path $Downloads 'android-commandlinetools-win-15859902.zip'
    Note 'Downloading official Android command-line tools (approx. 156 MB).'
    Invoke-WebRequest -Uri $url -OutFile $archive -UseBasicParsing
    $actual=(Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected) { throw "Android command-line tools SHA256 mismatch: $actual" }
    $tmp=Join-Path $Downloads 'android-cli-tmp'
    if(Test-Path $tmp){Remove-Item $tmp -Recurse -Force}
    Expand-Archive -LiteralPath $archive -DestinationPath $tmp -Force
    $source=Join-Path $tmp 'cmdline-tools'
    if (!(Test-Path (Join-Path $source 'bin\sdkmanager.bat'))) { throw 'Android command-line tools archive structure unexpected.' }
    Copy-Item -Path (Join-Path $source '*') -Destination $tools -Recurse -Force
    Remove-Item $tmp -Recurse -Force
  }
  if ($env:GITHUB_ACTIONS -eq 'true') {
    # GitHub runners have no interactive console: pre-accept standard SDK licenses.
    # Confirm Android SDK licenses for your own use before enabling CI.
    Note 'GitHub CI: accepting Android SDK licenses non-interactively.'
    (1..40 | ForEach-Object { 'y' }) | & $manager ('--sdk_root=' + $sdk) --licenses
    if ($LASTEXITCODE -ne 0) { throw 'Android SDK license acceptance failed on CI.' }
  } else {
    Note 'Accept the Google Android SDK license prompts in the console (type y when you agree).'
    Run -Exe $manager -Argv @(('--sdk_root=' + $sdk),'--licenses')
  }
  Note 'Installing Android API 36, Build Tools 36.0.0, platform tools, NDK 27.3.13750724.'
  Run -Exe $manager -Argv @(('--sdk_root=' + $sdk),'--install','platforms;android-36','build-tools;36.0.0','platform-tools','ndk;27.3.13750724')
  $ndk=Join-Path $sdk 'ndk\27.3.13750724'
  if(!(Test-Path $ndk)) {throw 'Android NDK installation did not complete.'}
  $env:ANDROID_NDK_ROOT=$ndk
  $env:ANDROID_NDK_HOME=$ndk
  $env:PATH="$(Join-Path $sdk 'platform-tools');$env:PATH"
  # Lime's global configuration refers to stable SDK/NDK paths, not bundled binaries.
  Run -Exe $HaxelibExe -Argv @('run','lime','config','ANDROID_SDK',$sdk)
  Run -Exe $HaxelibExe -Argv @('run','lime','config','ANDROID_NDK_ROOT',$ndk)
  Run -Exe $HaxelibExe -Argv @('run','lime','config','JAVA_HOME',$env:JAVA_HOME)
  Run -Exe $HaxelibExe -Argv @('run','lime','config','ANDROID_SETUP','true')
  Note "Android SDK and NDK verified at: $sdk"
}
function Ensure-DebugKeystore {
  Require-Project
  $dest=Join-Path $ProjectRoot 'android-development.keystore'
  if (!(Test-Path $dest)) {
    Note 'Generating development-only Android keystore referenced by Project.xml.'
    $keytool=Join-Path $env:JAVA_HOME 'bin\keytool.exe'
    Run -Exe $keytool -Argv @('-genkeypair','-keystore',$dest,'-alias','androiddebugkey','-keyalg','RSA','-keysize','2048','-validity','3650','-storepass','android','-keypass','android','-dname','CN=Serein Debug,O=Serein,C=US','-noprompt')
    Note 'Warning: debug keystore is NOT a secure distribution/release signing key.'
  }
}
function Verify-Setup {
  Note "Checking toolchain for project at: $ProjectRoot"
  if(Test-Path $HaxeExe){ Init-HaxeEnv; Run -Exe $HaxeExe -Argv @('-version') } else { Note 'MISSING: Haxe 4.3.7' }
  if(Test-Path $HaxelibExe){ Run -Exe $HaxelibExe -Argv @('list') } else { Note 'MISSING: Haxelib' }
  $vs=Find-MSVC
  if($vs){Note "MSVC found: $vs"} else {Note 'MISSING: MSVC Build Tools'}
  $jdk=Find-Jdk17
  if($jdk){Note "JDK17 found: $jdk"} else {Note 'MISSING: JDK17'}
  $sdk=if($env:ANDROID_SDK_ROOT){$env:ANDROID_SDK_ROOT}else{Join-Path $env:LOCALAPPDATA 'Android\Sdk'}
  if(Test-Path (Join-Path $sdk 'ndk\27.3.13750724')){Note "Android NDK found: $sdk"}else{Note 'MISSING: Android NDK'}
  if(Test-Path (Join-Path $ProjectRoot 'Project.xml')){Note 'Project.xml found'}else{Note 'MISSING: Project.xml (copy installer into source root)'}
  Note 'This check does not prove that the game compiles or launches.'
}
# Only entered from the explicit BuildWindows / BuildAndroid commands.
function Build-PinnedTools {
  foreach ($step in @(@{folder='hxcpp\tools\hxcpp'; file='compile.hxml'}, @{folder='lime\tools'; file='tools.hxml'})) {
    $location = Join-Path $LibSources $step.folder
    if (!(Test-Path (Join-Path $location $step.file))) { throw "Missing tool sources in $location. Run INSTALL_BOTH.cmd first." }
    Push-Location $location
    try { Run -Exe $HaxeExe -Argv @($step.file) }
    finally { Pop-Location }
  }
}
function Build-Target([string]$Target) {
  Require-Project
  if (!(Test-Path $HaxelibExe)) { throw 'Haxe not installed. Run INSTALL_BOTH.cmd first.' }
  Init-HaxeEnv
  if($Target -eq 'windows'){ Ensure-MSVC }
  if($Target -eq 'android') {
    $env:ANDROID_SDK_ROOT=if($env:ANDROID_SDK_ROOT){$env:ANDROID_SDK_ROOT}else{Join-Path $env:LOCALAPPDATA 'Android\Sdk'}
    $env:ANDROID_HOME=$env:ANDROID_SDK_ROOT
    $env:ANDROID_NDK_ROOT=Join-Path $env:ANDROID_SDK_ROOT 'ndk\27.3.13750724'
    $env:ANDROID_NDK_HOME=$env:ANDROID_NDK_ROOT
    Ensure-Jdk17
    $gradleBat=Join-Path $Store 'gradle-8.11.1\bin\gradle.bat'
    if(Test-Path $gradleBat){$env:GRADLE_HOME=Join-Path $Store 'gradle-8.11.1';$env:PATH="$(Join-Path $env:GRADLE_HOME 'bin');$env:PATH"}
    if(!(Test-Path $env:ANDROID_NDK_ROOT)){throw 'Android SDK/NDK missing. Run INSTALL_ANDROID.cmd first.'}
    Ensure-DebugKeystore
  }
  Build-PinnedTools
  $started=Get-Date
  Push-Location $ProjectRoot
  try {
    Note "Starting a real native $Target compilation. This can fail until project Haxe errors are fixed."
    $args=@('run','lime','build',$Target)
    if($Target -eq 'windows'){ $args += '-release' }else{ $args += '-debug' }
    if ($Target -eq 'windows') {
      $windowsObjects = 'export/release/windows/obj'
      & python tools/prepare_windows_resources.py $windowsObjects
      if ($LASTEXITCODE -ne 0) { throw 'Windows version resource generation failed.' }
      # Keep MSVC environment and Lime in the SAME cmd.exe process.
      # A separate VsDevCmd check does not export the toolchain vars to PowerShell.
      $vsPath=Find-MSVC
      if (!$vsPath) { throw 'MSVC not found immediately before compiler launch.' }
      $devCmd=Join-Path $vsPath 'Common7\Tools\VsDevCmd.bat'
      if (!(Test-Path $devCmd)) { throw "Missing $devCmd" }
      $wrapper=Join-Path $Logs 'run_windows_with_msvc.cmd'
      $script=@(
        '@echo off',
        ('call "' + $devCmd + '" -arch=x64 -host_arch=x64'),
        'if errorlevel 1 exit /b 1',
        ('call "' + $HaxelibExe + '" run lime build windows -release -DresourceFile=ApplicationMain.rc'),
        'exit /b %ERRORLEVEL%'
      )
      [System.IO.File]::WriteAllLines($wrapper,$script,(New-Object System.Text.UTF8Encoding($false)))
      & $wrapper 2>&1 | Tee-Object -FilePath (Join-Path $Logs 'windows-compiler.log')
    } else {
      & $HaxelibExe @args 2>&1 | Tee-Object -FilePath (Join-Path $Logs "$Target-compiler.log")
    }
    if($LASTEXITCODE -ne 0){throw "$Target compiler exited with $LASTEXITCODE (see logs/$Target-compiler.log)."}
  } finally { Pop-Location }
  $outDir=Join-Path $ProjectRoot 'export'
  if(!(Test-Path $outDir)){throw 'No export directory after build.'}
  $extension=if($Target -eq 'windows'){'.exe'}else{'.apk'}
  $fresh=Get-ChildItem -Path $outDir -File -Recurse | Where-Object {
    $_.Extension -ieq $extension -and $_.LastWriteTime -ge $started.AddSeconds(-5) -and
    (($Target -ne 'windows') -or ($_.Name -ieq 'SereinEngine.exe'))
  }
  if(!$fresh){throw "Build reported success, but no fresh $extension was found under export/."}
  foreach($f in $fresh){Note "New binary found: $($f.FullName) ($($f.Length) bytes)"}
  if($Target -eq 'windows'){Note 'Keep the entire Windows output folder with EXE/assets/DLLs; do not move EXE out alone.'}
  if($Target -eq 'android'){Note 'APK is a locally signed development build; it has not passed Android gameplay tests.'}
}
function Install-Apk {
  if(!$env:ANDROID_SDK_ROOT){$env:ANDROID_SDK_ROOT=Join-Path $env:LOCALAPPDATA 'Android\Sdk'}
  $adb=Join-Path $env:ANDROID_SDK_ROOT 'platform-tools\adb.exe'
  if(!(Test-Path $adb)){throw 'adb.exe missing. Run INSTALL_ANDROID.cmd first.'}
  if(!$ApkPath) {
    $apk=Get-ChildItem -Path (Join-Path $ProjectRoot 'export') -Filter '*.apk' -File -Recurse -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if(!$apk){throw 'No APK found. Run BUILD_ANDROID_APK.cmd first.'}
    $ApkPath=$apk.FullName
  }
  if(!(Test-Path $ApkPath)){throw "APK not found: $ApkPath"}
  Run -Exe $adb -Argv @('devices')
  Note 'Enable USB debugging and confirm phone authorization. adb install will install/update the app.'
  Run -Exe $adb -Argv @('install','-r',$ApkPath)
  Note 'ADB reported installation completed. Test the game manually on the device.'
}
try {
  switch($Action) {
    'InstallWindows' {Ensure-Haxe;Ensure-ProjectLibraries;Ensure-MSVC}
    'InstallAndroid' {Ensure-Haxe;Ensure-ProjectLibraries;Ensure-AndroidSDK;Ensure-DebugKeystore}
    'InstallBoth' {Ensure-Haxe;Ensure-ProjectLibraries;Ensure-MSVC;Ensure-AndroidSDK;Ensure-DebugKeystore}
    'BuildWindows' {Build-Target 'windows'}
    'BuildAndroid' {Build-Target 'android'}
    'InstallApk' {Install-Apk}
    'Verify' {Verify-Setup}
  }
  Note "COMPLETED: $Action"
  Note "Log: $Log"
  exit 0
} catch {
  Note ("FAILED: " + $_.Exception.Message)
  Note 'Inspect the latest log file. This installer has not fabricated a compiled EXE or APK.'
  exit 1
}
