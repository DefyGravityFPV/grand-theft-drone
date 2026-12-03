using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Text;
using System.IO;
using System.Text;

// Rasterize only the characters and shaped Hindi words used by our translations.
internal static class FontGlyphs
{
    private const int Height = 20;

    private static void Main(string[] args)
    {
        var fonts = new Dictionary<string, Font>();
        var sources = new List<PrivateFontCollection>();
        try
        {
            using (var surface = new Bitmap(480, Height))
            using (var g = Graphics.FromImage(surface))
            using (var format = (StringFormat)StringFormat.GenericTypographic.Clone())
            using (var output = new StreamWriter(args[1], false, new UTF8Encoding(false)))
            {
                g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                format.FormatFlags |= StringFormatFlags.MeasureTrailingSpaces | StringFormatFlags.NoWrap
                    | StringFormatFlags.NoFontFallback;
                foreach (string line in File.ReadLines(args[0], Encoding.UTF8))
                {
                    int split = line.IndexOf('\t');
                    string file = line.Substring(0, split);
                    string token = line.Substring(split + 1);
                    Font font;
                    if (!fonts.TryGetValue(file, out font))
                    {
                        if (Path.GetFileName(file) != file || (Path.GetExtension(file) != ".ttf" && Path.GetExtension(file) != ".otf"))
                            throw new InvalidDataException("Expected a filename from tools/radio-fonts.tsv: " + file);
                        var source = new PrivateFontCollection();
                        sources.Add(source);
                        source.AddFontFile(Path.Combine(args[2], file));
                        font = new Font(source.Families[0], 15, FontStyle.Regular, GraphicsUnit.Pixel);
                        fonts.Add(file, font);
                    }
                    int width = Math.Max(1, (int)Math.Ceiling(g.MeasureString(token, font, 480, format).Width));
                    if (width > 255) throw new InvalidDataException("Font token exceeds 255 pixels: " + token);
                    g.Clear(Color.Black);
                    g.DrawString(token, font, Brushes.White, 0, 0, format);
                    int stride = (width + 7) / 8;
                    byte[] packed = new byte[1 + stride * Height];
                    packed[0] = (byte)width;
                    for (int y = 0; y < Height; y++)
                        for (int x = 0; x < width; x++)
                            if (surface.GetPixel(x, y).R >= 84) packed[1 + y * stride + x / 8] |= (byte)(128 >> (x % 8));
                    output.WriteLine(token + "\t" + Convert.ToBase64String(packed));
                }
            }
        }
        finally
        {
            foreach (Font font in fonts.Values) font.Dispose();
            foreach (PrivateFontCollection source in sources) source.Dispose();
        }
    }
}
