param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Destination
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
[System.IO.Directory]::CreateDirectory($Destination) | Out-Null
$manifest = [ordered]@{}

function Copy-Image([System.Drawing.Bitmap]$Image, [int]$Width, [int]$Height,
    [System.Drawing.Rectangle]$Crop, $Interpolation) {
    $small = [System.Drawing.Bitmap]::new($Width, $Height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $graphics = [System.Drawing.Graphics]::FromImage($small)
    try {
        $graphics.InterpolationMode = $Interpolation
        $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
        $graphics.DrawImage($Image, [System.Drawing.Rectangle]::new(0, 0, $Width, $Height),
            $Crop, [System.Drawing.GraphicsUnit]::Pixel)
    }
    catch { $small.Dispose(); throw }
    finally { $graphics.Dispose() }
    return $small
}

$nearest = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$filtered = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$bmp = [System.Drawing.Imaging.ImageFormat]::Bmp

function Export-Scene([System.Drawing.Bitmap]$Image, [string]$Name, [int]$Scale) {
    $width = [int][Math]::Ceiling($Image.Width/$Scale)
    $height = [int][Math]::Ceiling($Image.Height/$Scale)
    $box = [System.Drawing.Rectangle]::new(0, 0, $Image.Width, $Image.Height)
    $sampling = if ($Scale -eq 1) { $nearest } else { $filtered }
    $compact = Copy-Image $Image $width $height $box $sampling
    try {
        $bands = @(
            for ($top = 0; $top -lt $height; $top += 16) {
                # Two overlapping source rows keep the joins covered when the viewport scales.
                $rows = [Math]::Min(18, $height-$top)
                $crop = [System.Drawing.Rectangle]::new(0, $top, $width, $rows)
                $file = '{0}_band_{1}.bmp' -f $Name, $top
                $band = Copy-Image $compact $width $rows $crop $nearest
                try { $band.Save((Join-Path $Destination $file), $bmp) }
                finally { $band.Dispose() }
                [ordered]@{ file = $file; top = $top; height = $rows }
            }
        )
        $manifest[$Name] = [ordered]@{ width = $width; height = $height; scale = $Scale; bands = $bands }
    } finally { $compact.Dispose() }
}

foreach ($file in Get-ChildItem -LiteralPath $Source -File -Filter '*.png' | Sort-Object Name) {
    $name = $file.BaseName
    $terrain = $name -match '^(?:[bgjm]|ac|dj|sl|rx)\d+_\d+$'
    $arcadeScene = $name -match '^arcade_(?:ultra_dot|flappy_drone)_(?:hero|top_score)$'
    $reflexEnding = $name -cmatch '^cabinet-(?:last-fuse|standalone)$'
    $fullScreen = $name -match '^(opening_(city|street|pilots|drones)|venue_[a-z0-9_]+|mission_board|faa_(intercept|interview|certificate)|shortcut_(map|backpack|missions)|controls_[a-z0-9_]+|campaign_complete|(pause|slot)_header)$'
    if (-not ($terrain -or $fullScreen -or $arcadeScene -or $reflexEnding) -and ($name -notmatch '^(boot|rooftop_menu|rf_warning|result_(banner|receipt)|menu|faa_room|[iv]_.+)$' -or $name -like '*_sd')) { continue }
    $image = [System.Drawing.Bitmap]::new($file.FullName)
    try {
        if ($arcadeScene -and ($image.Width -ne 220 -or $image.Height -ne 300)) {
            throw "Arcade cabinet artwork '$name.png' must be 220 x 300 pixels."
        }
        if ($reflexEnding -and ($image.Width -ne 480 -or $image.Height -ne 320)) {
            throw "Bad Reflex ending '$name.png' must be 480 x 320 pixels."
        }
        if ($terrain) {
            # World tiles are doubled when drawn.
            $width, $height = [Math]::Ceiling($image.Width/2), [Math]::Ceiling($image.Height/2)
            $format = [System.Drawing.Imaging.ImageFormat]::Png
            $box = [System.Drawing.Rectangle]::new(0, 0, $image.Width, $image.Height)
            $output = Copy-Image $image $width $height $box $nearest
            try { $output.Save((Join-Path $Destination $file.Name), $format) }
            finally { $output.Dispose() }
            $compact = Copy-Image $image ([Math]::Ceiling($image.Width/4)) ([Math]::Ceiling($image.Height/4)) $box $filtered
            try { $compact.Save((Join-Path $Destination ($name + '_sd.png')), $format) }
            finally { $compact.Dispose() }
            continue
        }
        Export-Scene $image $name 1
        if ($fullScreen -or $arcadeScene -or $name.StartsWith('v_') -or $name -in 'boot','rooftop_menu','menu','rf_warning','result_banner','result_receipt') {
            Export-Scene $image ($name + '_sd') 2
        }
    }
    finally { $image.Dispose() }
}

ConvertTo-Json -InputObject $manifest -Depth 5 -Compress
