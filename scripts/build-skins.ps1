<#
.SYNOPSIS
    Builds and updates all .avroskin files in the collection from a single
    theme table using consistent 230x36 pill geometry and 32bpp BMP assets.
#>

param(
    [string]$Workspace = (Split-Path -Parent $PSScriptRoot),
    [string]$TemplateFile = 'Rose Pine Mini.avroskin',
    [switch]$ExportIcons
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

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

function Get-BmpFromBase64 {
    param([string]$Base64)
    $bytes = [Convert]::FromBase64String($Base64.Trim())
    $ms = New-Object System.IO.MemoryStream(, $bytes)
    try {
        $tmp = New-Object System.Drawing.Bitmap($ms)
        return New-Object System.Drawing.Bitmap($tmp)
    }
    finally {
        if ($tmp) { $tmp.Dispose() }
        $ms.Dispose()
    }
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

function Get-GlyphMask {
    param([System.Drawing.Bitmap]$Source, [string]$SrcBgHex, [string]$SrcFgHex)
    $sBg = Parse-Hex $SrcBgHex
    $sFg = Parse-Hex $SrcFgHex
    $vx = [double]($sFg.R - $sBg.R)
    $vy = [double]($sFg.G - $sBg.G)
    $vz = [double]($sFg.B - $sBg.B)
    $lenSq = $vx * $vx + $vy * $vy + $vz * $vz

    $minX = 999; $maxX = -1; $minY = 999; $maxY = -1
    $alpha = New-Object 'double[,]' $Source.Width, $Source.Height
    for ($y = 0; $y -lt $Source.Height; $y++) {
        for ($x = 0; $x -lt $Source.Width; $x++) {
            $p = $Source.GetPixel($x, $y)
            $t = (($p.R - $sBg.R) * $vx + ($p.G - $sBg.G) * $vy + ($p.B - $sBg.B) * $vz) / $lenSq
            if ($t -lt 0.0) { $t = 0.0 }
            if ($t -gt 1.0) { $t = 1.0 }
            $alpha[$x, $y] = $t
            if ($t -gt 0.04) {
                if ($x -lt $minX) { $minX = $x }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    return @{ Alpha = $alpha; MinX = $minX; MaxX = $maxX; MinY = $minY; MaxY = $maxY }
}

function Resize-GlyphMaskToHeight {
    param($Mask, [int]$TargetHeight)
    $srcW = $Mask.MaxX - $Mask.MinX + 1
    $srcH = $Mask.MaxY - $Mask.MinY + 1
    $srcAlpha = $Mask.Alpha
    if ($srcH -eq $TargetHeight) {
        $outAlpha = New-Object 'double[,]' $srcW, $srcH
        for ($y = 0; $y -lt $srcH; $y++) {
            $sy = $Mask.MinY + $y
            for ($x = 0; $x -lt $srcW; $x++) {
                $sx = $Mask.MinX + $x
                $val = $srcAlpha[$sx, $sy]
                $outAlpha[$x, $y] = $val
            }
        }
        return @{ Alpha = $outAlpha; MinX = 0; MaxX = ($srcW - 1); MinY = 0; MaxY = ($srcH - 1) }
    }
    $scale = [double]$TargetHeight / [double]$srcH
    $dstW = [int][Math]::Round($srcW * $scale)
    $dstH = $TargetHeight

    $tmpSrc = New-Object System.Drawing.Bitmap($srcW, $srcH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $tmpDst = New-Object System.Drawing.Bitmap($dstW, $dstH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        for ($y = 0; $y -lt $srcH; $y++) {
            $sy = $Mask.MinY + $y
            for ($x = 0; $x -lt $srcW; $x++) {
                $sx = $Mask.MinX + $x
                $val = $srcAlpha[$sx, $sy]
                $a = [int][Math]::Round($val * 255.0)
                $tmpSrc.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, 255, 255, 255))
            }
        }
        $g = [System.Drawing.Graphics]::FromImage($tmpDst)
        try {
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $g.DrawImage($tmpSrc, 0, 0, $dstW, $dstH)
        }
        finally {
            $g.Dispose()
        }

        $outAlpha = New-Object 'double[,]' $dstW, $dstH
        for ($y = 0; $y -lt $dstH; $y++) {
            for ($x = 0; $x -lt $dstW; $x++) {
                $p = $tmpDst.GetPixel($x, $y)
                $t = [Math]::Min(1.0, ($p.A / 255.0) * 1.12)
                $outAlpha[$x, $y] = $t
            }
        }
        return @{ Alpha = $outAlpha; MinX = 0; MaxX = ($dstW - 1); MinY = 0; MaxY = ($dstH - 1) }
    }
    finally {
        $tmpSrc.Dispose()
        $tmpDst.Dispose()
    }
}

function Get-ThemeVal {
    param([hashtable]$Theme, [string]$Key, $Default)
    if ($Theme.ContainsKey($Key)) { return $Theme[$Key] }
    return $Default
}

function New-PillCanvas {
    param(
        [int]$W,
        [int]$H,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$BorderHex,
        [string]$HighlightHex,
        [bool]$DrawPill,
        [double]$BaseRadius = 6.0,
        [string]$BottomShadowHex = '',
        [string]$AccentMode = '',
        [string]$AccentHex = ''
    )
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.Clear((Parse-Hex $OuterBgHex))

        if ($DrawPill) {
            $maxR = ($H - 1.0) / 2.2
            $r = if ($H -le 12) { [float][Math]::Min($BaseRadius * 0.65, $maxR) } elseif ($H -le 20) { [float][Math]::Min($BaseRadius * 0.85, $maxR) } else { [float][Math]::Min($BaseRadius, $maxR) }
            $r = [float][Math]::Max(1.5, $r)
            $pillPath = New-RoundedRectPath 0.5 0.5 ($W - 1.0) ($H - 1.0) $r
            try {
                $pb = New-Object System.Drawing.SolidBrush((Parse-Hex $PillBgHex))
                try { $g.FillPath($pb, $pillPath) } finally { $pb.Dispose() }

                $hiPad = [int][Math]::Ceiling($r) + 1
                if (-not [string]::IsNullOrEmpty($HighlightHex) -and ($W - 2 * $hiPad) -gt 2) {
                    $penHi = New-Object System.Drawing.Pen((Parse-Hex $HighlightHex), 1.0)
                    try { $g.DrawLine($penHi, $hiPad, 1, ($W - $hiPad - 1), 1) } finally { $penHi.Dispose() }
                }

                if (-not [string]::IsNullOrEmpty($BottomShadowHex) -and ($W - 2 * $hiPad) -gt 2) {
                    $penLo = New-Object System.Drawing.Pen((Parse-Hex $BottomShadowHex), 1.0)
                    try { $g.DrawLine($penLo, $hiPad, ($H - 2), ($W - $hiPad - 1), ($H - 2)) } finally { $penLo.Dispose() }
                }

                if (-not [string]::IsNullOrEmpty($BorderHex)) {
                    $pen = New-Object System.Drawing.Pen((Parse-Hex $BorderHex), 1.0)
                    try { $g.DrawPath($pen, $pillPath) } finally { $pen.Dispose() }
                }
            }
            finally {
                $pillPath.Dispose()
            }

            if (-not [string]::IsNullOrEmpty($AccentMode) -and -not [string]::IsNullOrEmpty($AccentHex)) {
                $ab = New-Object System.Drawing.SolidBrush((Parse-Hex $AccentHex))
                $ap = New-Object System.Drawing.Pen((Parse-Hex $AccentHex), 1.35)
                try {
                    switch ($AccentMode) {
                        'stripe' {
                            $sp = New-RoundedRectPath 4.0 5.5 2.2 ($H - 11.0) 1.1
                            try { $g.FillPath($ab, $sp) } finally { $sp.Dispose() }
                        }
                        'pilltab' {
                            $sp = New-RoundedRectPath 4.5 9.0 3.2 10.0 1.6
                            try { $g.FillPath($ab, $sp) } finally { $sp.Dispose() }
                        }
                        'neonbar' {
                            $sp = New-RoundedRectPath 4.0 6.0 2.0 ($H - 12.0) 1.0
                            try { $g.FillPath($ab, $sp) } finally { $sp.Dispose() }
                            $gp = New-RoundedRectPath ([float](($W - 26.0) / 2.0)) ([float]($H - 2.6)) 26.0 1.2 0.6
                            try { $g.FillPath($ab, $gp) } finally { $gp.Dispose() }
                        }
                        'dot' {
                            $g.FillEllipse($ab, 5.5, [float](($H - 3.2) / 2.0), 3.2, 3.2)
                        }
                        'ring' {
                            $g.DrawEllipse($ap, 5.5, [float](($H - 4.4) / 2.0), 4.4, 4.4)
                        }
                        'bullseye' {
                            $g.DrawEllipse($ap, 5.5, [float](($H - 4.4) / 2.0), 4.4, 4.4)
                            $g.FillEllipse($ab, 6.9, [float](($H - 1.6) / 2.0), 1.6, 1.6)
                        }
                        'topcap' {
                            $tp = New-RoundedRectPath ([float](($W - 22.0) / 2.0)) 2.1 22.0 1.5 0.75
                            try { $g.FillPath($ab, $tp) } finally { $tp.Dispose() }
                        }
                        'underline' {
                            $up = New-RoundedRectPath ([float](($W - 22.0) / 2.0)) ([float]($H - 3.6)) 22.0 1.3 0.65
                            try { $g.FillPath($ab, $up) } finally { $up.Dispose() }
                        }
                    }
                }
                finally {
                    $ap.Dispose()
                    $ab.Dispose()
                }
            }
        }
    }
    finally {
        $g.Dispose()
    }
    return $bmp
}

function Resolve-CustomIconPath {
    param([string]$IconsDir, [string]$ControlFolder, [string]$State)
    if ([string]::IsNullOrEmpty($IconsDir)) { return $null }
    $statePath = Join-Path (Join-Path $IconsDir $ControlFolder) "$State.png"
    if (Test-Path -LiteralPath $statePath) {
        $item = Get-Item -LiteralPath $statePath
        if ($item.Length -gt 0) { return $statePath }
    }
    if ($State -ne 'normal') {
        $normalPath = Join-Path (Join-Path $IconsDir $ControlFolder) 'normal.png'
        if (Test-Path -LiteralPath $normalPath) {
            $item = Get-Item -LiteralPath $normalPath
            if ($item.Length -gt 0) { return $normalPath }
        }
    }
    return $null
}

function Test-IsMonochromeBitmap {
    param([System.Drawing.Bitmap]$Bitmap)
    $hasTransparent = $false
    $firstHueSet = $false
    $r0 = 0; $g0 = 0; $b0 = 0
    $isGrayscale = $true
    $isUniformColor = $true

    for ($y = 0; $y -lt $Bitmap.Height; $y++) {
        for ($x = 0; $x -lt $Bitmap.Width; $x++) {
            $p = $Bitmap.GetPixel($x, $y)
            if ($p.A -lt 250) { $hasTransparent = $true }
            if ($p.A -gt 24) {
                $maxC = [Math]::Max($p.R, [Math]::Max($p.G, $p.B))
                $minC = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
                if (($maxC - $minC) -gt 24) { $isGrayscale = $false }
                if ($p.A -gt 128) {
                    if (-not $firstHueSet) {
                        $r0 = $p.R; $g0 = $p.G; $b0 = $p.B
                        $firstHueSet = $true
                    } elseif ([Math]::Abs($p.R - $r0) -gt 24 -or [Math]::Abs($p.G - $g0) -gt 24 -or [Math]::Abs($p.B - $b0) -gt 24) {
                        $isUniformColor = $false
                    }
                }
            }
        }
    }
    return ($hasTransparent -and ($isGrayscale -or $isUniformColor))
}

function Render-CustomIconPill {
    param(
        [string]$IconPath,
        [int]$W,
        [int]$H,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$BorderHex,
        [string]$HighlightHex,
        [string]$FgHex,
        [bool]$DrawPill,
        [double]$BaseRadius = 6.0,
        [string]$BottomShadowHex = '',
        [string]$AccentMode = '',
        [string]$AccentHex = ''
    )
    $bmp = New-PillCanvas $W $H $OuterBgHex $PillBgHex $BorderHex $HighlightHex $DrawPill $BaseRadius $BottomShadowHex $AccentMode $AccentHex
    $srcRaw = New-Object System.Drawing.Bitmap($IconPath)
    $src = $null
    try {
        # Scale to target button size only if dimensions differ
        if ($srcRaw.Width -eq $W -and $srcRaw.Height -eq $H) {
            $src = New-Object System.Drawing.Bitmap($srcRaw)
        } else {
            $src = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $sg = [System.Drawing.Graphics]::FromImage($src)
            try {
                $sg.Clear([System.Drawing.Color]::Transparent)
                $sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $scale = [Math]::Min([double]$W / [double]$srcRaw.Width, [double]$H / [double]$srcRaw.Height)
                $dw = [float]($srcRaw.Width * $scale)
                $dh = [float]($srcRaw.Height * $scale)
                $dx = [float](($W - $dw) / 2.0)
                $dy = [float](($H - $dh) / 2.0)
                $sg.DrawImage($srcRaw, $dx, $dy, $dw, $dh)
            }
            finally {
                $sg.Dispose()
            }
        }

        if (Test-IsMonochromeBitmap $src) {
            # Tint monochrome/mask PNG using its alpha channel and the theme's foreground color
            $fg = Parse-Hex $FgHex
            $nudgeX = switch ($AccentMode) {
                { $_ -in @('pilltab', 'neonbar', 'ring', 'bullseye') } { 2 }
                default { 0 }
            }
            $nudgeY = switch ($AccentMode) {
                'topcap' { 1 }
                default { 0 }
            }
            for ($y = 0; $y -lt $H; $y++) {
                $sy = $y - $nudgeY
                if ($sy -lt 0 -or $sy -ge $H) { continue }
                for ($x = 0; $x -lt $W; $x++) {
                    $sx = $x - $nudgeX
                    if ($sx -lt 0 -or $sx -ge $W) { continue }
                    $sp = $src.GetPixel($sx, $sy)
                    if ($sp.A -gt 2) {
                        $t = $sp.A / 255.0
                        $bg = $bmp.GetPixel($x, $y)
                        $r  = [int][Math]::Round($bg.R + $t * ($fg.R - $bg.R))
                        $gr = [int][Math]::Round($bg.G + $t * ($fg.G - $bg.G))
                        $b  = [int][Math]::Round($bg.B + $t * ($fg.B - $bg.B))
                        $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $gr, $b))
                    }
                }
            }
        } else {
            # Composite full-color custom PNG onto pill background preserving its colors
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            try {
                $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver
                $g.DrawImage($src, 0, 0, $W, $H)
            }
            finally {
                $g.Dispose()
            }
        }
    }
    finally {
        if ($src) { $src.Dispose() }
        $srcRaw.Dispose()
    }
    return $bmp
}

function Render-PillFromMask {
    param($Mask, [int]$W, [int]$H, [string]$OuterBgHex, [string]$PillBgHex, [string]$BorderHex, [string]$HighlightHex, [string]$FgHex, [bool]$DrawPill, [double]$BaseRadius = 6.0)
    $bmp = New-PillCanvas $W $H $OuterBgHex $PillBgHex $BorderHex $HighlightHex $DrawPill $BaseRadius

    $fg = Parse-Hex $FgHex
    $gw = $Mask.MaxX - $Mask.MinX + 1
    $gh = $Mask.MaxY - $Mask.MinY + 1
    $dstX0 = [int][Math]::Floor(($W - $gw) / 2.0)
    $dstY0 = [int][Math]::Floor(($H - $gh) / 2.0)

    for ($sy = $Mask.MinY; $sy -le $Mask.MaxY; $sy++) {
        for ($sx = $Mask.MinX; $sx -le $Mask.MaxX; $sx++) {
            $t = $Mask.Alpha[$sx, $sy]
            if ($t -gt 0.01) {
                $dx = $dstX0 + ($sx - $Mask.MinX)
                $dy = $dstY0 + ($sy - $Mask.MinY)
                if ($dx -ge 0 -and $dx -lt $W -and $dy -ge 0 -and $dy -lt $H) {
                    $bg = $bmp.GetPixel($dx, $dy)
                    $r = [int][Math]::Round($bg.R + $t * ($fg.R - $bg.R))
                    $gr = [int][Math]::Round($bg.G + $t * ($fg.G - $bg.G))
                    $b = [int][Math]::Round($bg.B + $t * ($fg.B - $bg.B))
                    $bmp.SetPixel($dx, $dy, [System.Drawing.Color]::FromArgb(255, $r, $gr, $b))
                }
            }
        }
    }
    return $bmp
}

function Render-ModePill {
    param(
        [string]$Label,
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$BorderHex,
        [string]$HighlightHex,
        [string]$FgHex,
        [bool]$DrawPill,
        [bool]$TransparentOnly = $false,
        [double]$BaseRadius = 6.0,
        [string]$BottomShadowHex = '',
        [string]$AccentMode = '',
        [string]$AccentHex = ''
    )
    $W = 66; $H = 28
    if ($TransparentOnly) {
        $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $fg = [System.Drawing.Color]::White
        $g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
    } else {
        $bmp = New-PillCanvas $W $H $OuterBgHex $PillBgHex $BorderHex $HighlightHex $DrawPill $BaseRadius $BottomShadowHex $AccentMode $AccentHex
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $fg = Parse-Hex $FgHex
    }
    $g.SmoothingMode    = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode  = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

    $brush = New-Object System.Drawing.SolidBrush($fg)

    $sf = New-Object System.Drawing.StringFormat
    $sf.Alignment     = [System.Drawing.StringAlignment]::Center
    $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
    $xOff = switch ($AccentMode) {
        { $_ -in @('stripe', 'pilltab', 'neonbar', 'ring', 'bullseye') } { 4.5 }
        'dot' { 3.5 }
        default { 0.0 }
    }
    $yOff = switch ($AccentMode) {
        'topcap' { 1.2 }
        'underline' { -1.5 }
        default { 0.0 }
    }

    # Detect Bangla label (contains non-ASCII) -> render supersampled 4x to avoid bitmap hinting artifacts
    $isUnicode = $Label -match '[^\x00-\x7F]'
    if ($isUnicode) {
        $fontFamilies = @('Potro Sans Bangla SemiBold', 'Potro Sans Bangla Medium', 'Nirmala UI', 'Siyam Rupali', 'SolaimanLipi', 'Kalpurush', 'Vrinda', 'Arial Unicode MS', 'Segoe UI')
        $ss = 4
        $chosenFont = $null
        foreach ($fname in $fontFamilies) {
            try {
                $ff = New-Object System.Drawing.FontFamily($fname)
                if ($ff.IsStyleAvailable([System.Drawing.FontStyle]::Regular)) {
                    $chosenFont = New-Object System.Drawing.Font($ff, (15.0 * $ss), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
                    $ff.Dispose()
                    break
                }
                $ff.Dispose()
            } catch { }
        }
        if (-not $chosenFont) {
            $chosenFont = New-Object System.Drawing.Font('Microsoft Sans Serif', (15.0 * $ss), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
        }

        $hiBmp = New-Object System.Drawing.Bitmap(($W * $ss), ($H * $ss), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $loBmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $hg = [System.Drawing.Graphics]::FromImage($hiBmp)
            try {
                $hg.Clear([System.Drawing.Color]::Transparent)
                $hg.SmoothingMode     = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
                $hg.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $hg.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
                $hiBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
                try {
                    $hiRect = New-Object System.Drawing.RectangleF(($xOff * $ss), ($yOff * $ss), (($W - $xOff) * $ss), ($H * $ss))
                    $hg.DrawString($Label, $chosenFont, $hiBrush, $hiRect, $sf)
                }
                finally {
                    $hiBrush.Dispose()
                }
            }
            finally {
                $hg.Dispose()
            }

            $lg = [System.Drawing.Graphics]::FromImage($loBmp)
            try {
                $lg.Clear([System.Drawing.Color]::Transparent)
                $lg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
                $lg.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
                $lg.DrawImage($hiBmp, 0, 0, $W, $H)
            }
            finally {
                $lg.Dispose()
            }

            # Boost stem alpha slightly (1.20x) so downsampled Bangla strokes stay crisp and match English weight
            for ($py = 0; $py -lt $H; $py++) {
                for ($px = 0; $px -lt $W; $px++) {
                    $sp = $loBmp.GetPixel($px, $py)
                    if ($sp.A -gt 2) {
                        $t = [Math]::Min(1.0, ($sp.A / 255.0) * 1.20)
                        if ($TransparentOnly) {
                            $a = [int][Math]::Round($t * 255.0)
                            $bmp.SetPixel($px, $py, [System.Drawing.Color]::FromArgb($a, 255, 255, 255))
                        } else {
                            $bg = $bmp.GetPixel($px, $py)
                            $r  = [int][Math]::Round($bg.R + $t * ($fg.R - $bg.R))
                            $gr = [int][Math]::Round($bg.G + $t * ($fg.G - $bg.G))
                            $b  = [int][Math]::Round($bg.B + $t * ($fg.B - $bg.B))
                            $bmp.SetPixel($px, $py, [System.Drawing.Color]::FromArgb(255, $r, $gr, $b))
                        }
                    }
                }
            }
        }
        finally {
            $loBmp.Dispose()
            $hiBmp.Dispose()
        }
    } else {
        $chosenFont = New-Object System.Drawing.Font('Segoe UI', 8.25, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Point)
        $rect = New-Object System.Drawing.RectangleF($xOff, $yOff, ($W - $xOff), $H)
        $g.DrawString($Label, $chosenFont, $brush, $rect, $sf)
    }

    $sf.Dispose(); $chosenFont.Dispose(); $brush.Dispose(); $g.Dispose()
    return $bmp
}

function New-SupersampledIconBitmap {
    param([int]$W, [int]$H, [scriptblock]$DrawAction, [int]$Scale = 4)
    $hi = New-Object System.Drawing.Bitmap(($W * $Scale), ($H * $Scale), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $lo = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        $hg = [System.Drawing.Graphics]::FromImage($hi)
        try {
            $hg.Clear([System.Drawing.Color]::Transparent)
            $hg.SmoothingMode   = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
            $hg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            & $DrawAction $hg $Scale
        }
        finally {
            $hg.Dispose()
        }
        $lg = [System.Drawing.Graphics]::FromImage($lo)
        try {
            $lg.Clear([System.Drawing.Color]::Transparent)
            $lg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $lg.PixelOffsetMode   = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
            $lg.DrawImage($hi, 0, 0, $W, $H)
        }
        finally {
            $lg.Dispose()
        }
        return New-Object System.Drawing.Bitmap($lo)
    }
    finally {
        $lo.Dispose()
        $hi.Dispose()
    }
}

function Merge-ForegroundMaskOntoBitmap {
    param([System.Drawing.Bitmap]$Target, [System.Drawing.Bitmap]$MaskBmp, [string]$FgHex, [double]$AlphaBoost = 1.0)
    $fg = Parse-Hex $FgHex
    for ($y = 0; $y -lt $Target.Height; $y++) {
        for ($x = 0; $x -lt $Target.Width; $x++) {
            $sp = $MaskBmp.GetPixel($x, $y)
            if ($sp.A -gt 2) {
                $t = [Math]::Min(1.0, ($sp.A / 255.0) * $AlphaBoost)
                $bg = $Target.GetPixel($x, $y)
                $r  = [int][Math]::Round($bg.R + $t * ($fg.R - $bg.R))
                $gr = [int][Math]::Round($bg.G + $t * ($fg.G - $bg.G))
                $b  = [int][Math]::Round($bg.B + $t * ($fg.B - $bg.B))
                $Target.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $gr, $b))
            }
        }
    }
}

function Render-KeyboardLayoutPill {
    param(
        [string]$OuterBgHex,
        [string]$PillBgHex,
        [string]$BorderHex,
        [string]$HighlightHex,
        [string]$FgHex,
        [bool]$DrawPill,
        [bool]$TransparentOnly = $false,
        [double]$BaseRadius = 6.0,
        [string]$BottomShadowHex = '',
        [string]$IconSet = 'classic'
    )
    $W = 42; $H = 28
    if ($IconSet -eq 'modern') {
        $maskBmp = New-SupersampledIconBitmap $W $H {
            param($g, $s)
            $white = [System.Drawing.Color]::White
            $br = New-Object System.Drawing.SolidBrush($white)
            $penTile = New-Object System.Drawing.Pen($white, (1.3 * $s))
            $penChev = New-Object System.Drawing.Pen($white, (1.65 * $s))
            $penChev.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
            $penChev.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
            $penChev.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            try {
                $tiles = @(
                    @{ X = 8.5;  Y = 7.5;  Fill = $true },
                    @{ X = 16.0; Y = 7.5;  Fill = $false },
                    @{ X = 8.5;  Y = 15.0; Fill = $false },
                    @{ X = 16.0; Y = 15.0; Fill = $false }
                )
                foreach ($tile in $tiles) {
                    $tp = New-RoundedRectPath ($tile.X * $s) ($tile.Y * $s) (5.0 * $s) (5.0 * $s) (0.9 * $s)
                    try {
                        if ($tile.Fill) { $g.FillPath($br, $tp) }
                        $g.DrawPath($penTile, $tp)
                    }
                    finally {
                        $tp.Dispose()
                    }
                }
                $g.DrawLine($penChev, (25.8 * $s), (12.2 * $s), (29.6 * $s), (16.0 * $s))
                $g.DrawLine($penChev, (29.6 * $s), (16.0 * $s), (33.4 * $s), (12.2 * $s))
            }
            finally {
                $penChev.Dispose()
                $penTile.Dispose()
                $br.Dispose()
            }
        }

        if ($TransparentOnly) { return $maskBmp }
        $bmp = New-PillCanvas $W $H $OuterBgHex $PillBgHex $BorderHex $HighlightHex $DrawPill $BaseRadius $BottomShadowHex
        try {
            Merge-ForegroundMaskOntoBitmap $bmp $maskBmp $FgHex 1.08
        }
        finally {
            $maskBmp.Dispose()
        }
        return $bmp
    }

    if ($TransparentOnly) {
        $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $fg = [System.Drawing.Color]::White
        $g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
    } else {
        $bmp = New-PillCanvas $W $H $OuterBgHex $PillBgHex $BorderHex $HighlightHex $DrawPill $BaseRadius $BottomShadowHex
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $fg = Parse-Hex $FgHex
    }
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

    $brush = New-Object System.Drawing.SolidBrush($fg)
    $penTile = New-Object System.Drawing.Pen($fg, 1.2)
    $penChev = New-Object System.Drawing.Pen($fg, 1.65)
    $penChev.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $penChev.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
    $penChev.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round

    try {
        $tileActive = New-RoundedRectPath 8.5  7.5  5.0 5.0 0.9
        $tileTR     = New-RoundedRectPath 16.0 7.5  5.0 5.0 0.9
        $tileBL     = New-RoundedRectPath 8.5  15.0 5.0 5.0 0.9
        $tileBR     = New-RoundedRectPath 16.0 15.0 5.0 5.0 0.9
        try {
            $g.FillPath($brush, $tileActive)
            $g.DrawPath($penTile, $tileActive)
            $g.DrawPath($penTile, $tileTR)
            $g.DrawPath($penTile, $tileBL)
            $g.DrawPath($penTile, $tileBR)
        }
        finally {
            $tileActive.Dispose(); $tileTR.Dispose(); $tileBL.Dispose(); $tileBR.Dispose()
        }

        $g.DrawLine($penChev, 25.8, 12.2, 29.6, 16.0)
        $g.DrawLine($penChev, 29.6, 16.0, 33.4, 12.2)
    }
    finally {
        $penChev.Dispose()
        $penTile.Dispose()
        $brush.Dispose()
        $g.Dispose()
    }
    return $bmp
}

function Render-VectorPill30x28 {
    param([string]$Kind, [string]$OuterBgHex, [string]$PillBgHex, [string]$FgHex, [bool]$DrawPill, [bool]$TransparentOnly = $false, [double]$BaseRadius = 6.0, [string]$IconSet = 'classic')
    if ($IconSet -eq 'modern') {
        $maskBmp = New-SupersampledIconBitmap 30 28 {
            param($g, $s)
            $white = [System.Drawing.Color]::White
            $pen = New-Object System.Drawing.Pen($white, (1.55 * $s))
            $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
            $pen.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
            $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
            try {
                switch ($Kind) {
                    'Tools' {
                        # Precision 8-tooth settings gear
                        $cx = 15.0 * $s; $cy = 14.0 * $s
                        $rOut = 7.8 * $s; $rIn = 5.6 * $s
                        $pts = New-Object System.Collections.Generic.List[System.Drawing.PointF]
                        $n = 8
                        for ($i = 0; $i -lt $n; $i++) {
                            $a0 = ($i * 2.0 * [Math]::PI / $n) - 0.16
                            $a1 = ($i * 2.0 * [Math]::PI / $n) + 0.16
                            $a2 = (($i + 0.5) * 2.0 * [Math]::PI / $n) - 0.18
                            $a3 = (($i + 0.5) * 2.0 * [Math]::PI / $n) + 0.18
                            $pts.Add([System.Drawing.PointF]::new([float]($cx + $rOut * [Math]::Cos($a0)), [float]($cy + $rOut * [Math]::Sin($a0))))
                            $pts.Add([System.Drawing.PointF]::new([float]($cx + $rOut * [Math]::Cos($a1)), [float]($cy + $rOut * [Math]::Sin($a1))))
                            $pts.Add([System.Drawing.PointF]::new([float]($cx + $rIn  * [Math]::Cos($a2)), [float]($cy + $rIn  * [Math]::Sin($a2))))
                            $pts.Add([System.Drawing.PointF]::new([float]($cx + $rIn  * [Math]::Cos($a3)), [float]($cy + $rIn  * [Math]::Sin($a3))))
                        }
                        $g.DrawPolygon($pen, $pts.ToArray())
                        $g.DrawEllipse($pen, [float]($cx - 2.4 * $s), [float]($cy - 2.4 * $s), [float](4.8 * $s), [float](4.8 * $s))
                    }
                    'Exit' {
                        # Open door frame + right arrow
                        $door = New-Object System.Drawing.Drawing2D.GraphicsPath
                        try {
                            $door.AddLine((17.0 * $s), (6.5 * $s), (10.5 * $s), (6.5 * $s))
                            $door.AddArc((8.0 * $s), (6.5 * $s), (4.0 * $s), (4.0 * $s), 270, -90)
                            $door.AddLine((8.0 * $s), (8.5 * $s), (8.0 * $s), (19.5 * $s))
                            $door.AddArc((8.0 * $s), (17.5 * $s), (4.0 * $s), (4.0 * $s), 180, -90)
                            $door.AddLine((10.5 * $s), (21.5 * $s), (17.0 * $s), (21.5 * $s))
                            $g.DrawPath($pen, $door)
                        }
                        finally {
                            $door.Dispose()
                        }
                        $g.DrawLine($pen, (13.5 * $s), (14.0 * $s), (22.5 * $s), (14.0 * $s))
                        $g.DrawLine($pen, (19.5 * $s), (11.0 * $s), (22.5 * $s), (14.0 * $s))
                        $g.DrawLine($pen, (19.5 * $s), (17.0 * $s), (22.5 * $s), (14.0 * $s))
                    }
                }
            }
            finally {
                $pen.Dispose()
            }
        }

        if ($TransparentOnly) { return $maskBmp }
        $bmp = New-PillCanvas 30 28 $OuterBgHex $PillBgHex '' '' $DrawPill $BaseRadius
        try {
            Merge-ForegroundMaskOntoBitmap $bmp $maskBmp $FgHex 1.08
        }
        finally {
            $maskBmp.Dispose()
        }
        return $bmp
    }

    if ($TransparentOnly) {
        $bmp = New-Object System.Drawing.Bitmap(30, 28, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $fg = [System.Drawing.Color]::White
        $g.Clear([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
        $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
    } else {
        $activeBgHex = if ($DrawPill) { $PillBgHex } else { $OuterBgHex }
        $bmp = New-PillCanvas 30 28 $OuterBgHex $PillBgHex '' '' $DrawPill $BaseRadius
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $fg = Parse-Hex $FgHex
        $bgBrush = New-Object System.Drawing.SolidBrush((Parse-Hex $activeBgHex))
    }
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

    $pen = New-Object System.Drawing.Pen($fg, 1.6)
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    $brush = New-Object System.Drawing.SolidBrush($fg)

    switch ($Kind) {
        'Tools' {
            $tracks = @(
                @{ Y = 9.0;  KnobX = 19.0 },
                @{ Y = 14.0; KnobX = 12.5 },
                @{ Y = 19.0; KnobX = 19.0 }
            )
            foreach ($tr in $tracks) {
                $y = [float]$tr.Y
                $kx = [float]$tr.KnobX
                $g.DrawLine($pen, 6.0, $y, 24.0, $y)
                if ($TransparentOnly) { $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy }
                $g.FillEllipse($bgBrush, ($kx - 2.1), ($y - 2.1), 4.2, 4.2)
                if ($TransparentOnly) { $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceOver }
                $g.DrawEllipse($pen, ($kx - 2.1), ($y - 2.1), 4.2, 4.2)
            }
        }
        'Exit' {
            $door = New-Object System.Drawing.Drawing2D.GraphicsPath
            $door.AddLine(17.5, 7.0, 10.5, 7.0)
            $door.AddArc(8.5, 7.0, 4.0, 4.0, 270, -90)
            $door.AddLine(8.5, 9.0, 8.5, 20.5)
            $door.AddArc(8.5, 18.5, 4.0, 4.0, 180, -90)
            $door.AddLine(10.5, 22.5, 17.5, 22.5)
            $g.DrawPath($pen, $door)
            $door.Dispose()

            $g.DrawLine($pen, 14.0, 14.5, 23.0, 14.5)
            $g.DrawLine($pen, 20.2, 11.5, 23.0, 14.5)
            $g.DrawLine($pen, 20.2, 17.5, 23.0, 14.5)
        }
    }

    $bgBrush.Dispose(); $brush.Dispose(); $pen.Dispose(); $g.Dispose()
    return $bmp
}

function Export-MaskToPng {
    param($Mask, [int]$W, [int]$H, [string]$OutPath)
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        for ($y = 0; $y -lt $H; $y++) {
            for ($x = 0; $x -lt $W; $x++) {
                $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 255, 255, 255))
            }
        }
        $gw = $Mask.MaxX - $Mask.MinX + 1
        $gh = $Mask.MaxY - $Mask.MinY + 1
        $dstX0 = [int][Math]::Floor(($W - $gw) / 2.0)
        $dstY0 = [int][Math]::Floor(($H - $gh) / 2.0)
        for ($sy = $Mask.MinY; $sy -le $Mask.MaxY; $sy++) {
            for ($sx = $Mask.MinX; $sx -le $Mask.MaxX; $sx++) {
                $t = $Mask.Alpha[$sx, $sy]
                if ($t -gt 0.01) {
                    $dx = $dstX0 + ($sx - $Mask.MinX)
                    $dy = $dstY0 + ($sy - $Mask.MinY)
                    if ($dx -ge 0 -and $dx -lt $W -and $dy -ge 0 -and $dy -lt $H) {
                        $a = [int][Math]::Min(255, [Math]::Round($t * 255.0))
                        $bmp.SetPixel($dx, $dy, [System.Drawing.Color]::FromArgb($a, 255, 255, 255))
                    }
                }
            }
        }
        $parent = Split-Path -Parent $OutPath
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    }
    finally {
        $bmp.Dispose()
    }
}

function Build-TopBar {
    param(
        [int]$W,
        [int]$H,
        [string]$BaseHex,
        [string]$OuterBorderHex,
        [string]$TopHighlightHex,
        [string]$DividerHex,
        [string]$DividerStyle = 'solid',
        [string]$TopGlowHex = '',
        [string]$BottomShadowHex = '',
        [string]$DividerAccentHex = ''
    )
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format32bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear((Parse-Hex $BaseHex))

    $penHi = New-Object System.Drawing.Pen((Parse-Hex $TopHighlightHex), 1.0)
    $g.DrawLine($penHi, 1, 1, ($W - 2), 1)
    $penHi.Dispose()

    if (-not [string]::IsNullOrEmpty($TopGlowHex)) {
        $penGlow = New-Object System.Drawing.Pen((Parse-Hex $TopGlowHex), 1.0)
        $g.DrawLine($penGlow, 39, 1, ($W - 40), 1)
        $penGlow.Dispose()
    }

    if (-not [string]::IsNullOrEmpty($BottomShadowHex)) {
        $penLo = New-Object System.Drawing.Pen((Parse-Hex $BottomShadowHex), 1.0)
        $g.DrawLine($penLo, 1, ($H - 2), ($W - 2), ($H - 2))
        $penLo.Dispose()
    }

    $penOuter = New-Object System.Drawing.Pen((Parse-Hex $OuterBorderHex), 1.0)
    $g.DrawRectangle($penOuter, 0, 0, ($W - 1), ($H - 1))
    $penOuter.Dispose()

    # Group dividers: after [AvroIcon] and after [Language + Layout Selector]
    $divXs = @(39, 159)
    $penDiv = New-Object System.Drawing.Pen((Parse-Hex $DividerHex), 1.0)
    $divBrush = New-Object System.Drawing.SolidBrush((Parse-Hex $DividerHex))
    $accentHex = if ([string]::IsNullOrEmpty($DividerAccentHex)) { $DividerHex } else { $DividerAccentHex }
    $penAcc = New-Object System.Drawing.Pen((Parse-Hex $accentHex), 1.0)

    $accBrush = New-Object System.Drawing.SolidBrush((Parse-Hex $accentHex))

    foreach ($dx in $divXs) {
        switch ($DividerStyle) {
            'dots' {
                foreach ($dy in @(11.0, 17.0, 23.0)) {
                    $g.FillEllipse($divBrush, [float]($dx - 0.8), [float]$dy, 2.0, 2.0)
                }
            }
            'leaf' {
                $idx = 0
                foreach ($dy in @(9.5, 14.0, 18.5, 23.0)) {
                    $b = if ($idx % 2 -eq 0) { $divBrush } else { $accBrush }
                    $g.FillEllipse($b, [float]($dx - 0.8), [float]$dy, 1.9, 1.9)
                    $idx++
                }
            }
            'segmented' {
                $g.DrawLine($penDiv, $dx, 8, $dx, 15)
                $g.DrawLine($penAcc, $dx, 17, $dx, 18)
                $g.DrawLine($penDiv, $dx, 20, $dx, 27)
            }
            'notch' {
                $g.DrawLine($penDiv, $dx, 8, $dx, 14)
                $g.FillRectangle($accBrush, [float]($dx - 0.6), 16.5, 2.2, 2.2)
                $g.DrawLine($penDiv, $dx, 21, $dx, 27)
            }
            'brackets' {
                $g.DrawLine($penDiv, $dx, 7, $dx, 11)
                $g.FillEllipse($accBrush, [float]($dx - 0.7), 16.8, 2.0, 2.0)
                $g.DrawLine($penDiv, $dx, 24, $dx, 28)
            }
            'neon' {
                $g.DrawLine($penDiv, $dx, 8, $dx, 27)
                $g.DrawLine($penAcc, $dx, 13, $dx, 22)
            }
            'tapered' {
                $g.DrawLine($penDiv, $dx, 9, $dx, 26)
                $g.DrawLine($penAcc, $dx, 13, $dx, 22)
            }
            default {
                $g.DrawLine($penDiv, $dx, 9, $dx, 26)
            }
        }
    }

    $accBrush.Dispose(); $penAcc.Dispose(); $divBrush.Dispose(); $penDiv.Dispose()
    $g.Dispose()
    return $bmp
}

function Save-SkinXml {
    param([xml]$Doc, [string]$Path)
    $settings = New-Object System.Xml.XmlWriterSettings
    $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
    $settings.Indent = $true
    $settings.IndentChars = '  '
    $writer = [System.Xml.XmlWriter]::Create($Path, $settings)
    try { $Doc.Save($writer) } finally { $writer.Dispose() }
}

# Extract base glyph mask for AvroIcon from template (auto-detect foreground peak relative to corner bg)
$tplPath = Join-Path $Workspace $TemplateFile
[xml]$tplDoc = Get-Content -LiteralPath $tplPath -Raw -Encoding UTF8
$tplMap = @{}
foreach ($n in $tplDoc.Skin.ChildNodes) { $tplMap[$n.Name] = $n }

$avroSrc = Get-BmpFromBase64 $tplMap['AvroIconNormal'].InnerText
$bgCorner = $avroSrc.GetPixel(0, 0)
$bgHex = "#{0:X2}{1:X2}{2:X2}" -f $bgCorner.R, $bgCorner.G, $bgCorner.B
$bestDist = -1.0
$fgHex = '#C4A7E7'
for ($py = 0; $py -lt $avroSrc.Height; $py++) {
    for ($px = 0; $px -lt $avroSrc.Width; $px++) {
        $p = $avroSrc.GetPixel($px, $py)
        $dr = $p.R - $bgCorner.R; $dg = $p.G - $bgCorner.G; $db = $p.B - $bgCorner.B
        $dist = $dr * $dr + $dg * $dg + $db * $db
        if ($dist -gt $bestDist) {
            $bestDist = $dist
            $fgHex = "#{0:X2}{1:X2}{2:X2}" -f $p.R, $p.G, $p.B
        }
    }
}
$avroMask = Resize-GlyphMaskToHeight (Get-GlyphMask $avroSrc $bgHex $fgHex) 17
$avroSrc.Dispose()

# ENG/BAN labels are rendered as vector text — no bitmap extraction needed
$EngLabel = 'English'
$BanLabel = 'বাংলা'    # full Bangla word

$iconsDir = Join-Path $Workspace 'icons'

if ($ExportIcons) {
    $avroOut = Join-Path $iconsDir 'avro-icon\normal.png'
    Export-MaskToPng $avroMask 30 28 $avroOut

    $engOut = Join-Path $iconsDir 'keyboard-mode\english\normal.png'
    $engBmp = Render-ModePill $EngLabel '' '' '' '' '#FFFFFF' $false $true
    try { $engBmp.Save($engOut, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $engBmp.Dispose() }

    $banOut = Join-Path $iconsDir 'keyboard-mode\bangla\normal.png'
    $banBmp = Render-ModePill $BanLabel '' '' '' '' '#FFFFFF' $false $true
    try { $banBmp.Save($banOut, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $banBmp.Dispose() }

    $layoutOut = Join-Path $iconsDir 'keyboard-layout\normal.png'
    $layoutBmp = Render-KeyboardLayoutPill '' '' '' '' '#FFFFFF' $false $true
    try { $layoutBmp.Save($layoutOut, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $layoutBmp.Dispose() }

    $vecFolders = @{
        'Tools'          = 'tools'
        'Exit'           = 'exit'
    }
    foreach ($kind in $vecFolders.Keys) {
        $outPng = Join-Path $iconsDir "$($vecFolders[$kind])\normal.png"
        $vb = Render-VectorPill30x28 $kind '' '' '#FFFFFF' $false $true
        try { $vb.Save($outPng, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $vb.Dispose() }
    }
    Write-Output "Exported starter transparent PNG icons to $iconsDir"
}

function Set-SkinButtonStates {
    param(
        [hashtable]$NodeMap,
        [string]$XmlPrefix,
        [string]$IconsDir,
        [string]$IconFolder,
        [int]$W,
        [int]$H,
        [double]$BaseRadius,
        [hashtable[]]$States,
        [bool]$SkipCustomIcons = $false
    )
    foreach ($st in $States) {
        $customPath = if ($SkipCustomIcons) { $null } else { Resolve-CustomIconPath $IconsDir $IconFolder $st.State }
        $bottomShadow = Get-ThemeVal $st 'BottomShadow' ''
        $accentMode   = Get-ThemeVal $st 'AccentMode' ''
        $accentHex    = Get-ThemeVal $st 'AccentHex' ''
        if ($customPath) {
            $bmp = Render-CustomIconPill $customPath $W $H $st.OuterBg $st.PillBg $st.Border $st.Highlight $st.Fg $st.DrawPill $BaseRadius $bottomShadow $accentMode $accentHex
        } else {
            $bmp = & $st.Fallback
        }
        try {
            $NodeMap["$XmlPrefix$($st.XmlSuffix)"].InnerText = Convert-BmpTo32BppBase64 $bmp
        }
        finally {
            $bmp.Dispose()
        }
    }
}

$themes = @(
    @{
        File = 'Marshmallow White.avroskin'
        SkinName = 'Marshmallow White'
        SkinVersion = '2.0'
        DesignerComment = 'Soft pillowy cream toolbar on a Rosé Pine Dawn palette, featuring dotted dividers, a warm rose Avro emblem, pastel indicator dots, and pine Bangla accents.'
        Base = '#FAF4ED'; OuterBorder = '#DDD2C7'; TopHighlight = '#FFFDF9'; TopGlow = '#FFFFFF'; TopBottomShadow = '#E9DFD4'
        Divider = '#CFC2B5'; DividerStyle = 'dots'; DividerAccent = '#CFC2B5'
        PillRadius = 7.0; PillBottomShadow = '#E2D6CA'
        Fg = '#575279'; AvroFg = '#B4637A'; ExitFg = '#D7827E'
        EngNormalBg = '#FFFAF3'; EngBorder = '#E3D9CE'; EngHighlight = '#FFFFFF'
        ModeAccent = 'dot'; EngAccentHex = '#907AA9'; BanAccentHex = '#286983'
        BanNormalBg = '#EAF3F4'; BanBorder = '#C3DCE0'; BanHighlight = '#F7FBFC'; BanFg = '#286983'
        BanOverBg = '#56949F'; BanOverFg = '#FFFAF3'
        BanDownBg = '#DFB5B7'; BanDownFg = '#286983'
        LayoutBarBg = '#F4ECE3'; LayoutBarBorder = '#DFD4C8'
        OverBg = '#907AA9'; OverFg = '#FFFAF3'
        DownBg = '#DFB5B7'; DownFg = '#575279'
        ExitOverBg = '#D7827E'; ExitOverFg = '#FFFAF3'
        ExitDownBg = '#B4637A'; ExitDownFg = '#FFFAF3'
    },
    @{
        File = 'Rose Pine Mini.avroskin'
        SkinName = 'Rose Pine Mini Tune'
        SkinVersion = '3.0'
        DesignerComment = 'Deep dusk-violet Rosé Pine toolbar with a warm gold Avro emblem, iris controls, underline-accented foam-cyan Bangla badge, and rose-love exit feedback.'
        Base = '#1F1D2E'; OuterBorder = '#35314C'; TopHighlight = '#2A273F'; TopGlow = '#564D80'; TopBottomShadow = ''
        Divider = '#35314C'; DividerStyle = 'solid'; DividerAccent = '#524B75'
        PillRadius = 5.0; PillBottomShadow = ''
        Fg = '#C4A7E7'; AvroFg = '#F6C177'; ExitFg = '#C4A7E7'
        EngNormalBg = '#26233A'; EngBorder = '#3E3959'; EngHighlight = '#322D4A'
        ModeAccent = 'underline'; EngAccentHex = '#6E6A86'; BanAccentHex = '#9CCFD8'
        BanNormalBg = '#20313C'; BanBorder = '#365061'; BanHighlight = '#2B4150'; BanFg = '#9CCFD8'
        BanOverBg = '#9CCFD8'; BanOverFg = '#191724'
        BanDownBg = '#74A3AD'; BanDownFg = '#191724'
        LayoutBarBg = '#26233A'; LayoutBarBorder = '#3E3959'
        OverBg = '#C4A7E7'; OverFg = '#191724'
        DownBg = '#907AA9'; DownFg = '#191724'
        ExitOverBg = '#EB6F92'; ExitOverFg = '#191724'
        ExitDownBg = '#B75672'; ExitDownFg = '#191724'
    },
    @{
        File = 'Rose Pine Moon.avroskin'
        SkinName = 'Rose Pine Moon'
        SkinVersion = '2.0'
        DesignerComment = 'Serene twilight-indigo Rosé Pine Moon toolbar with borderless glass mode pills, moonlight-silver icons, rose Avro & exit accents, and tapered dividers.'
        Base = '#232136'; OuterBorder = '#3B3759'; TopHighlight = '#2D2A45'; TopGlow = '#595385'; TopBottomShadow = ''
        Divider = '#363252'; DividerStyle = 'tapered'; DividerAccent = '#5B5582'
        PillRadius = 6.0; PillBottomShadow = ''
        Fg = '#E0DEF4'; AvroFg = '#EA9A97'; ExitFg = '#EA9A97'
        EngNormalBg = '#2E2B48'; EngBorder = ''; EngHighlight = '#3B375A'
        ModeAccent = 'none'; EngAccentHex = ''; BanAccentHex = ''
        BanNormalBg = '#243947'; BanBorder = ''; BanHighlight = '#304B5C'; BanFg = '#9CCFD8'
        BanOverBg = '#9CCFD8'; BanOverFg = '#232136'
        BanDownBg = '#77A6AF'; BanDownFg = '#232136'
        LayoutBarBg = '#2B2843'; LayoutBarBorder = ''
        OverBg = '#C4A7E7'; OverFg = '#232136'
        DownBg = '#907AA9'; DownFg = '#232136'
        ExitOverBg = '#EB6F92'; ExitOverFg = '#232136'
        ExitDownBg = '#C25575'; ExitDownFg = '#232136'
    },
    @{
        File = 'Obsidian.avroskin'
        SkinName = 'Obsidian'
        SkinVersion = '2.0'
        DesignerComment = 'Carbon-black technical toolbar inspired by Obsidian dark mode, featuring sharp 3px geometry, cyan edge glow, left-striped mode pills, segmented dividers, and crimson exit cue.'
        Base = '#0D1117'; OuterBorder = '#212832'; TopHighlight = '#161C24'; TopGlow = '#1F636B'; TopBottomShadow = ''
        Divider = '#1F2933'; DividerStyle = 'segmented'; DividerAccent = '#39C5CF'
        PillRadius = 3.0; PillBottomShadow = ''
        Fg = '#39C5CF'; AvroFg = '#56D4DD'; ExitFg = '#F85149'
        EngNormalBg = '#151B23'; EngBorder = '#28323E'; EngHighlight = '#1E2733'
        ModeAccent = 'stripe'; EngAccentHex = '#39C5CF'; BanAccentHex = '#79E2EA'
        BanNormalBg = '#10252B'; BanBorder = '#214E57'; BanHighlight = '#193940'; BanFg = '#79E2EA'
        BanOverBg = '#56D4DD'; BanOverFg = '#0D1117'
        BanDownBg = '#2B939B'; BanDownFg = '#0D1117'
        LayoutBarBg = '#131922'; LayoutBarBorder = '#243540'
        OverBg = '#39C5CF'; OverFg = '#0D1117'
        DownBg = '#238790'; DownFg = '#0D1117'
        ExitOverBg = '#F85149'; ExitOverFg = '#0D1117'
        ExitDownBg = '#C93B35'; ExitDownFg = '#FFFFFF'
    },
    @{
        File = 'Catppuccin Mocha.avroskin'
        SkinName = 'Catppuccin Mocha'
        SkinVersion = '1.0'
        IconSet = 'modern'
        DesignerComment = 'Warm espresso-charcoal Catppuccin Mocha toolbar with top-cap tab accents, notched dividers, peach Avro emblem, mauve controls, and teal Bangla badge.'
        Base = '#1E1E2E'; OuterBorder = '#36374A'; TopHighlight = '#29293D'; TopGlow = '#6C7086'; TopBottomShadow = ''
        Divider = '#383A4E'; DividerStyle = 'notch'; DividerAccent = '#CBA6F7'
        PillRadius = 6.5; PillBottomShadow = ''
        Fg = '#CBA6F7'; AvroFg = '#FAB387'; ExitFg = '#F38BA8'
        EngNormalBg = '#28293D'; EngBorder = '#45475A'; EngHighlight = '#36384F'
        ModeAccent = 'topcap'; EngAccentHex = '#89B4FA'; BanAccentHex = '#94E2D5'
        BanNormalBg = '#1E3336'; BanBorder = '#365E63'; BanHighlight = '#29484D'; BanFg = '#94E2D5'
        BanOverBg = '#94E2D5'; BanOverFg = '#1E1E2E'
        BanDownBg = '#6BB3A8'; BanDownFg = '#1E1E2E'
        LayoutBarBg = '#26273B'; LayoutBarBorder = '#45475A'
        OverBg = '#CBA6F7'; OverFg = '#1E1E2E'
        DownBg = '#9B7BC2'; DownFg = '#1E1E2E'
        ExitOverBg = '#F38BA8'; ExitOverFg = '#1E1E2E'
        ExitDownBg = '#C46883'; ExitDownFg = '#1E1E2E'
    },
    @{
        File = 'Nord Frost.avroskin'
        SkinName = 'Nord Frost'
        SkinVersion = '1.0'
        IconSet = 'modern'
        DesignerComment = 'Arctic Polar Night slate toolbar with frost-cyan controls, Nordic bracket dividers, ring-to-bullseye toggle indicator, and Aurora red exit cue.'
        Base = '#2E3440'; OuterBorder = '#434C5E'; TopHighlight = '#38404F'; TopGlow = '#5E81AC'; TopBottomShadow = ''
        Divider = '#434C5E'; DividerStyle = 'brackets'; DividerAccent = '#88C0D0'
        PillRadius = 4.0; PillBottomShadow = ''
        Fg = '#ECEFF4'; AvroFg = '#88C0D0'; ExitFg = '#BF616A'
        EngNormalBg = '#3B4252'; EngBorder = '#4C566A'; EngHighlight = '#464F62'
        ModeAccent = 'ring'; BanModeAccent = 'bullseye'; EngAccentHex = '#81A1C1'; BanAccentHex = '#8FBCBB'
        BanNormalBg = '#2B3E44'; BanBorder = '#43646E'; BanHighlight = '#375058'; BanFg = '#8FBCBB'
        BanOverBg = '#8FBCBB'; BanOverFg = '#2E3440'
        BanDownBg = '#6B9998'; BanDownFg = '#2E3440'
        LayoutBarBg = '#373E4D'; LayoutBarBorder = '#4C566A'
        OverBg = '#88C0D0'; OverFg = '#2E3440'
        DownBg = '#5E81AC'; DownFg = '#ECEFF4'
        ExitOverBg = '#BF616A'; ExitOverFg = '#ECEFF4'
        ExitDownBg = '#984A52'; ExitDownFg = '#ECEFF4'
    },
    @{
        File = 'Tokyo Night.avroskin'
        SkinName = 'Tokyo Night'
        SkinVersion = '1.0'
        IconSet = 'modern'
        DesignerComment = 'Electric midnight-blue Tokyo Night toolbar with glowing neon-bar mode indicators, vibrant blue controls, violet Avro mark, and neon-core dividers.'
        Base = '#1A1B26'; OuterBorder = '#2F354D'; TopHighlight = '#232637'; TopGlow = '#3D59A1'; TopBottomShadow = ''
        Divider = '#2D324A'; DividerStyle = 'neon'; DividerAccent = '#7AA2F7'
        PillRadius = 4.5; PillBottomShadow = ''
        Fg = '#7AA2F7'; AvroFg = '#BB9AF7'; ExitFg = '#F7768E'
        EngNormalBg = '#24283B'; EngBorder = '#3B4261'; EngHighlight = '#2F354F'
        ModeAccent = 'neonbar'; EngAccentHex = '#7AA2F7'; BanAccentHex = '#7DCFFF'
        BanNormalBg = '#1B2E3E'; BanBorder = '#2F526E'; BanHighlight = '#243F54'; BanFg = '#7DCFFF'
        BanOverBg = '#7DCFFF'; BanOverFg = '#1A1B26'
        BanDownBg = '#559CC4'; BanDownFg = '#1A1B26'
        LayoutBarBg = '#222638'; LayoutBarBorder = '#3B4261'
        OverBg = '#7AA2F7'; OverFg = '#1A1B26'
        DownBg = '#5474C4'; DownFg = '#FFFFFF'
        ExitOverBg = '#F7768E'; ExitOverFg = '#1A1B26'
        ExitDownBg = '#C7566B'; ExitDownFg = '#FFFFFF'
    },
    @{
        File = 'Matcha Cream.avroskin'
        SkinName = 'Matcha Cream'
        SkinVersion = '1.0'
        IconSet = 'modern'
        DesignerComment = 'Botanical oat-paper light toolbar with organic 8px pills, leaf-dot dividers, soft pill-tab indicators, terracotta Avro mark, and deep pine Bangla state.'
        Base = '#F3F5EE'; OuterBorder = '#CFD7C2'; TopHighlight = '#FCFDF9'; TopGlow = '#FFFFFF'; TopBottomShadow = '#E2E8D8'
        Divider = '#BCC7AC'; DividerStyle = 'leaf'; DividerAccent = '#7A9A6D'
        PillRadius = 8.0; PillBottomShadow = '#DAE2CE'
        Fg = '#2F3E2E'; AvroFg = '#C26D4A'; ExitFg = '#C85A53'
        EngNormalBg = '#FAFBF7'; EngBorder = '#D5DEC7'; EngHighlight = '#FFFFFF'
        ModeAccent = 'pilltab'; EngAccentHex = '#7A9A6D'; BanAccentHex = '#2B6E63'
        BanNormalBg = '#E1EFE9'; BanBorder = '#B4D4C6'; BanHighlight = '#F2F9F6'; BanFg = '#2B6E63'
        BanOverBg = '#3B8477'; BanOverFg = '#FAFBF7'
        BanDownBg = '#9EC4B8'; BanDownFg = '#2F3E2E'
        LayoutBarBg = '#EAEFE2'; LayoutBarBorder = '#CFD8C1'
        OverBg = '#5B8C5A'; OverFg = '#FAFBF7'
        DownBg = '#B9CCB0'; DownFg = '#2F3E2E'
        ExitOverBg = '#C85A53'; ExitOverFg = '#FAFBF7'
        ExitDownBg = '#A1433D'; ExitDownFg = '#FAFBF7'
    },
    @{
        File = 'Forest Dusk.avroskin'
        SkinName = 'Forest Dusk'
        SkinVersion = '1.0'
        IconSet = 'modern'
        DesignerComment = 'Deep woodland evening toolbar — rich bark-brown base, moss-green pills, amber Avro ember, dew-leaf dividers, pilltab indicators, and crimson-berry exit cue. A walk through the forest at golden hour.'
        Base = '#1E2318'; OuterBorder = '#324028'; TopHighlight = '#273020'; TopGlow = '#5A7245'; TopBottomShadow = ''
        Divider = '#2F3D22'; DividerStyle = 'leaf'; DividerAccent = '#7AAD5A'
        PillRadius = 7.0; PillBottomShadow = ''
        Fg = '#C9D8AA'; AvroFg = '#E0A852'; ExitFg = '#D47A5A'
        EngNormalBg = '#273020'; EngBorder = '#405530'; EngHighlight = '#324028'
        ModeAccent = 'pilltab'; EngAccentHex = '#7AAD5A'; BanAccentHex = '#5ABBA0'
        BanNormalBg = '#1C2E2A'; BanBorder = '#2F5048'; BanHighlight = '#274540'; BanFg = '#5ABBA0'
        BanOverBg = '#3D8C72'; BanOverFg = '#1E2318'
        BanDownBg = '#2D6655'; BanDownFg = '#C9D8AA'
        LayoutBarBg = '#253021'; LayoutBarBorder = '#3D5230'
        OverBg = '#5F8C3A'; OverFg = '#1E2318'
        DownBg = '#3D5F27'; DownFg = '#C9D8AA'
        ExitOverBg = '#C0523A'; ExitOverFg = '#F5EDD8'
        ExitDownBg = '#8C3A26'; ExitDownFg = '#F5EDD8'
    }
)

foreach ($t in $themes) {
    $outPath = Join-Path $Workspace $t.File
    $doc = [xml]$tplDoc.OuterXml
    $m = @{}
    foreach ($n in $doc.Skin.ChildNodes) { $m[$n.Name] = $n }

    $m['SkinName'].InnerXml    = "<![CDATA[$($t.SkinName)]]>"
    $m['SkinVersion'].InnerXml = "<![CDATA[$($t.SkinVersion)]]>"
    $m['DesignerName'].InnerXml = '<![CDATA[Shahriyar Shehab]]>'
    $m['DesignerComment'].InnerXml = "<![CDATA[$($t.DesignerComment)]]>"

    $m['AvroIconAdded'].InnerText       = '1'
    $m['KeyboardModeAdded'].InnerText   = '1'
    $m['KeyboardLayoutAdded'].InnerText = '1'
    $m['LayoutViewerAdded'].InnerText   = '0'
    $m['AvroMouseAdded'].InnerText      = '0'
    $m['ToolsAdded'].InnerText          = '1'
    $m['WebAdded'].InnerText            = '0'
    $m['HelpAdded'].InnerText           = '0'
    $m['ExitAdded'].InnerText           = '1'

    $top = Build-TopBar 230 36 $t.Base $t.OuterBorder $t.TopHighlight $t.Divider $t.DividerStyle $t.TopGlow $t.TopBottomShadow $t.DividerAccent
    $m['TopBarMain'].InnerText   = Convert-BmpTo32BppBase64 $top
    $m['TopBarWidth'].InnerText  = '230'
    $m['TopBarHeight'].InnerText = '36'
    $top.Dispose()

    # Button positions: 230x36 layout, 28px-tall pills across all 5 controls
    $positions = @(
        @{ Name = 'AvroIcon';       Left = 4;   Top = 4; W = 30; H = 28 },
        @{ Name = 'KeyboardMode';   Left = 44;  Top = 4; W = 66; H = 28 },
        @{ Name = 'KeyboardLayout'; Left = 112; Top = 4; W = 42; H = 28 },
        @{ Name = 'Tools';          Left = 164; Top = 4; W = 30; H = 28 },
        @{ Name = 'Exit';           Left = 196; Top = 4; W = 30; H = 28 }
    )
    foreach ($pos in $positions) {
        $p = $pos.Name
        $m["${p}Left"].InnerText   = "$($pos.Left)"
        $m["${p}Top"].InnerText    = "$($pos.Top)"
        $m["${p}Width"].InnerText  = "$($pos.W)"
        $m["${p}Height"].InnerText = "$($pos.H)"
    }

    $r = [double]$t.PillRadius
    $pShadow = $t.PillBottomShadow

    # AvroIcon
    Set-SkinButtonStates $m 'AvroIcon' $iconsDir 'avro-icon' 30 28 $r @(
        @{ State = 'normal'; XmlSuffix = 'Normal'; OuterBg = $t.Base; PillBg = $t.Base;   Border = ''; Highlight = ''; Fg = $t.AvroFg; DrawPill = $false; Fallback = { Render-PillFromMask $avroMask 30 28 $t.Base $t.Base   '' '' $t.AvroFg $false $r } },
        @{ State = 'over';   XmlSuffix = 'Over';   OuterBg = $t.Base; PillBg = $t.OverBg; Border = ''; Highlight = ''; Fg = $t.OverFg; DrawPill = $true;  Fallback = { Render-PillFromMask $avroMask 30 28 $t.Base $t.OverBg '' '' $t.OverFg $true  $r } },
        @{ State = 'down';   XmlSuffix = 'Down';   OuterBg = $t.Base; PillBg = $t.DownBg; Border = ''; Highlight = ''; Fg = $t.DownFg; DrawPill = $true;  Fallback = { Render-PillFromMask $avroMask 30 28 $t.Base $t.DownBg '' '' $t.DownFg $true  $r } }
    )

    # KeyboardMode English / Bangla (66x28)
    Set-SkinButtonStates $m 'KeyboardModeEnglish' $iconsDir 'keyboard-mode\english' 66 28 $r @(
        @{ State = 'normal'; XmlSuffix = 'Normal'; OuterBg = $t.Base; PillBg = $t.EngNormalBg; Border = $t.EngBorder; Highlight = $t.EngHighlight; BottomShadow = $pShadow; AccentMode = $t.ModeAccent; AccentHex = $t.EngAccentHex; Fg = $t.Fg;     DrawPill = $true; Fallback = { Render-ModePill $EngLabel $t.Base $t.EngNormalBg $t.EngBorder $t.EngHighlight $t.Fg     $true $false $r $pShadow $t.ModeAccent $t.EngAccentHex } },
        @{ State = 'over';   XmlSuffix = 'Over';   OuterBg = $t.Base; PillBg = $t.OverBg;      Border = '';           Highlight = '';              Fg = $t.OverFg; DrawPill = $true; Fallback = { Render-ModePill $EngLabel $t.Base $t.OverBg      ''           ''               $t.OverFg $true $false $r } },
        @{ State = 'down';   XmlSuffix = 'Down';   OuterBg = $t.Base; PillBg = $t.DownBg;      Border = '';           Highlight = '';              Fg = $t.DownFg; DrawPill = $true; Fallback = { Render-ModePill $EngLabel $t.Base $t.DownBg      ''           ''               $t.DownFg $true $false $r } }
    )
    $banAccentMode = Get-ThemeVal $t 'BanModeAccent' $t.ModeAccent
    Set-SkinButtonStates $m 'KeyboardModeBangla' $iconsDir 'keyboard-mode\bangla' 66 28 $r @(
        @{ State = 'normal'; XmlSuffix = 'Normal'; OuterBg = $t.Base; PillBg = $t.BanNormalBg; Border = $t.BanBorder; Highlight = $t.BanHighlight; BottomShadow = $pShadow; AccentMode = $banAccentMode; AccentHex = $t.BanAccentHex; Fg = $t.BanFg;     DrawPill = $true; Fallback = { Render-ModePill $BanLabel $t.Base $t.BanNormalBg $t.BanBorder $t.BanHighlight $t.BanFg     $true $false $r $pShadow $banAccentMode $t.BanAccentHex } },
        @{ State = 'over';   XmlSuffix = 'Over';   OuterBg = $t.Base; PillBg = $t.BanOverBg;   Border = '';           Highlight = '';              Fg = $t.BanOverFg; DrawPill = $true; Fallback = { Render-ModePill $BanLabel $t.Base $t.BanOverBg   ''           ''               $t.BanOverFg $true $false $r } },
        @{ State = 'down';   XmlSuffix = 'Down';   OuterBg = $t.Base; PillBg = $t.BanDownBg;   Border = '';           Highlight = '';              Fg = $t.BanDownFg; DrawPill = $true; Fallback = { Render-ModePill $BanLabel $t.Base $t.BanDownBg   ''           ''               $t.BanDownFg $true $false $r } }
    )

    $iconSet = Get-ThemeVal $t 'IconSet' 'classic'
    $skipVecCustom = ($iconSet -eq 'modern')

    # KeyboardLayout selector pill beside KeyboardMode (42x28)
    Set-SkinButtonStates $m 'KeyboardLayout' $iconsDir 'keyboard-layout' 42 28 $r @(
        @{ State = 'normal'; XmlSuffix = 'Normal'; OuterBg = $t.Base; PillBg = $t.LayoutBarBg; Border = $t.LayoutBarBorder; Highlight = $t.EngHighlight; BottomShadow = $pShadow; Fg = $t.Fg;     DrawPill = $true; Fallback = { Render-KeyboardLayoutPill $t.Base $t.LayoutBarBg $t.LayoutBarBorder $t.EngHighlight $t.Fg     $true $false $r $pShadow $iconSet } },
        @{ State = 'over';   XmlSuffix = 'Over';   OuterBg = $t.Base; PillBg = $t.OverBg;      Border = '';                 Highlight = '';              Fg = $t.OverFg; DrawPill = $true; Fallback = { Render-KeyboardLayoutPill $t.Base $t.OverBg      ''                 ''              $t.OverFg $true $false $r '' $iconSet } },
        @{ State = 'down';   XmlSuffix = 'Down';   OuterBg = $t.Base; PillBg = $t.DownBg;      Border = '';                 Highlight = '';              Fg = $t.DownFg; DrawPill = $true; Fallback = { Render-KeyboardLayoutPill $t.Base $t.DownBg      ''                 ''              $t.DownFg $true $false $r '' $iconSet } }
    ) $skipVecCustom

    # Vector controls: Tools
    $vectorControls = @(
        @{ Kind = 'Tools';          Folder = 'tools' }
    )
    foreach ($vc in $vectorControls) {
        $kind = $vc.Kind
        Set-SkinButtonStates $m $kind $iconsDir $vc.Folder 30 28 $r @(
            @{ State = 'normal'; XmlSuffix = 'Normal'; OuterBg = $t.Base; PillBg = $t.Base;   Border = ''; Highlight = ''; Fg = $t.Fg;     DrawPill = $false; Fallback = { Render-VectorPill30x28 $kind $t.Base $t.Base   $t.Fg     $false $false $r $iconSet } },
            @{ State = 'over';   XmlSuffix = 'Over';   OuterBg = $t.Base; PillBg = $t.OverBg; Border = ''; Highlight = ''; Fg = $t.OverFg; DrawPill = $true;  Fallback = { Render-VectorPill30x28 $kind $t.Base $t.OverBg $t.OverFg $true  $false $r $iconSet } },
            @{ State = 'down';   XmlSuffix = 'Down';   OuterBg = $t.Base; PillBg = $t.DownBg; Border = ''; Highlight = ''; Fg = $t.DownFg; DrawPill = $true;  Fallback = { Render-VectorPill30x28 $kind $t.Base $t.DownBg $t.DownFg $true  $false $r $iconSet } }
        ) $skipVecCustom
    }

    # Exit button uses distinct love/crimson hover colors
    Set-SkinButtonStates $m 'Exit' $iconsDir 'exit' 30 28 $r @(
        @{ State = 'normal'; XmlSuffix = 'Normal'; OuterBg = $t.Base; PillBg = $t.Base;       Border = ''; Highlight = ''; Fg = $t.ExitFg;     DrawPill = $false; Fallback = { Render-VectorPill30x28 'Exit' $t.Base $t.Base       $t.ExitFg     $false $false $r $iconSet } },
        @{ State = 'over';   XmlSuffix = 'Over';   OuterBg = $t.Base; PillBg = $t.ExitOverBg; Border = ''; Highlight = ''; Fg = $t.ExitOverFg; DrawPill = $true;  Fallback = { Render-VectorPill30x28 'Exit' $t.Base $t.ExitOverBg $t.ExitOverFg $true  $false $r $iconSet } },
        @{ State = 'down';   XmlSuffix = 'Down';   OuterBg = $t.Base; PillBg = $t.ExitDownBg; Border = ''; Highlight = ''; Fg = $t.ExitDownFg; DrawPill = $true;  Fallback = { Render-VectorPill30x28 'Exit' $t.Base $t.ExitDownBg $t.ExitDownFg $true  $false $r $iconSet } }
    ) $skipVecCustom

    Save-SkinXml $doc $outPath
    Write-Output "Built $($t.File) (v$($t.SkinVersion))"
}

Write-Output "Done. All skins rebuilt at 230x36."
