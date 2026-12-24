param(
  [string]$SourcePng = (Join-Path $PSScriptRoot "..\assets\images\app_icon.png"),
  [string]$SmallPng = (Join-Path $PSScriptRoot "icons\app_icon_small.png"),
  [string]$AdaptiveFgPng = (Join-Path $PSScriptRoot "icons\app_icon_adaptive_fg.png"),
  [string]$AdaptiveBgPng = (Join-Path $PSScriptRoot "icons\app_icon_adaptive_bg.png"),
  [string]$OutDir = (Join-Path $PSScriptRoot "generated")
)
# Icon layers are baked from the Kragdor vector model by tools/icon_baker/bake_icon.ps1.

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $SourcePng)) {
  throw "Source icon not found: $SourcePng"
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $OutDir "android") | Out-Null

foreach ($p in @($SmallPng, $AdaptiveFgPng, $AdaptiveBgPng)) {
  if (-not (Test-Path $p)) { throw "Icon layer not found: $p (run tools/icon_baker/bake_icon.ps1)" }
}

$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SourcePng).Path)
$small = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SmallPng).Path)
$adaptiveFg = [System.Drawing.Bitmap]::FromFile((Resolve-Path $AdaptiveFgPng).Path)
$adaptiveBg = [System.Drawing.Bitmap]::FromFile((Resolve-Path $AdaptiveBgPng).Path)

function Render-ResizedPngBytes([System.Drawing.Bitmap]$source, [int]$size) {
  $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  try {
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $g.DrawImage($source, 0, 0, $size, $size)
  } finally {
    $g.Dispose()
  }
  $ms = New-Object System.IO.MemoryStream
  try {
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    return ,$ms.ToArray()
  } finally {
    $ms.Dispose()
    $bmp.Dispose()
  }
}

try {
  # 1. Multi-resolution PNG-encoded Windows ICO (16, 32, 48, 64, 128, 256)
  $icoSizes = @(16, 32, 48, 64, 128, 256)
  $frames = @()
  foreach ($sz in $icoSizes) {
    $layer = if ($sz -le 48) { $small } else { $src }
    [byte[]]$bytes = Render-ResizedPngBytes $layer $sz
    if ($bytes.Length -lt 100) { throw "Generated PNG too small for size $sz`: $($bytes.Length) bytes" }
    $frames += [PSCustomObject]@{ Size = $sz; Bytes = $bytes }
  }
  $icoPath = Join-Path $OutDir "HordSlayer.ico"
  $fs = [System.IO.File]::Create($icoPath)
  $bw = New-Object System.IO.BinaryWriter($fs)
  try {
    # ICONDIR header
    $bw.Write([uint16]0)                  # reserved
    $bw.Write([uint16]1)                  # type = 1 (icon)
    $bw.Write([uint16]$frames.Count)      # image count
    $offset = 6 + (16 * $frames.Count)
    foreach ($f in $frames) {
      $dimByte = if ($f.Size -ge 256) { [byte]0 } else { [byte]$f.Size }
      $bw.Write($dimByte)                 # width
      $bw.Write($dimByte)                 # height
      $bw.Write([byte]0)                  # color count
      $bw.Write([byte]0)                  # reserved
      $bw.Write([uint16]1)                # color planes
      $bw.Write([uint16]32)               # bits per pixel
      $bw.Write([uint32]$f.Bytes.Length)  # size in bytes
      $bw.Write([uint32]$offset)          # offset in file
      $offset += $f.Bytes.Length
    }
    foreach ($f in $frames) {
      [byte[]]$raw = $f.Bytes
      $bw.Write($raw, 0, $raw.Length)
    }
  } finally {
    $bw.Dispose()
    $fs.Dispose()
  }
  Write-Host ("Generated ICO: {0} ({1:N0} bytes, sizes: {2})" -f $icoPath, (Get-Item $icoPath).Length, ($icoSizes -join ","))

  # 2. Android launcher PNG icons (matching love-11.5-android-embed-norecording.apk)
  $androidSpecs = @(
    @{ Density = "drawable-mdpi";    Size = 48  },
    @{ Density = "drawable-hdpi";    Size = 72  },
    @{ Density = "drawable-xhdpi";   Size = 96  },
    @{ Density = "drawable-xxhdpi";  Size = 144 },
    @{ Density = "drawable-xxxhdpi"; Size = 192 }
  )
  foreach ($spec in $androidSpecs) {
    $dir = Join-Path $OutDir ("android\" + $spec.Density)
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $outPng = Join-Path $dir "love.png"
    $layer = if ($spec.Size -le 48) { $small } else { $src }
    [byte[]]$bytes = Render-ResizedPngBytes $layer $spec.Size
    [System.IO.File]::WriteAllBytes($outPng, $bytes)
    Write-Host ("Generated Android icon: {0}/love.png ({1}x{1}, {2:N0} bytes)" -f $spec.Density, $spec.Size, $bytes.Length)

    # Adaptive icon layers (108dp canvas, Android 8+)
    $adaptiveSize = [int]($spec.Size * 108 / 48)
    [byte[]]$fgBytes = Render-ResizedPngBytes $adaptiveFg $adaptiveSize
    [System.IO.File]::WriteAllBytes((Join-Path $dir "love_fg.png"), $fgBytes)
    [byte[]]$bgBytes = Render-ResizedPngBytes $adaptiveBg $adaptiveSize
    [System.IO.File]::WriteAllBytes((Join-Path $dir "love_bg.png"), $bgBytes)
    Write-Host ("Generated Android adaptive layers: {0}/love_fg.png + love_bg.png ({1}x{1})" -f $spec.Density, $adaptiveSize)
  }

  # Adaptive icon descriptor overriding @drawable/love on API 26+
  $anyDir = Join-Path $OutDir "android\drawable-anydpi-v26"
  New-Item -ItemType Directory -Force -Path $anyDir | Out-Null
  $xml = @"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/love_bg" />
    <foreground android:drawable="@drawable/love_fg" />
    <monochrome android:drawable="@drawable/love_fg" />
</adaptive-icon>
"@
  [System.IO.File]::WriteAllText((Join-Path $anyDir "love.xml"), $xml, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "Generated Android adaptive icon descriptor: drawable-anydpi-v26/love.xml"
} finally {
  $src.Dispose()
  $small.Dispose()
  $adaptiveFg.Dispose()
  $adaptiveBg.Dispose()
}
