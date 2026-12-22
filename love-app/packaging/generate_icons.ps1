param(
  [string]$SourcePng = (Join-Path $PSScriptRoot "..\assets\images\app_icon.png"),
  [string]$OutDir = (Join-Path $PSScriptRoot "generated")
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

if (-not (Test-Path $SourcePng)) {
  throw "Source icon not found: $SourcePng"
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $OutDir "android") | Out-Null

$src = [System.Drawing.Bitmap]::FromFile((Resolve-Path $SourcePng).Path)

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
    [byte[]]$bytes = Render-ResizedPngBytes $src $sz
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
    [byte[]]$bytes = Render-ResizedPngBytes $src $spec.Size
    [System.IO.File]::WriteAllBytes($outPng, $bytes)
    Write-Host ("Generated Android icon: {0}/love.png ({1}x{1}, {2:N0} bytes)" -f $spec.Density, $spec.Size, $bytes.Length)
  }
} finally {
  $src.Dispose()
}
