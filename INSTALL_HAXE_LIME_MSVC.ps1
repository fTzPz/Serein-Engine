# Serein Engine: Windows x64 Haxe/Lime/MSVC bootstrapper.
# Haxe is stored beside this script; Visual Studio Build Tools is installed system-wide.
# Requires Windows 10/11 x64, Internet, PowerShell 5.1+, admin approval for MSVC.
param([switch]$InstallProjectLibraries)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Root = $PSScriptRoot
$ToolRoot = Join-Path $Root 'installed'
$HaxeRoot = Join-Path $ToolRoot 'haxe-4.3.7'
$LibRoot = Join-Path $ToolRoot 'haxelib'
$Downloads = Join-Path $ToolRoot 'downloads'
$Logs = Join-Path $Root 'logs'
$LogFile = Join-Path $Logs 'install-result.txt'
New-Item -ItemType Directory -Force -Path $ToolRoot,$LibRoot,$Downloads,$Logs | Out-Null
function Log([string]$msg) { $line = "[$(Get-Date -Format 's')] $msg"; Write-Host $line; Add-Content -LiteralPath $LogFile -Value $line }
function Run([string]$exe,[string[]]$arguments) {
    Log ("RUN: $exe " + ($arguments -join ' '))
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) { throw "Command returned exit code ${LASTEXITCODE}: $exe" }
}
function FindMSVC {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (!(Test-Path -LiteralPath $vswhere)) { return '' }
    $found = (& $vswhere -latest -products '*' -requires 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64' -property installationPath 2>$null | Out-String).Trim()
    return $found
}
try {
    if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitOperatingSystem) {
        throw 'This installer must run on Windows 10/11 x64, not on Linux or Android.'
    }
    Log 'Starting Serein Windows toolchain installation.'
    $haxe = Join-Path $HaxeRoot 'haxe.exe'
    $haxelib = Join-Path $HaxeRoot 'haxelib.exe'
    if (!(Test-Path -LiteralPath $haxe) -or !(Test-Path -LiteralPath $haxelib)) {
        $url='https://github.com/HaxeFoundation/haxe/releases/download/4.3.7/haxe-4.3.7-win64.zip'
        # Pinned by official Scoop Main haxe 4.3.7 recipe.
        $sha256='29f7acb0fb9fc66a2b9f6bd9453af3474ccb14ebd9fd0142f351d7311c4010c9'
        $archive = Join-Path $Downloads 'haxe-4.3.7-win64.zip'
        Log 'Downloading official Haxe 4.3.7...'
        Invoke-WebRequest -Uri $url -OutFile $archive -UseBasicParsing
        $actual=(Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant()
        if ($actual -ne $sha256) { throw "Haxe archive checksum mismatch (SHA256=$actual)" }
        $unpack = Join-Path $Downloads '_haxe_unpacked'
        if (Test-Path -LiteralPath $unpack) { Remove-Item -LiteralPath $unpack -Recurse -Force }
        Expand-Archive -LiteralPath $archive -DestinationPath $unpack -Force
        $found = Get-ChildItem -LiteralPath $unpack -File -Recurse -Filter 'haxe.exe' | Select-Object -First 1
        if (!$found) { throw 'Official archive did not contain haxe.exe' }
        New-Item -ItemType Directory -Force -Path $HaxeRoot | Out-Null
        Copy-Item -Path (Join-Path $found.Directory.FullName '*') -Destination $HaxeRoot -Force -Recurse
        Remove-Item -LiteralPath $unpack -Recurse -Force
    }
    $env:HAXEPATH = $HaxeRoot
    $env:HAXELIB_PATH = $LibRoot
    $env:PATH = "$HaxeRoot;$env:PATH"
    $version = (& $haxe -version 2>&1 | Out-String).Trim()
    if ($version -ne '4.3.7') { throw "Wrong Haxe version: $version" }
    Log "Haxe version: $version"
    Run $haxelib @('setup',$LibRoot)
    Run $haxelib @('install','lime','8.1.2','--always')
    Run $haxelib @('set','lime','8.1.2')
    Run $haxelib @('install','hxcpp','4.3.0','--always')
    Run $haxelib @('set','hxcpp','4.3.0')
    Log 'Haxe + Lime 8.1.2 + hxcpp 4.3.0 available in project-local folder.'

    $vs = FindMSVC
    if (!$vs) {
        $vsUrl='https://aka.ms/vs/17/release/vs_buildtools.exe'
        $vsExe=Join-Path $Downloads 'vs_buildtools.exe'
        Log 'Downloading Microsoft Visual Studio 2022 Build Tools bootstrapper...'
        Invoke-WebRequest -Uri $vsUrl -OutFile $vsExe -UseBasicParsing
        $signature=Get-AuthenticodeSignature -FilePath $vsExe
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'Microsoft') {
            throw 'MSVC bootstrapper is not validly signed by Microsoft; refusing to execute it.'
        }
        Log 'Installing Microsoft C++ Build Tools and Windows SDK (administrator approval required)...'
        $args = @('--quiet','--wait','--norestart','--add','Microsoft.VisualStudio.Workload.VCTools','--includeRecommended')
        $process=Start-Process -FilePath $vsExe -ArgumentList $args -Verb RunAs -Wait -PassThru
        if ($process.ExitCode -notin @(0,3010,1641)) { throw "VS Build Tools installation failed: exit code $($process.ExitCode)" }
        if ($process.ExitCode -in @(3010,1641)) { Log 'Microsoft installer requested a reboot; restart Windows before compiling.' }
        $vs=FindMSVC
        if (!$vs) { throw 'MSVC not yet detected. Restart Windows if requested, then rerun this installer.' }
    }
    Log "MSVC installed: $vs"
    $vsCmd=Join-Path $vs 'Common7\Tools\VsDevCmd.bat'
    if (!(Test-Path -LiteralPath $vsCmd)) { throw "MSVC developer prompt missing: $vsCmd" }
    $testCmd='call "' + $vsCmd + '" -arch=x64 >nul && where cl.exe >nul && cl.exe /Bv'
    & cmd.exe /d /c $testCmd
    if ($LASTEXITCODE -ne 0) { throw 'MSVC compiler cl.exe not available after VsDevCmd.bat initialization.' }
    if ($InstallProjectLibraries) {
        $lockPath = Join-Path $Root 'tools\dependency-lock.json'
        if (!(Test-Path -LiteralPath $lockPath)) { throw 'Project lock not found: copy installer files beside Project.xml and tools/dependency-lock.json' }
        $git=Get-Command git.exe -ErrorAction SilentlyContinue
        if (!$git) { throw 'Git for Windows is required for pinned project libraries: https://git-scm.com/download/win' }
        $lock=Get-Content -LiteralPath $lockPath -Raw | ConvertFrom-Json
        $vendorRoot=Join-Path $ToolRoot 'locked-libs'
        New-Item -ItemType Directory -Force -Path $vendorRoot | Out-Null
        foreach ($entry in $lock.PSObject.Properties) {
            $name=$entry.Name; $info=$entry.Value
            if (!$info.url -or !$info.commit) { throw "Invalid library lock: $name" }
            $checkout = Join-Path $vendorRoot ($name -replace '[^A-Za-z0-9._-]','_')
            if (!(Test-Path -LiteralPath (Join-Path $checkout '.git'))) {
                Run $git.Source @('clone','--filter=blob:none',[string]$info.url,$checkout)
            }
            Run $git.Source @('-C',$checkout,'fetch','--depth','1','origin',[string]$info.commit)
            Run $git.Source @('-C',$checkout,'checkout','--detach',[string]$info.commit)
            $sub=[string]$info.source_subdir
            $libPath=$checkout
            if ($sub -and $sub -ne '.') { $libPath=Join-Path $checkout $sub }
            if (!(Test-Path -LiteralPath $libPath)) { throw "Library source missing: $libPath" }
            Run $haxelib @('dev',$name,$libPath)
            Log "Pinned $name to $($info.commit)"
        }
    }
    Log 'SUCCESS: Haxe 4.3.7, Lime 8.1.2, hxcpp, and MSVC compiler verified on this PC.'
    Log 'Next: run CHECK_TOOLCHAIN.cmd, then build from your Serein Engine source folder.'
} catch {
    Log ('FAILED: ' + $_.Exception.Message)
    Write-Host ('See details: ' + $LogFile) -ForegroundColor Red
    exit 1
}
