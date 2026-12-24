param(
  [string]$LoveExe = ""
)
# Bakes the Hord Slayer app icon layers from the real Kragdor vector model.
# Outputs:
#   assets/images/app_icon.png              (1024, rounded tile: window icon, .ico large frames, Android legacy)
#   packaging/icons/app_icon_small.png      (256, close-up for 16/32/48 px frames)
#   packaging/icons/app_icon_adaptive_fg.png / _bg.png (1024, Android 8+ adaptive icon layers)
#   qa_captures/icon/qa_adaptive_*.png      (launcher mask previews, git-ignored)

$ErrorActionPreference = "Stop"
$bakerDir = $PSScriptRoot
$loveAppRoot = (Resolve-Path (Join-Path $bakerDir "..\..")).Path

if (-not $LoveExe) {
  $candidates = @(
    (Join-Path $loveAppRoot "packaging\build\dev-runtime\lovec.exe"),
    "C:\src\love\lovec.exe"
  )
  $LoveExe = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $LoveExe -or -not (Test-Path $LoveExe)) { throw "lovec.exe not found" }

$stage = Join-Path $loveAppRoot "packaging\build\icon_baker_stage"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item (Join-Path $bakerDir "main.lua") $stage
Copy-Item (Join-Path $bakerDir "conf.lua") $stage
Copy-Item (Join-Path $loveAppRoot "src") (Join-Path $stage "src") -Recurse
New-Item -ItemType Directory -Force -Path (Join-Path $stage "assets") | Out-Null
Copy-Item (Join-Path $loveAppRoot "assets\data") (Join-Path $stage "assets\data") -Recurse

$saveDir = Join-Path $env:APPDATA "LOVE\HordSlayerIconBaker"
if (Test-Path $saveDir) { Remove-Item $saveDir -Recurse -Force }

& $LoveExe $stage
if ($LASTEXITCODE -ne 0) { throw "icon baker failed ($LASTEXITCODE)" }

$iconsDir = Join-Path $loveAppRoot "packaging\icons"
$qaDir = Join-Path $loveAppRoot "qa_captures\icon"
New-Item -ItemType Directory -Force -Path $iconsDir, $qaDir | Out-Null

Copy-Item (Join-Path $saveDir "app_icon.png") (Join-Path $loveAppRoot "assets\images\app_icon.png") -Force
foreach ($n in @("app_icon_small.png", "app_icon_adaptive_fg.png", "app_icon_adaptive_bg.png")) {
  Copy-Item (Join-Path $saveDir $n) (Join-Path $iconsDir $n) -Force
}
Get-ChildItem $saveDir -Filter "qa_*.png" | Copy-Item -Destination $qaDir -Force

Remove-Item $stage -Recurse -Force
Write-Host "[icon_baker] Done. Icons in assets/images and packaging/icons; previews in qa_captures/icon."
