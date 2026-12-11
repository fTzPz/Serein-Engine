[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$InputApk,
    [Parameter(Mandatory=$true)][string]$OutputApk,
    [Parameter(Mandatory=$true)][string]$DevelopmentKeystore
)

$ErrorActionPreference = 'Stop'
$inputPath = (Resolve-Path -LiteralPath $InputApk).Path
$keyPath = (Resolve-Path -LiteralPath $DevelopmentKeystore).Path
$outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputApk)
if ($inputPath -eq $outputPath) { throw 'Choose a different path for the signed APK.' }
$sdk = if ($env:ANDROID_SDK_ROOT) { $env:ANDROID_SDK_ROOT } elseif ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
$tools = Join-Path $sdk 'build-tools\36.0.0'
$signer = Join-Path $tools 'apksigner.bat'
$align = Join-Path $tools 'zipalign.exe'
$temp = Join-Path (Split-Path -Parent $outputPath) ('.apk-signing-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $temp | Out-Null
try {
    $aligned = Join-Path $temp 'aligned.apk'
    $signed = Join-Path $temp 'signed.apk'
    & $align -P 16 -f 4 $inputPath $aligned
    if ($LASTEXITCODE -ne 0) { throw 'APK alignment failed.' }
    & $signer sign --ks $keyPath --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android `
        --min-sdk-version 23 --v1-signer-name SEREIN --v1-signing-enabled true --v2-signing-enabled true `
        --v3-signing-enabled true --v4-signing-enabled false --out $signed $aligned
    if ($LASTEXITCODE -ne 0) { throw 'Development APK signing failed.' }
    Move-Item -Force -LiteralPath $signed -Destination $outputPath
} finally {
    Remove-Item -Recurse -Force -LiteralPath $temp
}
