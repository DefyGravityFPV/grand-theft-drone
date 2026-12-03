[CmdletBinding()]
param([string]$Assets, [string]$Output)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$repo = Split-Path -Parent $PSScriptRoot

function Read-Map([string]$Name) {
    Get-Content -LiteralPath (Join-Path $repo "maps/$Name.json") -Raw | ConvertFrom-Json
}

function Find-TerrainAssets {
    # A portable playtest can supply its own desktop assets with -Assets.
    $candidates = @((Join-Path $repo 'dist/Windows/assets'), (Join-Path $repo '.build/assets'))
    $candidates += @(Get-ChildItem -LiteralPath (Join-Path $repo '.build') -Directory -Filter 'playtest-v*' -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName '.build/edgetx-verified') -PathType Leaf } |
        ForEach-Object { Join-Path $_.FullName 'dist/Windows/assets' })
    $tiles = $candidates | ForEach-Object {
        Get-Item -LiteralPath (Join-Path $_ 'g0_0.png') -ErrorAction SilentlyContinue
    }
    $latest = $tiles | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if (-not $latest) {
        throw 'Build the game with tools/build.ps1 or pass -Assets pointing to a staged Windows assets folder.'
    }
    $latest.DirectoryName
}

function Read-Terrain($Map, [string]$Folder) {
    $width, $height, $size = $Map.width, $Map.height, $Map.tile
    if ($width % $size -or $height % $size) {
        throw 'The map dimensions must align with the terrain tile size.'
    }
    $terrain = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $stitch = [Drawing.Graphics]::FromImage($terrain)
    $stitch.CompositingMode = [Drawing.Drawing2D.CompositingMode]::SourceCopy
    try {
        for ($row = 0; $row -lt $height / $size; $row++) {
            for ($column = 0; $column -lt $width / $size; $column++) {
                $file = Join-Path $Folder ('g{0}_{1}.png' -f $column, $row)
                if (-not [IO.File]::Exists($file)) { throw "Missing terrain tile $file. Use the full-size build assets." }
                $tile = [Drawing.Bitmap]::new($file)
                try {
                    if ($tile.Width -lt $size -or $tile.Height -lt $size) {
                        throw "Terrain tile $file is too small. Use the full-size build assets."
                    }
                    # Drop the two-pixel tile apron before assembling at world scale.
                    $target = [Drawing.Rectangle]::new($column * $size, $row * $size, $size, $size)
                    $stitch.DrawImage($tile, $target, 0, 0, $size, $size, [Drawing.GraphicsUnit]::Pixel)
                } finally { $tile.Dispose() }
            }
        }
    } catch {
        $terrain.Dispose()
        throw
    } finally { $stitch.Dispose() }
    $terrain
}

function Color([string]$Hex) { [Drawing.ColorTranslator]::FromHtml($Hex) }

function Brush([string]$Hex) {
    $brush = [Drawing.SolidBrush]::new((Color $Hex))
    $resources.Add($brush)
    $brush
}

function Pen([Drawing.Color]$Color, [single]$Width) {
    $pen = [Drawing.Pen]::new($Color, $Width)
    $pen.LineJoin = [Drawing.Drawing2D.LineJoin]::Round
    $resources.Add($pen)
    $pen
}

function Font([string]$Family, [single]$Size, [Drawing.FontStyle]$Style) {
    $font = [Drawing.Font]::new($Family, $Size, $Style, [Drawing.GraphicsUnit]::Pixel)
    $resources.Add($font)
    $font
}

function Map-Point([double]$X, [double]$Y) {
    [Drawing.PointF]::new([single]($mapRect.X+$X*$scale), [single]($mapRect.Y+$Y*$scale))
}

function Draw-Terrain($Map, [string]$Folder) {
    $terrain = Read-Terrain $Map $Folder
    $tint = [Drawing.Imaging.ImageAttributes]::new()
    try {
        # Preserve the warm track surfaces and give roads and water cooler separation.
        $matrix = [Drawing.Imaging.ColorMatrix]::new()
        $matrix.Matrix00 = 0.91
        $matrix.Matrix02 = 0.05
        $matrix.Matrix11 = 0.88
        $matrix.Matrix12 = 0.02
        $matrix.Matrix20 = 0.04
        $matrix.Matrix21 = 0.015
        $matrix.Matrix22 = 1.02
        $matrix.Matrix40 = 0.012
        $matrix.Matrix41 = 0.005
        $matrix.Matrix42 = 0.025
        $tint.SetColorMatrix($matrix)
        $tint.SetWrapMode([Drawing.Drawing2D.WrapMode]::TileFlipXY)
        $draw.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
        $draw.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Half
        $draw.DrawImage($terrain, $mapRect, 0, 0, $Map.width, $Map.height, [Drawing.GraphicsUnit]::Pixel, $tint)
        $draw.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Default
    } finally {
        $tint.Dispose()
        $terrain.Dispose()
    }
}

function Draw-MapLabel([string]$Text, [single]$CenterX, [single]$Top, $Style, $Marker) {
    $path = [Drawing.Drawing2D.GraphicsPath]::new()
    $placement = [Drawing.Drawing2D.Matrix]::new()
    try {
        $font = $Style.Font
        $path.AddString($Text, $font.FontFamily, [int]$font.Style, $font.Size,
            [Drawing.PointF]::Empty, [Drawing.StringFormat]::GenericTypographic)
        $ink = $path.GetBounds()
        $placement.Translate($CenterX-$ink.X-$ink.Width/2, $Top-$ink.Y)
        $path.Transform($placement)
        $ink = $path.GetBounds()
        $bounds = [Drawing.RectangleF]::Inflate($ink, 9, 8)
        $pinBounds = if ($null -ne $Marker) {
            [Drawing.RectangleF]::new($Marker.X-9, $Marker.Y-9, 18, 18)
        }
        if (-not $mapRect.Contains([Drawing.Rectangle]::Ceiling($bounds))) {
            throw "The '$Text' label extends outside the map."
        }
        foreach ($entry in $labels) {
            if ($entry.Bounds.IntersectsWith($bounds)) {
                throw "The '$Text' and '$($entry.Text)' labels overlap."
            }
            if (($entry.PinBounds -and $entry.PinBounds.IntersectsWith($bounds)) -or
                ($pinBounds -and $entry.Bounds.IntersectsWith($pinBounds))) {
                throw "The '$Text' and '$($entry.Text)' labels cover a place marker."
            }
        }
        $labels.Add([pscustomobject]@{ Text = $Text; Bounds = $bounds; PinBounds = $pinBounds })
        if ($null -ne $Marker) {
            $leaderX = [single][math]::Max($bounds.Left, [math]::Min($bounds.Right, $Marker.X))
            $leaderY = [single][math]::Max($bounds.Top, [math]::Min($bounds.Bottom, $Marker.Y))
            $draw.DrawLine($lineShadow, $Marker.X, $Marker.Y, $leaderX, $leaderY)
            $draw.DrawLine($Style.Line, $Marker.X, $Marker.Y, $leaderX, $leaderY)
            $draw.FillEllipse($dark, $Marker.X-9, $Marker.Y-9, 18, 18)
            $draw.FillEllipse($Style.Dot, $Marker.X-5, $Marker.Y-5, 10, 10)
        }
        $draw.DrawPath($halo, $path)
        $draw.FillPath($Style.Ink, $path)
    } finally {
        $placement.Dispose()
        $path.Dispose()
    }
}

function District([string]$Name, [double]$X, [double]$Y) {
    $anchor = Map-Point $X $Y
    Draw-MapLabel $Name $anchor.X $anchor.Y $district $null
}

function Stop([string]$Name, $Point, [single]$OffsetX, [single]$OffsetY, $Style = $destination) {
    if ($Point.Count -ne 2) { throw "Missing map point for $Name." }
    $marker = Map-Point $Point[0] $Point[1]
    Draw-MapLabel $Name ($marker.X+$OffsetX) ($marker.Y+$OffsetY) $Style $marker
}

function Legend([single]$X, [string]$Text, $Style) {
    $draw.FillEllipse($Style.Dot, $X, $footerY+12, 12, 12)
    $draw.DrawString($Text, $legendFont, $muted, $X+23, $footerY)
}

if (-not $Assets) { $Assets = Find-TerrainAssets }
$Assets = (Resolve-Path -LiteralPath $Assets).ProviderPath
if (-not $Output) { $Output = Join-Path $repo 'dist/LiPo-City-Map.png' }
$Output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
$city = Read-Map 'downtown'
$circuits = Read-Map 'circuits'
$campaign = Read-Map 'campaign'
$scale = 2688 / $city.width
$mapRect = [Drawing.Rectangle]::new(36, 136, 2688, [int][math]::Round($city.height*$scale))
$footerY = $mapRect.Bottom+21
$bitmap = [Drawing.Bitmap]::new($mapRect.Right+36, $footerY+66, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
$draw = [Drawing.Graphics]::FromImage($bitmap)
$resources = [Collections.Generic.List[IDisposable]]::new()
$labels = [Collections.Generic.List[object]]::new()

try {
    $draw.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $draw.TextRenderingHint = [Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $dark = Brush '#141928'
    $paper = Brush '#F8F3EE'
    $muted = Brush '#B9CDD5'
    $coral = Brush '#F99B87'
    $frame = Pen (Color '#576679') 2
    $halo = Pen ([Drawing.Color]::FromArgb(244, $dark.Color)) 8
    $lineShadow = Pen ([Drawing.Color]::FromArgb(200, $dark.Color)) 6
    $title = Font 'Segoe UI' 88 Bold
    $metaFont = Font 'Segoe UI' 31 Bold
    $labelFont = Font 'Segoe UI' 39 Bold
    $legendFont = Font 'Segoe UI' 30 Regular
    $district = @{ Font = (Font 'Segoe UI' 34 Bold); Ink = $muted }
    $destination = @{ Font = $labelFont; Ink = $paper; Dot = (Brush '#81E6DB'); Line = (Pen (Color '#81E6DB') 3) }
    $activity = @{ Font = $labelFont; Ink = $paper; Dot = (Brush '#FFD1A9'); Line = (Pen (Color '#FFD1A9') 3) }
    $bridge = @{ Font = $labelFont; Ink = $paper; Dot = $coral; Line = (Pen $coral.Color 3) }
    $track = @{ Font = $labelFont; Ink = (Brush '#BDDFFF'); Dot = $activity.Dot; Line = $activity.Line }

    $draw.Clear($dark.Color)
    $draw.FillRectangle($coral, 36, 28, 9, 80)
    $draw.DrawString('LiPo City', $title, $paper, 57, 11)
    $right = [Drawing.StringFormat]::new()
    try {
        $right.Alignment = [Drawing.StringAlignment]::Far
        $draw.DrawString('GRAND THEFT DRONE', $metaFont, $paper,
            [Drawing.PointF]::new($mapRect.Right, 28), $right)
        $draw.DrawString('Visitor map', $legendFont, $muted,
            [Drawing.PointF]::new($mapRect.Right, 70), $right)
    } finally { $right.Dispose() }

    Draw-Terrain $city $Assets

    District 'DOWNTOWN' 555 115
    District 'EAST RIDGE' 3050 105
    District 'CEDAR HEIGHTS' 5840 105
    District 'SASQUATCH MARSH' 1200 2320

    Stop "JB's FPV Shop" $city.shop -19 58
    Stop '/r/fpv Park' $city.redditPark 0 -83
    Stop 'Red Tag Superstore' $city.megaMall 30 -81
    Stop 'Beer Goggles' $city.beerGoggles -30 61
    Stop 'DJX Headquarters' $city.djxHq 8 70
    Stop 'Floodway Harbor' $city.floodwayHarbor -39 83
    Stop 'Ridgeway Bridge' $city.outer.crossing -55 49 $bridge
    Stop 'South Creek Bridge' $city.southBridge -40 -62 $bridge

    Stop 'Crosswind Field' $city.rcPlane 85 -94 $activity
    Stop 'Meadow Park' $city.meadowArena 68 27 $activity
    Stop 'Bash & Break' $city.rcCar 183 -47 $activity
    Stop 'Skynet Arena' $city.outerArena 135 -61
    Stop 'The Blue Beast Track' $circuits.voltBison 0 72 $track
    Stop 'Thunderdome' $campaign.domeHeat 119 -91 $activity
    Stop 'Windbreak Orchard' $campaign.orchardPad 116 -90 $activity
    Stop 'Slatewash' $city.freestyleTrail 106 99 $activity
    Stop 'Switchyard' $city.rcSprint 84 78 $activity
    Stop 'Propstock Grounds' $campaign.alderQualifier 40 -60 $activity
    Stop 'LiPo Whoop Jam' $campaign.whoopJam 34 79 $activity
    Stop 'Breakwater Flats' $city.rcBreakwater -30 97 $activity
    Stop 'Copper Canyon' $city.rcCrawler 15 89 $activity
    Stop 'Fox Run Golf Course' $campaign.foxRun 162 -79 $activity
    Stop 'Suncrest Field' $city.rcRidgePlane 152 -75 $activity

    $northX = [single]($mapRect.Right-66)
    $northY = [single]($mapRect.Top+64)
    $draw.DrawString('N', $metaFont, $paper, $northX-12, $northY-40)
    $draw.FillPolygon($paper, [Drawing.PointF[]]@(
        [Drawing.PointF]::new($northX, $northY), [Drawing.PointF]::new($northX-13, $northY+37),
        [Drawing.PointF]::new($northX, $northY+27), [Drawing.PointF]::new($northX+13, $northY+37)
    ))
    $draw.DrawRectangle($frame, $mapRect)

    Legend 38 'Public stop' $destination
    Legend 229 'Flying and driving' $activity
    Legend 532 'Bridge' $bridge
    $bar = [single](1000*$scale)
    $scaleX = [single]($mapRect.Right-$bar-224)
    $draw.FillRectangle($muted, $scaleX, $footerY+19, $bar, [single]2)
    $draw.FillRectangle($muted, $scaleX, $footerY+12, [single]2, [single]16)
    $draw.FillRectangle($muted, $scaleX+$bar-2, $footerY+12, [single]2, [single]16)
    $draw.DrawString('1,000 ft / 305 m', $legendFont, $muted, $scaleX+$bar+14, $footerY)

    [IO.Directory]::CreateDirectory((Split-Path -Parent $Output)) | Out-Null
    $bitmap.Save($Output, [Drawing.Imaging.ImageFormat]::Png)
    Write-Output $Output
} finally {
    foreach ($resource in $resources) { $resource.Dispose() }
    $draw.Dispose()
    $bitmap.Dispose()
}
