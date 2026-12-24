param(
  [string]$VersionName = "1.0.0",
  [int]$VersionCode = 1,
  [string]$PackageName = "com.hordslayer.game",
  [string]$AppLabel = "Hord Slayer",
  [string]$KeystoreAlias = "hordslayer",
  [string]$KeystorePass = "HordSlayerRelease2026!",
  [string]$LoveDir = "C:\src\love",
  [string]$JdkDir = "C:\src\jdk-17",
  [string]$BuildToolsDir = "C:\src\android-sdk\build-tools\35.0.0",
  [switch]$SkipAndroid,
  [switch]$SkipWindows
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$packDir = $PSScriptRoot
$loveAppRoot = (Resolve-Path (Join-Path $packDir "..")).Path
$toolsDir = Join-Path $packDir "tools"
$buildDir = Join-Path $packDir "build"
$genDir = Join-Path $packDir "generated"
$ksDir = Join-Path $packDir "keystore"
$distDir = Join-Path $loveAppRoot "dist"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

New-Item -ItemType Directory -Force -Path $toolsDir, $buildDir, $genDir, $ksDir, $distDir | Out-Null

$env:JAVA_HOME = $JdkDir
$env:PATH = (Join-Path $JdkDir "bin") + ";" + $env:PATH
$javaExe = Join-Path $JdkDir "bin\java.exe"
$keytoolExe = Join-Path $JdkDir "bin\keytool.exe"
$zipalignExe = Join-Path $BuildToolsDir "zipalign.exe"
$apksignerBat = Join-Path $BuildToolsDir "apksigner.bat"
$aapt2Exe = Join-Path $BuildToolsDir "aapt2.exe"

# 1. Ensure official packaging tools are present
$downloads = @(
  @{ Name = "rcedit-x64.exe"; Url = "https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe" },
  @{ Name = "apktool_3.0.3.jar"; Url = "https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar" },
  @{ Name = "love-11.5-android-embed-norecording.apk"; Url = "https://github.com/love2d/love-android/releases/download/11.5a/love-11.5-android-embed-norecording.apk" },
  @{ Name = "openal-soft-1.25.2-bin.zip"; Url = "https://github.com/kcat/openal-soft/releases/download/1.25.2/openal-soft-1.25.2-bin.zip" }
)
foreach ($d in $downloads) {
  $dest = Join-Path $toolsDir $d.Name
  if (-not (Test-Path $dest) -or (Get-Item $dest).Length -lt 10000) {
    Write-Host "[TOOLS] Downloading $($d.Name)..."
    Invoke-WebRequest -Uri $d.Url -OutFile $dest -UseBasicParsing
  }
}

# Extract OpenAL Soft 1.25.2 (Win64) so Windows builds support ALC_SOFT_reopen_device hot-switching
$openalSoftZip = Join-Path $toolsDir "openal-soft-1.25.2-bin.zip"
$openalSoftDll = Join-Path $toolsDir "OpenAL32_soft_1.25.2.dll"
if (-not (Test-Path $openalSoftDll) -or (Get-Item $openalSoftDll).Length -lt 100000) {
  Write-Host "[TOOLS] Extracting OpenAL Soft 1.25.2 Win64 DLL..."
  $oalZip = [System.IO.Compression.ZipFile]::OpenRead($openalSoftZip)
  try {
    $entry = $oalZip.Entries | Where-Object { $_.FullName.Replace('\', '/') -match '/bin/Win64/soft_oal\.dll$' } | Select-Object -First 1
    if (-not $entry) { throw "Could not find bin/Win64/soft_oal.dll inside $openalSoftZip" }
    [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $openalSoftDll, $true)
  } finally {
    $oalZip.Dispose()
  }
}
if (-not (Test-Path $openalSoftDll) -or (Get-Item $openalSoftDll).Length -lt 100000) {
  throw "Extracted OpenAL Soft DLL is missing or invalid: $openalSoftDll"
}
Write-Host ("[TOOLS] OpenAL Soft ready: {0} ({1:N0} bytes)" -f $openalSoftDll, (Get-Item $openalSoftDll).Length)

# Sync local dev runtime (gitignored) so play.bat / play_mobile.bat use OpenAL Soft 1.25.2 without modifying C:\src\love
$devRuntimeDir = Join-Path $buildDir "dev-runtime"
New-Item -ItemType Directory -Force -Path $devRuntimeDir | Out-Null
foreach ($f in @("love.exe","lovec.exe","love.dll","lua51.dll","mpg123.dll","msvcp120.dll","msvcr120.dll","SDL2.dll","license.txt")) {
  $srcFile = Join-Path $LoveDir $f
  if (Test-Path $srcFile) { Copy-Item $srcFile (Join-Path $devRuntimeDir $f) -Force }
}
Copy-Item $openalSoftDll (Join-Path $devRuntimeDir "OpenAL32.dll") -Force
Write-Host "[TOOLS] Dev runtime synced: $devRuntimeDir"

# 2. Generate Windows .ico and Android launcher PNG icons
Write-Host "[ICONS] Generating multi-res icons..."
& powershell -ExecutionPolicy Bypass -File (Join-Path $packDir "generate_icons.ps1") -SourcePng (Join-Path $loveAppRoot "assets\images\app_icon.png") -OutDir $genDir

# 3. Build clean runtime archive HordSlayer.love (forward slashes only)
$lovePath = Join-Path $distDir "HordSlayer.love"
if (Test-Path $lovePath) { Remove-Item $lovePath -Force }
Write-Host "[LOVE] Packaging HordSlayer.love..."
$zip = [System.IO.Compression.ZipFile]::Open($lovePath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($rf in @("main.lua", "conf.lua")) {
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $loveAppRoot $rf), $rf, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
  }
  foreach ($dir in @("src", "assets")) {
    Get-ChildItem -Path (Join-Path $loveAppRoot $dir) -Recurse -File | Sort-Object FullName | ForEach-Object {
      $rel = $_.FullName.Substring($loveAppRoot.Length + 1).Replace('\', '/')
      $level = if ($rel -match '\.png$') { [System.IO.Compression.CompressionLevel]::NoCompression } else { [System.IO.Compression.CompressionLevel]::Optimal }
      [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $rel, $level) | Out-Null
    }
  }
} finally {
  $zip.Dispose()
}
Write-Host ("[LOVE] Ready: {0} ({1:N0} bytes)" -f $lovePath, (Get-Item $lovePath).Length)

# 4. Windows PC build (.exe + runtime DLLs + portable .zip)
if (-not $SkipWindows) {
  Write-Host "[WIN64] Building HordSlayer.exe..."
  $rceditExe = Join-Path $toolsDir "rcedit-x64.exe"
  $icoPath = Join-Path $genDir "HordSlayer.ico"
  $baseExe = Join-Path $buildDir "HordSlayer_base.exe"
  $winOutDir = Join-Path $distDir "windows\HordSlayer-win64"
  $winZipPath = Join-Path $distDir "HordSlayer-win64.zip"

  if (Test-Path $winOutDir) { Remove-Item $winOutDir -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $winOutDir | Out-Null

  Copy-Item (Join-Path $LoveDir "love.exe") $baseExe -Force
  & $rceditExe $baseExe `
    --set-icon $icoPath `
    --set-file-version "$VersionName.0" `
    --set-product-version "$VersionName.0" `
    --set-version-string "ProductName" $AppLabel `
    --set-version-string "FileDescription" $AppLabel `
    --set-version-string "CompanyName" $AppLabel `
    --set-version-string "OriginalFilename" "HordSlayer.exe"
  if ($LASTEXITCODE -ne 0) { throw "rcedit failed ($LASTEXITCODE)" }

  $exePath = Join-Path $winOutDir "HordSlayer.exe"
  $outStream = [System.IO.File]::Create($exePath)
  try {
    $in1 = [System.IO.File]::OpenRead($baseExe)
    try { $in1.CopyTo($outStream) } finally { $in1.Dispose() }
    $in2 = [System.IO.File]::OpenRead($lovePath)
    try { $in2.CopyTo($outStream) } finally { $in2.Dispose() }
  } finally {
    $outStream.Dispose()
  }

  foreach ($f in @("love.dll","lua51.dll","mpg123.dll","msvcp120.dll","msvcr120.dll","SDL2.dll","license.txt")) {
    Copy-Item (Join-Path $LoveDir $f) (Join-Path $winOutDir $f) -Force
  }
  Copy-Item $openalSoftDll (Join-Path $winOutDir "OpenAL32.dll") -Force

  if (Test-Path $winZipPath) { Remove-Item $winZipPath -Force }
  [System.IO.Compression.ZipFile]::CreateFromDirectory($winOutDir, $winZipPath, [System.IO.Compression.CompressionLevel]::Optimal, $true)
  Write-Host ("[WIN64] Ready: {0} ({1:N0} bytes)" -f $exePath, (Get-Item $exePath).Length)
  Write-Host ("[WIN64] Ready: {0} ({1:N0} bytes)" -f $winZipPath, (Get-Item $winZipPath).Length)
}

# 5. Android APK build (embed + patch + rebuild + zipalign + sign + verify)
if (-not $SkipAndroid) {
  Write-Host "[ANDROID] Building signed APK..."
  $apktoolJar = Join-Path $toolsDir "apktool_3.0.3.jar"
  $templateApk = Join-Path $toolsDir "love-11.5-android-embed-norecording.apk"
  $decoded = Join-Path $buildDir "android_decoded"
  $unsignedApk = Join-Path $buildDir "HordSlayer-unsigned.apk"
  $alignedApk = Join-Path $buildDir "HordSlayer-aligned.apk"
  $androidDistDir = Join-Path $distDir "android"
  New-Item -ItemType Directory -Force -Path $androidDistDir | Out-Null

  & $javaExe -jar $apktoolJar d -f -s -o $decoded $templateApk
  if ($LASTEXITCODE -ne 0) { throw "apktool decode failed ($LASTEXITCODE)" }

  # Patch AndroidManifest.xml
  $manifestPath = Join-Path $decoded "AndroidManifest.xml"
  $manifest = [System.IO.File]::ReadAllText($manifestPath, $utf8NoBom)
  $manifest = $manifest -replace 'package="org\.love2d\.android"', "package=`"$PackageName`""
  $manifest = $manifest -replace 'org\.love2d\.android\.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION', "$PackageName.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
  $manifest = $manifest -replace 'android:authorities="org\.love2d\.android\.androidx-startup"', "android:authorities=`"$PackageName.androidx-startup`""
  $manifest = $manifest -replace '\s*<uses-permission android:name="android\.permission\.RECORD_AUDIO"/>\r?\n?', "`r`n"
  $manifest = $manifest -replace 'android:label="[^"]*VE for Android"', "android:label=`"$AppLabel`""
  $manifest = $manifest -replace 'android:screenOrientation="landscape"', 'android:screenOrientation="fullSensor"'
  [System.IO.File]::WriteAllText($manifestPath, $manifest, $utf8NoBom)

  # Patch apktool.yml
  $ymlPath = Join-Path $decoded "apktool.yml"
  $yml = [System.IO.File]::ReadAllText($ymlPath, $utf8NoBom)
  $yml = $yml -replace 'versionCode:\s*\d+', "versionCode: $VersionCode"
  $yml = $yml -replace 'versionName:\s*[^\r\n]+', "versionName: $VersionName"
  if ($yml -notmatch '(?m)^-\s*love\s*$') {
    $yml = $yml -replace '(?m)^(doNotCompress:\s*\r?\n)', "`$1- love`r`n"
  }
  [System.IO.File]::WriteAllText($ymlPath, $yml, $utf8NoBom)

  # Icons & assets/game.love
  foreach ($density in @("drawable-mdpi","drawable-hdpi","drawable-xhdpi","drawable-xxhdpi","drawable-xxxhdpi")) {
    foreach ($iconFile in @("love.png", "love_fg.png", "love_bg.png")) {
      Copy-Item (Join-Path $genDir "android\$density\$iconFile") (Join-Path $decoded "res\$density\$iconFile") -Force
    }
  }
  $adaptiveDir = Join-Path $decoded "res\drawable-anydpi-v26"
  New-Item -ItemType Directory -Force -Path $adaptiveDir | Out-Null
  Copy-Item (Join-Path $genDir "android\drawable-anydpi-v26\love.xml") (Join-Path $adaptiveDir "love.xml") -Force
  $assetsDir = Join-Path $decoded "assets"
  New-Item -ItemType Directory -Force -Path $assetsDir | Out-Null
  Copy-Item $lovePath (Join-Path $assetsDir "game.love") -Force

  if (Test-Path $unsignedApk) { Remove-Item $unsignedApk -Force }
  & $javaExe -jar $apktoolJar b -o $unsignedApk $decoded
  if ($LASTEXITCODE -ne 0) {
    & $javaExe -jar $apktoolJar b --aapt $aapt2Exe -o $unsignedApk $decoded
    if ($LASTEXITCODE -ne 0) { throw "apktool build failed ($LASTEXITCODE)" }
  }

  if (Test-Path $alignedApk) { Remove-Item $alignedApk -Force }
  & $zipalignExe -p -f 4 $unsignedApk $alignedApk
  if ($LASTEXITCODE -ne 0) { throw "zipalign failed ($LASTEXITCODE)" }

  $ksPath = Join-Path $ksDir "hordslayer-release.jks"
  if (-not (Test-Path $ksPath)) {
    & $keytoolExe -genkeypair -v -keystore $ksPath -alias $KeystoreAlias -keyalg RSA -keysize 2048 -validity 10000 -storepass $KeystorePass -keypass $KeystorePass -dname "CN=$AppLabel, OU=Games, O=$AppLabel, L=Sao Paulo, ST=SP, C=BR"
    if ($LASTEXITCODE -ne 0) { throw "keytool failed ($LASTEXITCODE)" }
  }

  $verApk = Join-Path $androidDistDir "HordSlayer-v$VersionName.apk"
  $mainApk = Join-Path $distDir "HordSlayer.apk"
  if (Test-Path $verApk) { Remove-Item $verApk -Force }
  & $apksignerBat sign --ks $ksPath --ks-key-alias $KeystoreAlias --ks-pass "pass:$KeystorePass" --key-pass "pass:$KeystorePass" --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true --out $verApk $alignedApk
  if ($LASTEXITCODE -ne 0) { throw "apksigner sign failed ($LASTEXITCODE)" }
  Copy-Item $verApk $mainApk -Force

  $verifyLines = & $apksignerBat verify --verbose $mainApk
  if ($LASTEXITCODE -ne 0) { throw "apksigner verify failed ($LASTEXITCODE)" }
  $verifyLines | Select-Object -First 6 | ForEach-Object { Write-Host $_ }
  & $zipalignExe -c -p 4 $mainApk
  if ($LASTEXITCODE -ne 0) { throw "zipalign check failed ($LASTEXITCODE)" }
  Write-Host ("[ANDROID] Ready: {0} ({1:N0} bytes)" -f $mainApk, (Get-Item $mainApk).Length)
}

Write-Host "[DONE] All requested builds finished cleanly!"
