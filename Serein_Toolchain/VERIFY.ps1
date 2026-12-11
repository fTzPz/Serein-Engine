$root=$PSScriptRoot; $home=Join-Path $root 'installed\haxe437'
$env:HAXEPATH=$home; $env:HAXELIB_PATH=Join-Path $root 'installed\haxelib'; $env:PATH="$home;$env:PATH"
$haxe=Join-Path $home 'haxe.exe'; $hl=Join-Path $home 'haxelib.exe'
$info=[ordered]@{host='Windows';haxe_exists=(Test-Path $haxe);haxelib_exists=(Test-Path $hl);haxe_version='not installed';haxelib_list='not installed';android_sdk=$env:ANDROID_SDK_ROOT;java_home=$env:JAVA_HOME}
if(Test-Path $haxe){$info.haxe_version=(& $haxe -version 2>&1|Out-String).Trim()}
if(Test-Path $hl){$info.haxelib_list=(& $hl list 2>&1|Out-String).Trim()}
$info | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $root 'verification.json')
$info | Format-List
if($info.haxe_version -ne '4.3.7'){exit 1}
