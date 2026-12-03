param([Parameter(Mandatory)][string]$StagedAssets)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

foreach ($file in Get-ChildItem -LiteralPath $StagedAssets -File -Filter '*.png') {
    if ($file.BaseName -cmatch '^i_[A-Za-z0-9_]+$') { $width, $height = 156, 162 }
    elseif ($file.BaseName -cmatch '^p_[A-Za-z0-9_]+0$') { $width, $height = 64, 66 }
    else { continue }

    $source = [Drawing.Bitmap]::new($file.FullName)
    $portrait = $null
    try {
        if ($source.Width -eq $width -and $source.Height -eq $height) { continue }

        # Preserve the illustration's aspect ratio while filling the in-game frame.
        $scale = [Math]::Min($source.Width / $width, $source.Height / $height)
        $cropWidth = $width * $scale
        $cropHeight = $height * $scale
        $crop = [Drawing.RectangleF]::new(($source.Width - $cropWidth) / 2,
            ($source.Height - $cropHeight) / 2, $cropWidth, $cropHeight)
        $bounds = [Drawing.RectangleF]::new(0, 0, $width, $height)
        $portrait = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [Drawing.Graphics]::FromImage($portrait)
        try {
            $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Half
            $graphics.DrawImage($source, $bounds, $crop, [Drawing.GraphicsUnit]::Pixel)
        } finally { $graphics.Dispose() }
        $source.Dispose()
        $source = $null
        $portrait.Save($file.FullName, [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        if ($source) { $source.Dispose() }
        if ($portrait) { $portrait.Dispose() }
    }
}
