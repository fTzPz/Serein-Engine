# Serein Engine Haxe 4.3.7 / Lime 8.1.2 installer for Windows x64.
# Run from inside Serein-Engine/Serein_Toolchain after unpacking the source archive.
param([switch]$AllEngineLibraries,[switch]$Android)
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'
$root=$PSScriptRoot; $inst=Join-Path $root 'installed'; $bin=Join-Path $inst 'haxe437'; $libs=Join-Path $inst 'haxelib'
New-Item -ItemType Directory -Force $inst,$libs,(Join-Path $root 'logs') | Out-Null
function CheckRun([string]$exe,[string[]]$parameters) {
  Write-Host ('RUN '+$exe+' '+($parameters -join ' '))
  & $exe @parameters
  if($LASTEXITCODE -ne 0){ throw "Exit $LASTEXITCODE: $exe $($parameters -join ' ')" }
}
try {
  if(!(Test-Path (Join-Path $bin 'haxe.exe'))){
    $url='https://github.com/HaxeFoundation/haxe/releases/download/4.3.7/haxe-4.3.7-win64.zip'
    $archive=Join-Path $inst 'haxe-4.3.7-win64.zip'
    Write-Host '[Serein] Downloading Haxe 4.3.7 official Windows x64 portable ZIP ...'
    Invoke-WebRequest -Uri $url -OutFile $archive -UseBasicParsing
    $expected='29f7acb0fb9fc66a2b9f6bd9453af3474ccb14ebd9fd0142f351d7311c4010c9'
    $actual=(Get-FileHash -Algorithm SHA256 $archive).Hash.ToLowerInvariant()
    if($actual -ne $expected){ throw "Haxe SHA256 mismatch: $actual" }
    $tmp=Join-Path $inst '_haxe_unpacked'; New-Item -ItemType Directory -Force $tmp,$bin|Out-Null
    Expand-Archive -LiteralPath $archive -DestinationPath $tmp -Force
    $exe=Get-ChildItem $tmp -Filter haxe.exe -File -Recurse|Select-Object -First 1
    if(!$exe){throw 'haxe.exe absent from official ZIP'}
    Copy-Item -Path (Join-Path $exe.Directory.FullName '*') -Destination $bin -Force -Recurse
    Remove-Item -LiteralPath $tmp -Force -Recurse
  }
  $env:HAXEPATH=$bin; $env:HAXELIB_PATH=$libs; $env:PATH="$bin;$env:PATH"
  $haxe=Join-Path $bin 'haxe.exe'; $haxelib=Join-Path $bin 'haxelib.exe'
  if(!(Test-Path $haxelib)){throw 'haxelib.exe absent from Haxe ZIP'}
  $ver=(& $haxe -version 2>&1|Out-String).Trim()
  if($ver -ne '4.3.7'){throw "Wrong Haxe version: $ver"}
  CheckRun $haxelib @('setup',$libs)
  CheckRun $haxelib @('install','lime','8.1.2','--always')
  CheckRun $haxelib @('set','lime','8.1.2')
  if($AllEngineLibraries){
    if(!(Get-Command git -ErrorAction SilentlyContinue)){throw 'Git for Windows is required'}
    $lockPath=Join-Path (Split-Path $root -Parent) 'tools\dependency-lock.json'
    if(!(Test-Path $lockPath)){throw 'Put Serein_Toolchain in Serein-Engine root beside Project.xml and tools/dependency-lock.json'}
    $lock=Get-Content -Raw $lockPath|ConvertFrom-Json
    $names=@('hxcpp','lime','openfl','flixel','flixel-addons','hxp','tink_core','format','hscript-iris','flixel-ui','flxanimate','linc_luajit','hxdiscord_rpc','hxvlc','tjson','funkin.vis','grig.audio','moonchart')
    foreach($name in $names){
      $d=$lock.PSObject.Properties[$name].Value
      if(!$d -or !$d.url -or !$d.commit){throw "Missing lock for $name"}
      $gitArgs=@('git',$name,[string]$d.url,[string]$d.commit)
      if($d.source_subdir -and $d.source_subdir -ne '.'){$gitArgs += [string]$d.source_subdir}
      CheckRun $haxelib $gitArgs
    }
  }
  if($Android){
    & (Join-Path $root 'CONFIGURE_ANDROID.ps1')
    if($LASTEXITCODE -ne 0){throw 'Android SDK configuration failed'}
  }
  CheckRun $haxelib @('list')
  Write-Host '[Serein] Installation completed on this Windows machine; game compilation not yet verified.' -ForegroundColor Green
} catch {
  $msg=($_|Out-String)
  Set-Content -Path (Join-Path $root 'logs\last-install-error.txt') -Value $msg
  Write-Error $msg
  exit 1
}
