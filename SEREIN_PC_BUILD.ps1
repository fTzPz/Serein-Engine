# Windows-only Serein Engine 1.0.6 build script. Produces real artifacts only on successful Lime compilation.
param([switch]$Install)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = $PSScriptRoot
$tc = Join-Path $root 'Serein_Toolchain'
$logDir = Join-Path $tc 'logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir 'serein-pc-build.txt'
function Say($s) { Write-Host $s; Add-Content -LiteralPath $log -Value $s -Encoding UTF8 }
function Require-File([string]$p) { if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { throw "Missing required file: $p" } }
try {
  Say ('Serein PC build: ' + (Get-Date -Format o))
  if (-not [Environment]::Is64BitOperatingSystem) { throw 'Windows x64 required' }
  if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'Run this script on Windows' }
  Require-File (Join-Path $root 'Project.xml')
  Require-File (Join-Path $root 'assets/modchart/arrowShape.csv')
  Require-File (Join-Path $root 'assets/modchart/eyeShape.csv')
  $haxeDir = Join-Path $tc 'installed/haxe437'
  $env:HAXEPATH = $haxeDir
  $env:HAXELIB_PATH = Join-Path $tc 'installed/haxelib'
  $env:PATH = "$haxeDir;" + $env:PATH
  $haxe = Join-Path $haxeDir 'haxe.exe'
  $haxelib = Join-Path $haxeDir 'haxelib.exe'
  if ($Install) {
    Say 'Installing Haxe + project haxelibs from pinned lock...'
    & (Join-Path $tc 'INSTALL.ps1') -AllEngineLibraries
    if ($LASTEXITCODE -ne 0) { throw 'Dependency installation failed; see Serein_Toolchain/logs/last-install-error.txt' }
  }
  Require-File $haxe
  Require-File $haxelib
  $v = (& $haxe -version 2>&1 | Out-String).Trim()
  if ($v -ne '4.3.7') { throw "Haxe 4.3.7 required; found $v" }
  Say "Haxe $v"
  $list = (& $haxelib list 2>&1 | Out-String)
  foreach ($name in @('lime','openfl','flixel','hxcpp','linc_luajit','hscript-iris')) {
    if ($list -notmatch ('(?m)^' + [regex]::Escape($name) + ':')) { throw "Missing haxelib: $name. Run SEREIN_PC_FIRST_BUILD.cmd" }
  }
  $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
  if (Test-Path $vswhere) {
    $msvc = (& $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>&1 | Out-String).Trim()
    if (-not $msvc) { throw 'Install Visual Studio 2022 Build Tools: Desktop development with C++' }
    Say "MSVC found: $msvc"
  } else { Say 'WARNING: Cannot verify MSVC. Visual Studio Build Tools with C++ are required.' }
  $started = Get-Date
  $gameLog = Join-Path $logDir 'windows-build.log'
  Say 'Running Lime native Windows release build (real compiler)...'
  Push-Location $root
  try {
    & $haxelib run lime build windows -release *>&1 | Out-File -LiteralPath $gameLog -Encoding utf8
    if ($LASTEXITCODE -ne 0) { throw "Lime returned exit code $LASTEXITCODE. See $gameLog" }
  } finally { Pop-Location }
  $export = Join-Path $root 'export'
  if (-not (Test-Path $export)) { throw 'Lime exited without an export directory' }
  $exes = @(Get-ChildItem -Path $export -Recurse -File -Filter 'SereinEngine.exe' -ErrorAction SilentlyContinue |
            Where-Object { $_.LastWriteTime -ge $started.AddSeconds(-2) })
  if ($exes.Count -ne 1) { throw "Expected one NEW SereinEngine.exe after this build; found $($exes.Count)." }
  $exe = $exes[0]
  Say "Built EXE: $($exe.FullName) ($($exe.Length) bytes)"
  $dist = Join-Path $root 'dist/Serein-Engine-Windows'
  if (Test-Path $dist) { Remove-Item -LiteralPath $dist -Force -Recurse }
  New-Item -ItemType Directory -Force $dist | Out-Null
  Copy-Item -Path (Join-Path $exe.DirectoryName '*') -Destination $dist -Recurse -Force
  if (-not (Test-Path (Join-Path $dist 'SereinEngine.exe'))) { throw 'Staging failed: EXE missing' }
  $zip = Join-Path $root 'dist/Serein-Engine-Windows.zip'
  if (Test-Path $zip) { Remove-Item -LiteralPath $zip -Force }
  Compress-Archive -Path (Join-Path $dist '*') -DestinationPath $zip -CompressionLevel Optimal
  Say "READY: $zip"
  Say 'Note: gameplay and mod compatibility require smoke tests on Windows.'
} catch {
  Say ('BUILD FAILED: ' + $_.Exception.Message)
  Write-Host 'No Windows EXE is being claimed or packaged if compilation failed.' -ForegroundColor Red
  exit 1
}
