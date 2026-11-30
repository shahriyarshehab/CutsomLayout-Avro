# ============================================================
# build_marshmallow_v2.ps1
# Generates "Marshmallow White v2.avroskin" using:
#   - Marshmallow White.avroskin as the exact structural & layout reference (230x36, 32bpp BMPs)
#   - marshmallow_white_bmp_assets\ as the visual artwork reference
# ============================================================

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

$workspace  = Split-Path -Parent $PSScriptRoot
$assetsDir  = Join-Path $workspace 'marshmallow_white_bmp_assets'
$sourceSkin = Join-Path $workspace 'Marshmallow White.avroskin'
$outputSkin = Join-Path $workspace 'Marshmallow White v2.avroskin'

function Parse-Hex {
    param([string]$Hex)
    $h = $Hex.TrimStart('#')
    return [System.Drawing.Color]::FromArgb(
        255,
        [Convert]::ToInt32($h.Substring(0, 2), 16),
        [Convert]::ToInt32($h.Substring(2, 2), 16),
        [Convert]::ToInt32($h.Substring(4, 2), 16)
    )
}

function Convert-BmpTo32BppBase64 {
    param([System.Drawing.Bitmap]$Bitmap)
    $ms = New-Object System.IO.MemoryStream
    try {
        $Bitmap.Save($ms, [System.Drawing.Imaging.ImageFormat]::Bmp)
        return [Convert]::ToBase64String($ms.ToArray())
    }
    finally {
        $ms.Dispose()
    }
}

function New-RoundedRectPath {
    param([float]$X, [float]$Y, [float]$W, [float]$H, [float]$R)
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $R * 2
    $path.AddArc($X, $Y, $d, $d, 180, 90)
    $path.AddArc($X + $W - $d, $Y, $d, $d, 270, 90)
    $path.AddArc($X + $W - $d, $Y + $H - $d, $d, $d, 0, 90)
    $path.AddArc($X, $Y + $H - $d, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

function New-HalfRoundedRectPath {
    param(
        [float]$X,
        [float]$Y,
        [float]$W,
        [float]$H,
        [float]$R,
        [ValidateSet('Top','Bottom')][string]$RoundSide
    )
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = [Math]::Min($R * 2.0, [Math]::Min($W, $H * 1.8))
    if ($RoundSide -eq 'Top') {
        $path.AddArc($X, $Y, $d, $d, 180, 90)
        $path.AddArc($X + $W - $d, $Y, $d, $d, 270, 90)
        $path.AddLine($X + $W, $Y + $H, $X, $Y + $H)
    }
    else {
        $path.AddLine($X, $Y, $X + $W, $Y)
        $path.AddArc($X + $W - $d, $Y + $H - $d, $d, $d, 0, 90)
        $path.AddArc($X, $Y + $H - $d, $d, $d, 90, 90)
    }
    $path.CloseFigure()
    return $path
}

function Draw-HalfPillBackground {
    param(
        [System.Drawing.Graphics]$G,
        [int]$W,
        [int]$H,
        [string]$PillBgHex,
        [string]$BorderHex = '',
        [float]$Radius = 6.0,
        [ValidateSet('Top','Bottom')][string]$RoundSide = 'Top'
    )
    $G.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $yBottom = if ($RoundSide -eq 'Top') { $H - 0.5 } else { $H - 1.0 }
    $yTop    = if ($RoundSide -eq 'Top') { 0.5 } else { 0.0 }
    $rectPath = New-HalfRoundedRectPath 0.5 $yTop ($W - 1.0) ($yBottom - $yTop) $Radius $RoundSide
    try {
        $brush = New-Object System.Drawing.SolidBrush (Parse-Hex $PillBgHex)
        try { $G.FillPath($brush, $rectPath) } finally { $brush.Dispose() }
        if ($BorderHex) {
            $pen = New-Object System.Drawing.Pen (Parse-Hex $BorderHex), 1.0
            try { $G.DrawPath($pen, $rectPath) } finally { $pen.Dispose() }
        }
    }
    finally {
        $rectPath.Dispose()
    }
}

function New-32BppBitmap {
    param([int]$Width, [int]$Height, [string]$BgHex)
    $bmp = New-Object System.Drawing.Bitmap($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.Clear((Parse-Hex $BgHex))
    }
    finally {
        $g.Dispose()
    }
    return $bmp
}

function Draw-PillBackground {
    param(
        [System.Drawing.Graphics]$G,
        [int]$W,
        [int]$H,
        [string]$PillBgHex,
        [string]$BorderHex = '',
        [float]$Radius = 7.0
    )
    $G.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $rectPath = New-RoundedRectPath 0.5 0.5 ($W - 1.0) ($H - 1.0) $Radius
    try {
        $brush = New-Object System.Drawing.SolidBrush (Parse-Hex $PillBgHex)
        try { $G.FillPath($brush, $rectPath) } finally { $brush.Dispose() }
        if ($BorderHex) {
            $pen = New-Object System.Drawing.Pen (Parse-Hex $BorderHex), 1.0
            try { $G.DrawPath($pen, $rectPath) } finally { $pen.Dispose() }
        }
    }
    finally {
        $rectPath.Dispose()
    }
}

# Resize a high-res BMP asset proportionally into a target 32bpp canvas
function Render-AssetFitted {
    param(
        [string]$BmpPath,
        [int]$TargetW,
        [int]$TargetH,
        [string]$BgHex = '#FAF4ED',
        [int]$PadX = 1,
        [int]$PadY = 1,
        [switch]$StretchToFit,
        [System.Drawing.Bitmap]$SourceBitmap = $null
    )
    $ownsSrc = ($null -eq $SourceBitmap)
    $src = if ($ownsSrc) { [System.Drawing.Bitmap]::new($BmpPath) } else { $SourceBitmap }
    $dst = New-32BppBitmap -Width $TargetW -Height $TargetH -BgHex $BgHex
    $g = [System.Drawing.Graphics]::FromImage($dst)
    try {
        $g.InterpolationMode  = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.SmoothingMode      = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
        $g.PixelOffsetMode    = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

        $availW = [Math]::Max(1, $TargetW - 2 * $PadX)
        $availH = [Math]::Max(1, $TargetH - 2 * $PadY)

        $ia = New-Object System.Drawing.Imaging.ImageAttributes
        $ia.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
        try {
            if ($StretchToFit) {
                $rect = New-Object System.Drawing.Rectangle($PadX, $PadY, $availW, $availH)
                $g.DrawImage($src, $rect, 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
            }
            else {
                $scale = [Math]::Min($availW / [double]$src.Width, $availH / [double]$src.Height)
                $drawW = [int][Math]::Round($src.Width * $scale)
                $drawH = [int][Math]::Round($src.Height * $scale)
                $dx = [int][Math]::Round(($TargetW - $drawW) / 2.0)
                $dy = [int][Math]::Round(($TargetH - $drawH) / 2.0)
                $rect = New-Object System.Drawing.Rectangle($dx, $dy, $drawW, $drawH)
                $g.DrawImage($src, $rect, 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
            }
        }
        finally {
            $ia.Dispose()
        }
    }
    finally {
        $g.Dispose()
        if ($ownsSrc) { $src.Dispose() }
    }
    return $dst
}

# Extract foreground silhouette from a high-res BMP (relative to corner bg) and render onto a pill
function Render-AssetTintedPill {
    param(
        [string]$BmpPath,
        [int]$TargetW,
        [int]$TargetH,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$FgHex,
        [string]$BorderHex = '',
        [float]$Radius = 7.0,
        [int]$PadX = 2,
        [int]$PadY = 2,
        [int]$Threshold = 14,
        [System.Drawing.Bitmap]$SourceBitmap = $null
    )
    $ownsSrc = ($null -eq $SourceBitmap)
    $src = if ($ownsSrc) { [System.Drawing.Bitmap]::new($BmpPath) } else { $SourceBitmap }
    $dst = New-32BppBitmap -Width $TargetW -Height $TargetH -BgHex $OuterBgHex
    $fg = Parse-Hex $FgHex

    try {
        # Build alpha-masked foreground bitmap at source resolution
        $bgCorner = $src.GetPixel(0, 0)
        $masked = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            for ($y = 0; $y -lt $src.Height; $y++) {
                for ($x = 0; $x -lt $src.Width; $x++) {
                    $p = $src.GetPixel($x, $y)
                    $dr = [Math]::Abs([int]$p.R - [int]$bgCorner.R)
                    $dg = [Math]::Abs([int]$p.G - [int]$bgCorner.G)
                    $db = [Math]::Abs([int]$p.B - [int]$bgCorner.B)
                    $dist = [Math]::Sqrt($dr * $dr + $dg * $dg + $db * $db)
                    # Smooth threshold for anti-aliased glyph edges
                    $alpha = 0
                    if ($dist -gt $Threshold) {
                        $t = [Math]::Min(1.0, ($dist - [double]$Threshold) / 80.0)
                        $alpha = [int][Math]::Round($t * 255.0)
                    }
                    $masked.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, $fg.R, $fg.G, $fg.B))
                }
            }

            $g = [System.Drawing.Graphics]::FromImage($dst)
            try {
                Draw-PillBackground -G $g -W $TargetW -H $TargetH -PillBgHex $PillBgHex -BorderHex $BorderHex -Radius $Radius
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

                $availW = [Math]::Max(1, $TargetW - 2 * $PadX)
                $availH = [Math]::Max(1, $TargetH - 2 * $PadY)
                $scale  = [Math]::Min($availW / [double]$masked.Width, $availH / [double]$masked.Height)
                $drawW  = [float]($masked.Width * $scale)
                $drawH  = [float]($masked.Height * $scale)
                $dx     = [float](($TargetW - $drawW) / 2.0)
                $dy     = [float](($TargetH - $drawH) / 2.0)
                $g.DrawImage($masked, $dx, $dy, $drawW, $drawH)
            }
            finally {
                $g.Dispose()
            }
        }
        finally {
            $masked.Dispose()
        }
    }
    finally {
        if ($ownsSrc) { $src.Dispose() }
    }
    return $dst
}

# Remove all arrows from btn_bangla_active.bmp and center "বাংলা"
function New-CleanedBanglaBitmap {
    param([string]$BmpPath)
    $orig = [System.Drawing.Bitmap]::new($BmpPath)
    $clean = New-Object System.Drawing.Bitmap($orig.Width, $orig.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($clean)
    try {
        $g.DrawImageUnscaled($orig, 0, 0)
        $pillBg = $orig.GetPixel([int]($orig.Width / 2), 35)
        $bgBrush = New-Object System.Drawing.SolidBrush $pillBg
        try {
            $g.FillRectangle($bgBrush, 30, 48, $orig.Width - 60, 124)
        }
        finally {
            $bgBrush.Dispose()
        }
        # "বাংলা" band: y=55..126 (h=71), center vertically at y=(205-71)/2 = 67
        $wInner = $orig.Width - 60
        $srcRect = New-Object System.Drawing.Rectangle(30, 55, $wInner, 71)
        $dstRect = New-Object System.Drawing.Rectangle(30, 67, $wInner, 71)
        $g.DrawImage($orig, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    }
    finally {
        $g.Dispose()
        $orig.Dispose()
    }
    return $clean
}

# Remove all arrows from btn_bangla_active.bmp and center "বাংলা"
function New-CleanedBanglaBitmap {
    param([string]$BmpPath)
    $orig = [System.Drawing.Bitmap]::new($BmpPath)
    $clean = New-Object System.Drawing.Bitmap($orig.Width, $orig.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($clean)
    try {
        $g.DrawImageUnscaled($orig, 0, 0)
        $pillBg = $orig.GetPixel([int]($orig.Width / 2), 35)
        $bgBrush = New-Object System.Drawing.SolidBrush $pillBg
        try {
            $g.FillRectangle($bgBrush, 30, 48, $orig.Width - 60, 124)
        }
        finally {
            $bgBrush.Dispose()
        }
        $wInner = $orig.Width - 60
        # "বাংলা" band: y=55..126 (h=71), center vertically at y=(205-71)/2 = 67
        $srcRect = New-Object System.Drawing.Rectangle(30, 55, $wInner, 71)
        $dstRect = New-Object System.Drawing.Rectangle(30, 67, $wInner, 71)
        $g.DrawImage($orig, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    }
    finally {
        $g.Dispose()
        $orig.Dispose()
    }
    return $clean
}

# Remove both right-side and bottom arrows from btn_english_inactive.bmp and center "English"
function New-CleanedEnglishBitmap {
    param([string]$BmpPath)
    $orig = [System.Drawing.Bitmap]::new($BmpPath)
    $clean = New-Object System.Drawing.Bitmap($orig.Width, $orig.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($clean)
    try {
        $g.DrawImageUnscaled($orig, 0, 0)
        $pillBg = $orig.GetPixel(150, 35)
        $bgBrush = New-Object System.Drawing.SolidBrush $pillBg
        try {
            $g.FillRectangle($bgBrush, 35, 55, $orig.Width - 70, 118)
        }
        finally {
            $bgBrush.Dispose()
        }
        # "English" band: x=42..231 (w=189), y=68..136 (h=68) -> center at (59, 68)
        $srcRect = New-Object System.Drawing.Rectangle(42, 68, 189, 68)
        $dstRect = New-Object System.Drawing.Rectangle(59, 68, 189, 68)
        $g.DrawImage($orig, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    }
    finally {
        $g.Dispose()
        $orig.Dispose()
    }
    return $clean
}

# Render KeyboardMode 66x19 pill proportionally from cropped glyph of high-res asset (no vertical squashing)
function Render-ModePillFromAsset {
    param(
        [System.Drawing.Bitmap]$CleanedBitmap,
        [System.Drawing.Rectangle]$GlyphCropRect,
        [int]$W,
        [int]$H,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$FgHex,
        [string]$BorderHex = '',
        [float]$Radius = 5.0,
        [int]$Threshold = 75
    )
    $dst = New-32BppBitmap -Width $W -Height $H -BgHex $OuterBgHex
    $fg = Parse-Hex $FgHex

    # Extract glyph alpha from the cropped text region
    $bgCorner = $CleanedBitmap.GetPixel(150, 35)
    $gw = $GlyphCropRect.Width
    $gh = $GlyphCropRect.Height
    $masked = New-Object System.Drawing.Bitmap($gw, $gh, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        for ($y = 0; $y -lt $gh; $y++) {
            for ($x = 0; $x -lt $gw; $x++) {
                $p = $CleanedBitmap.GetPixel($GlyphCropRect.X + $x, $GlyphCropRect.Y + $y)
                $dr = [Math]::Abs([int]$p.R - [int]$bgCorner.R)
                $dg = [Math]::Abs([int]$p.G - [int]$bgCorner.G)
                $db = [Math]::Abs([int]$p.B - [int]$bgCorner.B)
                $dist = [Math]::Sqrt($dr * $dr + $dg * $dg + $db * $db)
                $alpha = 0
                if ($dist -gt $Threshold) {
                    $t = [Math]::Min(1.0, ($dist - [double]$Threshold) / 70.0)
                    $alpha = [int][Math]::Round($t * 255.0)
                }
                $masked.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, $fg.R, $fg.G, $fg.B))
            }
        }

        $g = [System.Drawing.Graphics]::FromImage($dst)
        try {
            Draw-HalfPillBackground -G $g -W $W -H $H -PillBgHex $PillBgHex -BorderHex $BorderHex -Radius $Radius -RoundSide 'Top'
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

            $availW = $W - 8.0
            $availH = $H - 5.0
            $scale  = [Math]::Min($availW / [double]$gw, $availH / [double]$gh)
            $drawW  = [float]($gw * $scale)
            $drawH  = [float]($gh * $scale)
            $dx     = [float](($W - $drawW) / 2.0)
            $dy     = [float](($H - $drawH) / 2.0 + 0.5)
            $g.DrawImage($masked, $dx, $dy, $drawW, $drawH)
        }
        finally {
            $g.Dispose()
        }
    }
    finally {
        $masked.Dispose()
    }
    return $dst
}

# Render KeyboardLayout 66x9 bottom half of unified split-pill with centered expand triangle (▾)
function Render-LayoutExpandPill {
    param(
        [int]$W,
        [int]$H,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$FgHex,
        [string]$BorderHex = '',
        [float]$Radius = 6.0
    )
    $dst = New-32BppBitmap -Width $W -Height $H -BgHex $OuterBgHex
    $fg = Parse-Hex $FgHex
    $g = [System.Drawing.Graphics]::FromImage($dst)
    try {
        Draw-HalfPillBackground -G $g -W $W -H $H -PillBgHex $PillBgHex -BorderHex $BorderHex -Radius $Radius -RoundSide 'Bottom'
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias

        # Centered compact filled triangle (▾)
        $cx = $W / 2.0
        $cy = ($H - 1.0) / 2.0 + 0.3
        $triPath = New-Object System.Drawing.Drawing2D.GraphicsPath
        try {
            $pts = @(
                [System.Drawing.PointF]::new($cx - 3.4, $cy - 1.3),
                [System.Drawing.PointF]::new($cx + 3.4, $cy - 1.3),
                [System.Drawing.PointF]::new($cx,       $cy + 1.8)
            )
            $triPath.AddPolygon($pts)
            $brush = New-Object System.Drawing.SolidBrush $fg
            $pen   = New-Object System.Drawing.Pen $fg, 1.0
            $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            try {
                $g.FillPath($brush, $triPath)
                $g.DrawPath($pen, $triPath)
            }
            finally {
                $brush.Dispose()
                $pen.Dispose()
            }
        }
        finally {
            $triPath.Dispose()
        }
    }
    finally {
        $g.Dispose()
    }
    return $dst
}

# Render KeyboardLayout 42x28 pill with keyboard icon on left + dropdown chevron on right
function Render-KeyboardLayoutWithArrow {
    param(
        [string]$BmpPath,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$FgHex,
        [string]$BorderHex = '',
        [float]$Radius = 7.0
    )
    $W = 42; $H = 28
    $src = [System.Drawing.Bitmap]::new($BmpPath)
    $dst = New-32BppBitmap -Width $W -Height $H -BgHex $OuterBgHex
    $fg = Parse-Hex $FgHex

    try {
        $bgCorner = $src.GetPixel(0, 0)
        $masked = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            for ($y = 0; $y -lt $src.Height; $y++) {
                for ($x = 0; $x -lt $src.Width; $x++) {
                    $p = $src.GetPixel($x, $y)
                    $dr = [Math]::Abs([int]$p.R - [int]$bgCorner.R)
                    $dg = [Math]::Abs([int]$p.G - [int]$bgCorner.G)
                    $db = [Math]::Abs([int]$p.B - [int]$bgCorner.B)
                    $dist = [Math]::Sqrt($dr * $dr + $dg * $dg + $db * $db)
                    $alpha = 0
                    if ($dist -gt 14) {
                        $t = [Math]::Min(1.0, ($dist - 14.0) / 80.0)
                        $alpha = [int][Math]::Round($t * 255.0)
                    }
                    $masked.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, $fg.R, $fg.G, $fg.B))
                }
            }

            $g = [System.Drawing.Graphics]::FromImage($dst)
            try {
                Draw-PillBackground -G $g -W $W -H $H -PillBgHex $PillBgHex -BorderHex $BorderHex -Radius $Radius
                $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $g.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
                $g.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

                # Keyboard icon on left side of pill (x=5..24, centered vertically)
                $g.DrawImage($masked, [float]5.0, [float]3.0, [float]18.0, [float]22.0)

                # Crisp dropdown chevron on right side of pill
                $chevPen = New-Object System.Drawing.Pen $fg, 1.7
                $chevPen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
                $chevPen.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
                $chevPen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
                try {
                    $pts = @(
                        [System.Drawing.PointF]::new(26.5, 12.0),
                        [System.Drawing.PointF]::new(30.5, 16.0),
                        [System.Drawing.PointF]::new(34.5, 12.0)
                    )
                    $g.DrawLines($chevPen, $pts)
                }
                finally {
                    $chevPen.Dispose()
                }
            }
            finally {
                $g.Dispose()
            }
        }
        finally {
            $masked.Dispose()
        }
    }
    finally {
        $src.Dispose()
    }
    return $dst
}

function Render-TopBar {
    param([string]$BgAssetPath, [string]$DividerAssetPath)
    $W = 194; $H = 36
    $R = [float]9.0
    $bar = New-32BppBitmap -Width $W -Height $H -BgHex '#FAF4ED'
    $srcBg = [System.Drawing.Bitmap]::new($BgAssetPath)
    $divSrc = [System.Drawing.Bitmap]::new($DividerAssetPath)

    $g = [System.Drawing.Graphics]::FromImage($bar)
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetWrapMode([System.Drawing.Drawing2D.WrapMode]::TileFlipXY)
    $outerPath = New-RoundedRectPath 0.5 0.5 ($W - 1.0) ($H - 1.0) $R
    $innerPath = New-RoundedRectPath 1.5 1.5 ($W - 3.0) ($H - 3.0) ($R - 1.0)
    try {
        $g.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $g.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

        # Clip toolbar texture inside rounded pill
        $state = $g.Save()
        $g.SetClip($outerPath)
        $g.DrawImage($srcBg, (New-Object System.Drawing.Rectangle(0, 0, $W, $H)), 0, 0, $srcBg.Width, $srcBg.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
        $g.Restore($state)

        # Subtle inner highlight & outer rounded border
        $penHi = New-Object System.Drawing.Pen (Parse-Hex '#FFFDF9'), 1.0
        $penOuter = New-Object System.Drawing.Pen (Parse-Hex '#DDD2C7'), 1.0
        try {
            $g.DrawPath($penHi, $innerPath)
            $g.DrawPath($penOuter, $outerPath)
        }
        finally {
            $penHi.Dispose()
            $penOuter.Dispose()
        }

        # Compact 194x36 divider positions (x=40 and x=117)
        $g.DrawImage($divSrc, (New-Object System.Drawing.Rectangle(40, 6, 3, 24)), 0, 0, $divSrc.Width, $divSrc.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
        $g.DrawImage($divSrc, (New-Object System.Drawing.Rectangle(117, 6, 3, 24)), 0, 0, $divSrc.Width, $divSrc.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
    }
    finally {
        $outerPath.Dispose()
        $innerPath.Dispose()
        $ia.Dispose()
        $g.Dispose()
        $srcBg.Dispose()
        $divSrc.Dispose()
    }
    return $bar
}

# ============================================================
# Load reference Marshmallow White.avroskin
# ============================================================
Write-Host "Loading reference skin: $sourceSkin"
$doc = New-Object System.Xml.XmlDocument
$doc.PreserveWhitespace = $false
$doc.Load($sourceSkin)
$s = $doc.SelectSingleNode('/Skin')

$m = @{}
foreach ($child in $s.ChildNodes) {
    if ($child.NodeType -eq [System.Xml.XmlNodeType]::Element) {
        $m[$child.Name] = $child
    }
}

# Update metadata
$m['SkinName'].InnerXml        = '<![CDATA[Marshmallow White v2]]>'
$m['SkinVersion'].InnerXml     = '<![CDATA[2.0]]>'
$m['DesignerName'].InnerXml    = '<![CDATA[Shahriyar Shehab]]>'
$m['DesignerComment'].InnerXml = '<![CDATA[Marshmallow White v2 — rebuilt from marshmallow_white_bmp_assets on the 230x36 Rosé Pine Dawn pill layout.]]>'

# Palette constants matching Marshmallow White
$Base         = '#FAF4ED'
$OverBg       = '#907AA9'
$OverFg       = '#FFFAF3'
$DownBg       = '#DFB5B7'
$DownFg       = '#575279'
$BanOverBg    = '#56949F'
$BanOverFg    = '#FFFAF3'
$BanDownBg    = '#DFB5B7'
$BanDownFg    = '#286983'
$LayoutBg     = '#F4ECE3'
$LayoutBorder = '#DFD4C8'
$LayoutFg     = '#575279'
$ExitOverBg   = '#D7827E'
$ExitOverFg   = '#FFFAF3'
$ExitDownBg   = '#B4637A'
$ExitDownFg   = '#FFFAF3'
$Radius       = [float]7.0

# Stacked 194x36 toolbar layout coordinates:
# KeyboardMode on top (Top=3, H=19), KeyboardLayout expand button directly below (Top=23, H=10)
$m['AvroIconLeft'].InnerText       = '6'
$m['AvroIconTop'].InnerText        = '4'
$m['AvroIconWidth'].InnerText      = '30'
$m['AvroIconHeight'].InnerText     = '28'

$m['KeyboardModeLeft'].InnerText   = '47'
$m['KeyboardModeTop'].InnerText    = '3'
$m['KeyboardModeWidth'].InnerText  = '66'
$m['KeyboardModeHeight'].InnerText = '21'

$m['KeyboardLayoutLeft'].InnerText   = '47'
$m['KeyboardLayoutTop'].InnerText    = '24'
$m['KeyboardLayoutWidth'].InnerText  = '66'
$m['KeyboardLayoutHeight'].InnerText = '9'

$m['ToolsLeft'].InnerText          = '124'
$m['ToolsTop'].InnerText           = '4'
$m['ToolsWidth'].InnerText         = '30'
$m['ToolsHeight'].InnerText        = '28'

$m['ExitLeft'].InnerText           = '158'
$m['ExitTop'].InnerText            = '4'
$m['ExitWidth'].InnerText          = '30'
$m['ExitHeight'].InnerText         = '28'

# Keep inactive controls within 194x36 bounds
$m['LayoutViewerLeft'].InnerText   = '97'
$m['AvroMouseLeft'].InnerText      = '124'
$m['WebLeft'].InnerText            = '140'
$m['HelpLeft'].InnerText           = '164'

# 1. TopBarMain (194x36, 32bpp)
$topBmp = Render-TopBar (Join-Path $assetsDir 'bg_toolbar_full.bmp') (Join-Path $assetsDir 'divider_1.bmp')
$m['TopBarMain'].InnerText   = Convert-BmpTo32BppBase64 $topBmp
$m['TopBarWidth'].InnerText  = '194'
$m['TopBarHeight'].InnerText = '36'

# 2. AvroIcon (30x28)
$avroN = Render-AssetFitted     (Join-Path $assetsDir 'icon_logo_o.bmp') 30 28 $Base 2 2
$avroO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_logo_o.bmp') 30 28 $Base $OverBg $OverFg '' $Radius 3 3
$avroD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_logo_o.bmp') 30 28 $Base $DownBg $DownFg '' $Radius 3 3
$m['AvroIconNormal'].InnerText = Convert-BmpTo32BppBase64 $avroN
$m['AvroIconOver'].InnerText   = Convert-BmpTo32BppBase64 $avroO
$m['AvroIconDown'].InnerText   = Convert-BmpTo32BppBase64 $avroD

# 3. KeyboardMode Bangla (66x21, Top=3) — top half of unified split-pill
$banOrig = [System.Drawing.Bitmap]::new((Join-Path $assetsDir 'btn_bangla_active.bmp'))
$banRect = New-Object System.Drawing.Rectangle(55, 55, 212, 71)
try {
    $banN = Render-ModePillFromAsset -CleanedBitmap $banOrig -GlyphCropRect $banRect -W 66 -H 21 -OuterBgHex $Base -PillBgHex '#EAF3F4' -FgHex '#286983' -BorderHex '#C3DCE0' -Radius 6.0 -Threshold 85
    $banO = Render-ModePillFromAsset -CleanedBitmap $banOrig -GlyphCropRect $banRect -W 66 -H 21 -OuterBgHex $Base -PillBgHex $BanOverBg -FgHex $BanOverFg -Radius 6.0 -Threshold 85
    $banD = Render-ModePillFromAsset -CleanedBitmap $banOrig -GlyphCropRect $banRect -W 66 -H 21 -OuterBgHex $Base -PillBgHex $BanDownBg -FgHex $BanDownFg -Radius 6.0 -Threshold 85
}
finally {
    $banOrig.Dispose()
}
$m['KeyboardModeBanglaNormal'].InnerText = Convert-BmpTo32BppBase64 $banN
$m['KeyboardModeBanglaOver'].InnerText   = Convert-BmpTo32BppBase64 $banO
$m['KeyboardModeBanglaDown'].InnerText   = Convert-BmpTo32BppBase64 $banD

# 4. KeyboardMode English (66x21, Top=3) — top half of unified split-pill
$engOrig = [System.Drawing.Bitmap]::new((Join-Path $assetsDir 'btn_english_inactive.bmp'))
$engRect = New-Object System.Drawing.Rectangle(42, 68, 189, 68)
try {
    $engN = Render-ModePillFromAsset -CleanedBitmap $engOrig -GlyphCropRect $engRect -W 66 -H 21 -OuterBgHex $Base -PillBgHex '#FFFAF3' -FgHex '#575279' -BorderHex '#E3D9CE' -Radius 6.0 -Threshold 70
    $engO = Render-ModePillFromAsset -CleanedBitmap $engOrig -GlyphCropRect $engRect -W 66 -H 21 -OuterBgHex $Base -PillBgHex $OverBg    -FgHex $OverFg    -Radius 6.0 -Threshold 70
    $engD = Render-ModePillFromAsset -CleanedBitmap $engOrig -GlyphCropRect $engRect -W 66 -H 21 -OuterBgHex $Base -PillBgHex $DownBg    -FgHex $DownFg    -Radius 6.0 -Threshold 70
}
finally {
    $engOrig.Dispose()
}
$m['KeyboardModeEnglishNormal'].InnerText = Convert-BmpTo32BppBase64 $engN
$m['KeyboardModeEnglishOver'].InnerText   = Convert-BmpTo32BppBase64 $engO
$m['KeyboardModeEnglishDown'].InnerText   = Convert-BmpTo32BppBase64 $engD

# 5. KeyboardLayout (66x9, Top=24) — bottom half of unified split-pill
$layN = Render-LayoutExpandPill 66 9 $Base $LayoutBg $LayoutFg $LayoutBorder 6.0
$layO = Render-LayoutExpandPill 66 9 $Base $OverBg   $OverFg   ''            6.0
$layD = Render-LayoutExpandPill 66 9 $Base $DownBg   $DownFg   ''            6.0
$m['KeyboardLayoutNormal'].InnerText = Convert-BmpTo32BppBase64 $layN
$m['KeyboardLayoutOver'].InnerText   = Convert-BmpTo32BppBase64 $layO
$m['KeyboardLayoutDown'].InnerText   = Convert-BmpTo32BppBase64 $layD

# 6. Tools (30x28)
$toolsN = Render-AssetFitted     (Join-Path $assetsDir 'icon_settings.bmp') 30 28 $Base 2 2
$toolsO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_settings.bmp') 30 28 $Base $OverBg $OverFg '' $Radius 3 3
$toolsD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_settings.bmp') 30 28 $Base $DownBg $DownFg '' $Radius 3 3
$m['ToolsNormal'].InnerText = Convert-BmpTo32BppBase64 $toolsN
$m['ToolsOver'].InnerText   = Convert-BmpTo32BppBase64 $toolsO
$m['ToolsDown'].InnerText   = Convert-BmpTo32BppBase64 $toolsD

# 7. Exit (30x28)
$exitN = Render-AssetFitted     (Join-Path $assetsDir 'icon_exit.bmp') 30 28 $Base 2 2
$exitO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_exit.bmp') 30 28 $Base $ExitOverBg $ExitOverFg '' $Radius 3 3
$exitD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_exit.bmp') 30 28 $Base $ExitDownBg $ExitDownFg '' $Radius 3 3
$m['ExitNormal'].InnerText = Convert-BmpTo32BppBase64 $exitN
$m['ExitOver'].InnerText   = Convert-BmpTo32BppBase64 $exitO
$m['ExitDown'].InnerText   = Convert-BmpTo32BppBase64 $exitD

# 8. Inactive controls (kept Added=0, updated with 32bpp BMPs at exact reference sizes)
$lvN = Render-AssetFitted     (Join-Path $assetsDir 'icon_info.bmp') 30 28 $Base 2 2
$lvO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_info.bmp') 30 28 $Base $OverBg $OverFg '' $Radius 3 3
$lvD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_info.bmp') 30 28 $Base $DownBg $DownFg '' $Radius 3 3
$m['LayoutViewerNormal'].InnerText = Convert-BmpTo32BppBase64 $lvN
$m['LayoutViewerOver'].InnerText   = Convert-BmpTo32BppBase64 $lvO
$m['LayoutViewerDown'].InnerText   = Convert-BmpTo32BppBase64 $lvD

$mouseN = Render-AssetFitted     (Join-Path $assetsDir 'icon_mouse_active.bmp') 30 28 $Base 1 1
$mouseO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_mouse_active.bmp') 30 28 $Base $OverBg $OverFg '' $Radius 3 3
$mouseD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_mouse_active.bmp') 30 28 $Base $DownBg $DownFg '' $Radius 3 3
$m['AvroMouseNormal'].InnerText = Convert-BmpTo32BppBase64 $mouseN
$m['AvroMouseOver'].InnerText   = Convert-BmpTo32BppBase64 $mouseO
$m['AvroMouseDown'].InnerText   = Convert-BmpTo32BppBase64 $mouseD

$webN = Render-AssetFitted     (Join-Path $assetsDir 'icon_web.bmp') 28 28 $Base 2 2
$webO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_web.bmp') 28 28 $Base $OverBg $OverFg '' $Radius 3 3
$webD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_web.bmp') 28 28 $Base $DownBg $DownFg '' $Radius 3 3
$m['WebNormal'].InnerText = Convert-BmpTo32BppBase64 $webN
$m['WebOver'].InnerText   = Convert-BmpTo32BppBase64 $webO
$m['WebDown'].InnerText   = Convert-BmpTo32BppBase64 $webD

$helpN = Render-AssetFitted     (Join-Path $assetsDir 'icon_help.bmp') 28 28 $Base 2 2
$helpO = Render-AssetTintedPill (Join-Path $assetsDir 'icon_help.bmp') 28 28 $Base $OverBg $OverFg '' $Radius 3 3
$helpD = Render-AssetTintedPill (Join-Path $assetsDir 'icon_help.bmp') 28 28 $Base $DownBg $DownFg '' $Radius 3 3
$m['HelpNormal'].InnerText = Convert-BmpTo32BppBase64 $helpN
$m['HelpOver'].InnerText   = Convert-BmpTo32BppBase64 $helpO
$m['HelpDown'].InnerText   = Convert-BmpTo32BppBase64 $helpD

# 9. Preview (230x36 composite of TopBarMain + active Normal buttons)
$previewBmp = New-Object System.Drawing.Bitmap($topBmp)
$pg = [System.Drawing.Graphics]::FromImage($previewBmp)
try {
    $pg.DrawImageUnscaled($avroN,  6,   4)
    $pg.DrawImageUnscaled($banN,   47,  3)
    $pg.DrawImageUnscaled($layN,   47,  24)
    $pg.DrawImageUnscaled($toolsN, 124, 4)
    $pg.DrawImageUnscaled($exitN,  158, 4)
}
finally {
    $pg.Dispose()
}
$m['Preview'].InnerText = Convert-BmpTo32BppBase64 $previewBmp

# Dispose bitmaps
foreach ($b in @($topBmp,$previewBmp,$avroN,$avroO,$avroD,$banN,$banO,$banD,$engN,$engO,$engD,$layN,$layO,$layD,$toolsN,$toolsO,$toolsD,$exitN,$exitO,$exitD,$lvN,$lvO,$lvD,$mouseN,$mouseO,$mouseD,$webN,$webO,$webD,$helpN,$helpO,$helpD)) {
    $b.Dispose()
}

# Save XML cleanly
$settings = New-Object System.Xml.XmlWriterSettings
$settings.Indent = $true
$settings.IndentChars = '  '
$settings.Encoding = New-Object System.Text.UTF8Encoding($false)

$writer = [System.Xml.XmlWriter]::Create($outputSkin, $settings)
try {
    $doc.Save($writer)
}
finally {
    $writer.Close()
}

$sizeKB = [math]::Round((Get-Item $outputSkin).Length / 1KB, 1)
Write-Host "Successfully built: $outputSkin ($sizeKB KB)"
