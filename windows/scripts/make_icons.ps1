# Makes the Windows icons from the Mac app's icon (Icon/icon_1024.png), so both apps look the same.
# macOS rounds the corners of the square artwork itself; Windows doesn't, so they are rounded here.
# Run from anywhere:  powershell -ExecutionPolicy Bypass -File windows\scripts\make_icons.ps1
Add-Type -AssemblyName System.Drawing

$root = Split-Path (Split-Path $PSScriptRoot)
$source = [System.Drawing.Image]::FromFile((Join-Path $root 'Icon\icon_1024.png'))
$assets = Join-Path $root 'windows\assets'

function Save-Icon([string]$name, [int]$size) {
    $bitmap = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = 'AntiAlias'
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
    $g.Clear([System.Drawing.Color]::Transparent)

    # Rounded square, the same corner proportion macOS gives app icons.
    $d = [single]($size * 0.45)
    $edge = [single]($size - $d)
    $shape = New-Object System.Drawing.Drawing2D.GraphicsPath
    $shape.AddArc(0, 0, $d, $d, 180, 90)
    $shape.AddArc($edge, 0, $d, $d, 270, 90)
    $shape.AddArc($edge, $edge, $d, $d, 0, 90)
    $shape.AddArc(0, $edge, $d, $d, 90, 90)
    $shape.CloseFigure()

    # Painting with a texture brush (not clipping) keeps the rounded edge smooth.
    $scaled = New-Object System.Drawing.Bitmap $size, $size
    $sg = [System.Drawing.Graphics]::FromImage($scaled)
    $sg.InterpolationMode = 'HighQualityBicubic'
    $sg.PixelOffsetMode = 'HighQuality'
    $attributes = New-Object System.Drawing.Imaging.ImageAttributes
    $attributes.SetWrapMode('TileFlipXY')
    $sg.DrawImage($source, (New-Object System.Drawing.Rectangle 0, 0, $size, $size), 0, 0, $source.Width, $source.Height, 'Pixel', $attributes)
    $brush = New-Object System.Drawing.TextureBrush $scaled
    $g.FillPath($brush, $shape)

    $bitmap.Save((Join-Path $assets $name), [System.Drawing.Imaging.ImageFormat]::Png)
    foreach ($item in $brush, $sg, $scaled, $shape, $g, $bitmap) { $item.Dispose() }
    "$name  ${size}px"
}

Save-Icon 'icon.png' 512        # windows, taskbar, installer
Save-Icon 'tray.png' 16         # system tray at 100% display scaling
Save-Icon 'tray@1.25x.png' 20
Save-Icon 'tray@1.5x.png' 24
Save-Icon 'tray@2x.png' 32
Save-Icon 'tray@3x.png' 48
$source.Dispose()
