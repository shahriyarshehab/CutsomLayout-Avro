<#
.SYNOPSIS
    Updates composite <Preview> BMPs inside .avroskin files, normalizes active
    bitmaps to 32bpp BMP, and exports 2-state (ENG + BAN) PNG previews to previews/.
#>

param(
    [string]$Workspace = (Split-Path -Parent $PSScriptRoot),
    [int]$PngScale = 2
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

function Convert-Base64ToBitmap {
    param([string]$Base64)
    $bytes = [Convert]::FromBase64String($Base64.Trim())
    $ms = New-Object System.IO.MemoryStream(, $bytes)
    try {
        $img = New-Object System.Drawing.Bitmap($ms)
        return New-Object System.Drawing.Bitmap($img)
    }
    finally {
        if ($img) { $img.Dispose() }
        $ms.Dispose()
    }
}

function Convert-BitmapTo32bppBase64 {
    param([System.Drawing.Bitmap]$Source)
    $bmp32 = New-Object System.Drawing.Bitmap($Source.Width, $Source.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppRgb)
    $ms = New-Object System.IO.MemoryStream
    try {
        $g = [System.Drawing.Graphics]::FromImage($bmp32)
        try {
            $g.DrawImageUnscaled($Source, 0, 0)
        }
        finally {
            $g.Dispose()
        }
        $bmp32.Save($ms, [System.Drawing.Imaging.ImageFormat]::Bmp)
        return [Convert]::ToBase64String($ms.ToArray())
    }
    finally {
        $bmp32.Dispose()
        $ms.Dispose()
    }
}

function Build-CompositeBar {
    param($NodeMap, [string]$ModeTag)
    $topBmp = Convert-Base64ToBitmap $NodeMap['TopBarMain'].InnerText
    $composite = New-Object System.Drawing.Bitmap($topBmp.Width, $topBmp.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppRgb)
    try {
        $g = [System.Drawing.Graphics]::FromImage($composite)
        try {
            $g.DrawImageUnscaled($topBmp, 0, 0)

            $controls = @(
                @{ Flag = 'AvroIconAdded'; Image = 'AvroIconNormal'; Left = 'AvroIconLeft'; Top = 'AvroIconTop' },
                @{ Flag = 'KeyboardModeAdded'; Image = $ModeTag; Left = 'KeyboardModeLeft'; Top = 'KeyboardModeTop' },
                @{ Flag = 'KeyboardLayoutAdded'; Image = 'KeyboardLayoutNormal'; Left = 'KeyboardLayoutLeft'; Top = 'KeyboardLayoutTop' },
                @{ Flag = 'LayoutViewerAdded'; Image = 'LayoutViewerNormal'; Left = 'LayoutViewerLeft'; Top = 'LayoutViewerTop' },
                @{ Flag = 'AvroMouseAdded'; Image = 'AvroMouseNormal'; Left = 'AvroMouseLeft'; Top = 'AvroMouseTop' },
                @{ Flag = 'ToolsAdded'; Image = 'ToolsNormal'; Left = 'ToolsLeft'; Top = 'ToolsTop' },
                @{ Flag = 'WebAdded'; Image = 'WebNormal'; Left = 'WebLeft'; Top = 'WebTop' },
                @{ Flag = 'HelpAdded'; Image = 'HelpNormal'; Left = 'HelpLeft'; Top = 'HelpTop' },
                @{ Flag = 'ExitAdded'; Image = 'ExitNormal'; Left = 'ExitLeft'; Top = 'ExitTop' }
            )

            foreach ($ctrl in $controls) {
                if ($NodeMap[$ctrl.Flag].InnerText.Trim() -eq '1') {
                    $imgText = $NodeMap[$ctrl.Image].InnerText.Trim()
                    if (-not [string]::IsNullOrWhiteSpace($imgText)) {
                        $btnBmp = Convert-Base64ToBitmap $imgText
                        try {
                            $x = [int]$NodeMap[$ctrl.Left].InnerText.Trim()
                            $y = [int]$NodeMap[$ctrl.Top].InnerText.Trim()
                            $g.DrawImageUnscaled($btnBmp, $x, $y)
                        }
                        finally {
                            $btnBmp.Dispose()
                        }
                    }
                }
            }
        }
        finally {
            $g.Dispose()
        }
        return $composite
    }
    finally {
        $topBmp.Dispose()
    }
}

function Get-Slug {
    param([string]$FileBaseName)
    return ($FileBaseName.ToLowerInvariant() -replace '[^a-z0-9]+', '-').Trim('-')
}

$previewsDir = Join-Path $Workspace 'previews'
if (-not (Test-Path -LiteralPath $previewsDir)) {
    New-Item -ItemType Directory -Path $previewsDir | Out-Null
}

$skinFiles = Get-ChildItem -LiteralPath $Workspace -Filter '*.avroskin' | Sort-Object Name

foreach ($file in $skinFiles) {
    [xml]$doc = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
    $skin = $doc.Skin

    $nodeMap = @{}
    foreach ($child in $skin.ChildNodes) {
        $nodeMap[$child.Name] = $child
    }

    $compEng = Build-CompositeBar $nodeMap 'KeyboardModeEnglishNormal'
    $compBan = Build-CompositeBar $nodeMap 'KeyboardModeBanglaNormal'

    try {
        # Update embedded <Preview> with the ENG composite 32bpp BMP
        $nodeMap['Preview'].InnerText = Convert-BitmapTo32bppBase64 $compEng

        # Normalize enabled control states to 32bpp BMP for format consistency
        $activeGroups = @(
            @{ Flag = 'AvroIconAdded'; Tags = @('AvroIconNormal', 'AvroIconOver', 'AvroIconDown') },
            @{ Flag = 'KeyboardModeAdded'; Tags = @('KeyboardModeEnglishNormal', 'KeyboardModeEnglishOver', 'KeyboardModeEnglishDown', 'KeyboardModeBanglaNormal', 'KeyboardModeBanglaOver', 'KeyboardModeBanglaDown') },
            @{ Flag = 'KeyboardLayoutAdded'; Tags = @('KeyboardLayoutNormal', 'KeyboardLayoutOver', 'KeyboardLayoutDown') },
            @{ Flag = 'LayoutViewerAdded'; Tags = @('LayoutViewerNormal', 'LayoutViewerOver', 'LayoutViewerDown') },
            @{ Flag = 'AvroMouseAdded'; Tags = @('AvroMouseNormal', 'AvroMouseOver', 'AvroMouseDown') },
            @{ Flag = 'ToolsAdded'; Tags = @('ToolsNormal', 'ToolsOver', 'ToolsDown') },
            @{ Flag = 'WebAdded'; Tags = @('WebNormal', 'WebOver', 'WebDown') },
            @{ Flag = 'HelpAdded'; Tags = @('HelpNormal', 'HelpOver', 'HelpDown') },
            @{ Flag = 'ExitAdded'; Tags = @('ExitNormal', 'ExitOver', 'ExitDown') }
        )
        foreach ($grp in $activeGroups) {
            if ($nodeMap[$grp.Flag].InnerText.Trim() -eq '1') {
                foreach ($tag in $grp.Tags) {
                    $txt = $nodeMap[$tag].InnerText.Trim()
                    if (-not [string]::IsNullOrWhiteSpace($txt)) {
                        $srcBmp = Convert-Base64ToBitmap $txt
                        try {
                            if ($srcBmp.PixelFormat -ne [System.Drawing.Imaging.PixelFormat]::Format32bppRgb) {
                                $nodeMap[$tag].InnerText = Convert-BitmapTo32bppBase64 $srcBmp
                            }
                        }
                        finally {
                            $srcBmp.Dispose()
                        }
                    }
                }
            }
        }

        # Export 2-row (ENG + BAN) scaled crisp PNG preview for README
        $slug = Get-Slug $file.BaseName
        $pngPath = Join-Path $previewsDir "$slug.png"
        $rowW = $compEng.Width * $PngScale
        $rowH = $compEng.Height * $PngScale
        $gap = 8
        $scaled = New-Object System.Drawing.Bitmap($rowW, ($rowH * 2 + $gap), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        try {
            $sg = [System.Drawing.Graphics]::FromImage($scaled)
            try {
                $sg.Clear([System.Drawing.Color]::Transparent)
                $sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
                $sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
                $sg.DrawImage($compEng, 0, 0, $rowW, $rowH)
                $sg.DrawImage($compBan, 0, ($rowH + $gap), $rowW, $rowH)
            }
            finally {
                $sg.Dispose()
            }
            $scaled.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)
        }
        finally {
            $scaled.Dispose()
        }

        $settings = New-Object System.Xml.XmlWriterSettings
        $settings.Encoding = New-Object System.Text.UTF8Encoding($false)
        $settings.Indent = $true
        $settings.IndentChars = '  '
        $writer = [System.Xml.XmlWriter]::Create($file.FullName, $settings)
        try {
            $doc.Save($writer)
        }
        finally {
            $writer.Dispose()
        }

        Write-Output "Updated $($file.Name) and exported previews/$slug.png ($($rowW)x$($rowH * 2 + $gap))"
    }
    finally {
        $compEng.Dispose()
        $compBan.Dispose()
    }
}
