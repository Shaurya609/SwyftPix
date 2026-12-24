# Requires PowerShell 7 and Android SDK build tools.
param(
  [Parameter(Mandatory)] [string] $Apk,
  [Parameter(Mandatory)] [string] $PrivateKey,
  [Parameter(Mandatory)] [string] $OutputDirectory
)

$ErrorActionPreference = 'Stop'
$apkPath = (Resolve-Path -LiteralPath $Apk).Path
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Choose a new output directory.' }
$tools = Get-ChildItem (Join-Path $env:ANDROID_HOME 'build-tools') -Directory |
  Where-Object { (Test-Path (Join-Path $_.FullName 'aapt.exe')) -and (Test-Path (Join-Path $_.FullName 'apksigner.bat')) } |
  Sort-Object Name -Descending | Select-Object -First 1
if (!$tools) { throw 'Android SDK build tools are required.' }
& (Join-Path $tools.FullName 'apksigner.bat') verify $apkPath
if ($LASTEXITCODE) { throw 'APK signature verification failed.' }
$badging = & (Join-Path $tools.FullName 'aapt.exe') dump badging $apkPath
if ($LASTEXITCODE) { throw 'Could not read APK metadata.' }
$package = $badging | Where-Object { $_ -like 'package:*' } | Select-Object -First 1
if ($package -notmatch "^package: name='com\.swyftpix\.app' versionCode='([1-9][0-9]*)' versionName='([0-9]+\.[0-9]+\.[0-9]+)'") {
  throw 'Expected a versioned SwyftPix Android APK.'
}
$manifest = [ordered]@{
  packageName = 'com.swyftpix.app'
  versionCode = [long] $Matches[1]
  versionName = $Matches[2]
  bytes = (Get-Item -LiteralPath $apkPath).Length
  sha256 = (Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash.ToLowerInvariant()
  tag = 'v' + $Matches[2]
}
$data = [Text.Encoding]::UTF8.GetBytes(($manifest | ConvertTo-Json -Compress))
$publicPath = Join-Path $PSScriptRoot '../modules/swyftpix-media-delete/android/src/main/assets/swyftpix-update-public-key.b64'
$expectedKey = (Get-Content -Raw -LiteralPath $publicPath).Trim()
$rsa = [Security.Cryptography.RSA]::Create()
try {
  $rsa.ImportFromPem((Get-Content -Raw -LiteralPath $PrivateKey))
  if ([Convert]::ToBase64String($rsa.ExportSubjectPublicKeyInfo()) -cne $expectedKey) {
    throw 'The metadata signing key does not match the SwyftPix app.'
  }
  $signature = $rsa.SignData($data, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)
} finally { $rsa.Dispose() }

$out = (New-Item -ItemType Directory -Path $OutputDirectory).FullName
Copy-Item -LiteralPath $apkPath -Destination (Join-Path $out 'SwyftPix.apk')
[IO.File]::WriteAllBytes((Join-Path $out 'update.json'), $data)
[IO.File]::WriteAllText((Join-Path $out 'update.sig'), [Convert]::ToBase64String($signature))
Write-Output "Prepared $($manifest.tag) in $out"
