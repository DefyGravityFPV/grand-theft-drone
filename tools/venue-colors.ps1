param([Parameter(Mandatory)][string]$StagedAssets)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing.dll -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class VenueCardColors
{
    public static void Apply(Bitmap image)
    {
        var bounds = new Rectangle(0, 0, image.Width, image.Height);
        var pixels = image.LockBits(bounds, ImageLockMode.ReadWrite, PixelFormat.Format24bppRgb);
        try
        {
            var row = new byte[image.Width * 3];
            for (int y = 0; y < image.Height; y++)
            {
                var address = IntPtr.Add(pixels.Scan0, y * pixels.Stride);
                Marshal.Copy(address, row, 0, row.Length);
                for (int x = 0; x < row.Length; x += 3)
                {
                    int blue = row[x], green = row[x + 1], red = row[x + 2];
                    float light = (54 * red + 183 * green + 19 * blue) / (256f * 255f);
                    float cool = Math.Max(0f, Math.Min(1f, (0.35f * green + 0.65f * blue - red) / 50f));
                    float warm = 1f - cool;

                    // Neutral shadows lean violet, highlights lean pink, and blue light leans cyan.
                    row[x + 2] = Channel(red + warm * (19f + 33f * light) - cool * (8f + 8f * light));
                    row[x + 1] = Channel(green - warm * (8f + 43f * light) + cool * (8f + 23f * light));
                    row[x] = Channel(blue + warm * (31f - 48f * light) + cool * (24f - 5f * light));
                }
                Marshal.Copy(row, 0, address, row.Length);
            }
        }
        finally { image.UnlockBits(pixels); }
    }

    private static byte Channel(float value)
    {
        return (byte)Math.Max(0f, Math.Min(255f, value + 0.5f));
    }
}
'@

# The sponsor palettes and the hand-graded Skynet Arena have their own color direction.
$dedicatedPalettes = 'venue_red_tag', 'venue_red_tag_service', 'venue_food_court',
    'venue_faa', 'venue_faa_plaza', 'venue_blue_beast', 'venue_djx', 'venue_arena'
foreach ($file in Get-ChildItem -LiteralPath $StagedAssets -File -Filter 'venue_*.png') {
    if ($file.BaseName -in $dedicatedPalettes) { continue }
    $source = [Drawing.Bitmap]::new($file.FullName)
    $graded = $null
    try {
        $graded = [Drawing.Bitmap]::new($source.Width, $source.Height, [Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $graphics = [Drawing.Graphics]::FromImage($graded)
        try { $graphics.DrawImageUnscaled($source, 0, 0) }
        finally { $graphics.Dispose() }
        $source.Dispose()
        $source = $null
        [VenueCardColors]::Apply($graded)
        $graded.Save($file.FullName, [Drawing.Imaging.ImageFormat]::Png)
    } finally {
        if ($source) { $source.Dispose() }
        if ($graded) { $graded.Dispose() }
    }
}
