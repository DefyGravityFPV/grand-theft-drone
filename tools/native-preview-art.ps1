param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Destination
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;

public sealed class NativePreviewArt
{
    private struct Rgb
    {
        public readonly double R, G, B;

        public Rgb(double r, double g, double b) { R = r; G = g; B = b; }
        public static Rgb operator +(Rgb a, Rgb b) { return new Rgb(a.R+b.R, a.G+b.G, a.B+b.B); }
        public static Rgb operator -(Rgb a, Rgb b) { return new Rgb(a.R-b.R, a.G-b.G, a.B-b.B); }
        public static Rgb operator /(Rgb a, double value) { return new Rgb(a.R/value, a.G/value, a.B/value); }
        public static Rgb operator *(Rgb a, double value) { return new Rgb(a.R*value, a.G*value, a.B*value); }
        public double Component(int axis) { return axis == 0 ? R : axis == 1 ? G : B; }
        public double Difference(Rgb other)
        {
            Rgb delta = this-other;
            return delta.R*delta.R+1.12*delta.G*delta.G+0.82*delta.B*delta.B;
        }
    }

    private sealed class Block
    {
        public Rectangle Bounds;
        public Rgb Color;
        public double Gain;
        public int Position;
        public bool SplitX;
        public double Weight { get { return Math.Sqrt(Bounds.Width*Bounds.Height); } }
    }

    private readonly Rgb[,] sum;

    private NativePreviewArt(Bitmap image)
    {
        sum = new Rgb[image.Width+1, image.Height+1];
        for (int y = 0; y < image.Height; y++) {
            Rgb row = new Rgb();
            for (int x = 0; x < image.Width; x++) {
                Color color = image.GetPixel(x, y);
                row += new Rgb(color.R, color.G, color.B);
                sum[x+1,y+1] = sum[x+1,y]+row;
            }
        }
    }

    private Rgb Sum(Rectangle area)
    {
        return sum[area.Right,area.Bottom]-sum[area.Left,area.Bottom]
            -sum[area.Right,area.Top]+sum[area.Left,area.Top];
    }

    private static Rectangle Leading(Rectangle box, bool splitX, int position)
    {
        return new Rectangle(box.X, box.Y, splitX ? position : box.Width, splitX ? box.Height : position);
    }

    private Block Describe(Rectangle area)
    {
        int pixels = area.Width*area.Height;
        Rgb total = Sum(area);
        var block = new Block { Bounds = area, Color = total/pixels };
        for (int axis = 0; axis < 2; axis++) {
            bool splitX = axis == 0;
            int extent = splitX ? area.Width : area.Height;
            for (int position = 1; position < extent; position++) {
                Rectangle first = Leading(area, splitX, position);
                double a = first.Width*first.Height, b = pixels-a;
                Rgb left = Sum(first);
                double gain = (left/a).Difference((total-left)/b)*a*b/pixels;
                if (gain > block.Gain) {
                    block.Gain = gain;
                    block.SplitX = splitX;
                    block.Position = position;
                }
            }
        }
        return block;
    }

    private List<Block> Partition(Rectangle area, Rectangle focus, int capacity)
    {
        var blocks = new List<Block>(capacity) { Describe(area) };
        while (blocks.Count < capacity) {
            int next = -1;
            double gain = 0.1;
            for (int i = 0; i < blocks.Count; i++) {
                Block candidate = blocks[i];
                double priority = candidate.Gain;
                if (!focus.IsEmpty) {
                    Rectangle overlap = Rectangle.Intersect(candidate.Bounds, focus);
                    priority *= 1+4.0*overlap.Width*overlap.Height/(candidate.Bounds.Width*candidate.Bounds.Height);
                }
                if (priority <= gain) continue;
                next = i;
                gain = priority;
            }
            if (next < 0) break;
            Block block = blocks[next];
            Rectangle first = Leading(block.Bounds, block.SplitX, block.Position);
            Rectangle last = block.SplitX
                ? Rectangle.FromLTRB(first.Right, first.Top, block.Bounds.Right, first.Bottom)
                : Rectangle.FromLTRB(first.Left, first.Bottom, first.Right, block.Bounds.Bottom);
            blocks[next] = Describe(first);
            blocks.Add(Describe(last));
        }
        return blocks;
    }

    private static void Quantize(List<Block> group, List<Rgb> palette, int divisions)
    {
        if (divisions == 0 || group.Count < 2) {
            Rgb color = new Rgb();
            double total = 0;
            foreach (Block block in group) {
                color += block.Color*block.Weight;
                total += block.Weight;
            }
            palette.Add(color/total);
            return;
        }
        int widest = 0;
        double largest = 0;
        for (int axis = 0; axis < 3; axis++) {
            double min = 255, max = 0;
            foreach (Block block in group) {
                double value = block.Color.Component(axis);
                min = Math.Min(min, value);
                max = Math.Max(max, value);
            }
            if (max-min > largest) { widest = axis; largest = max-min; }
        }
        group.Sort((a, b) => a.Color.Component(widest).CompareTo(b.Color.Component(widest)));
        int middle = group.Count/2;
        Quantize(group.GetRange(0, middle), palette, divisions-1);
        Quantize(group.GetRange(middle, group.Count-middle), palette, divisions-1);
    }

    private static byte Octet(double value) { return (byte)Math.Round(value); }

    public static void ExportPortraitPixels(string source, string target, int width, int height)
    {
        using (var original = new Bitmap(source)) {
            if (original.Width != width || original.Height != height)
                throw new InvalidDataException(String.Format("Expected a staged {0} by {1} portrait: {2}", width, height, source));
            using (var opaque = new Bitmap(original.Width, original.Height, PixelFormat.Format24bppRgb)) {
                using (var graphics = Graphics.FromImage(opaque)) {
                    graphics.Clear(Color.FromArgb(19, 27, 42));
                    graphics.DrawImageUnscaled(original, 0, 0);
                }
                using (var output = new BinaryWriter(File.Create(target))) {
                    output.Write(new byte[] { 71, 84, 80, 49 }); // GTP1
                    output.Write((byte)opaque.Width);
                    output.Write((byte)opaque.Height);
                    for (int y = 0; y < opaque.Height; y++) for (int x = 0; x < opaque.Width; x++) {
                        Color pixel = opaque.GetPixel(x, y);
                        output.Write((ushort)(((pixel.R >> 3) << 11) | ((pixel.G >> 2) << 5) | (pixel.B >> 3)));
                    }
                }
            }
        }
    }

    public static void Export(string source, string target, bool dialogue)
    {
        using (var original = new Bitmap(source)) {
            string name = Path.GetFileNameWithoutExtension(source);
            // The room and general UI backdrop are painted with other content every frame.
            int capacity = dialogue ? 140 : name == "result_banner" || name.EndsWith("_header") ? 350 : name == "result_receipt" || name == "campaign_complete" ? 500 : name == "faa_room" ? 380 : name == "menu" ? 480 : 1000;
            double factor = Math.Min(1, Math.Min(240.0/original.Width, 160.0/original.Height));
            int width = Math.Max(1, (int)Math.Round(original.Width*factor));
            int height = Math.Max(1, (int)Math.Round(original.Height*factor));
            var bounds = new Rectangle(0, 0, width, height);
            using (var sampled = new Bitmap(width, height, PixelFormat.Format24bppRgb)) {
                using (var graphics = Graphics.FromImage(sampled)) {
                    graphics.Clear(Color.FromArgb(19, 27, 42));
                    graphics.InterpolationMode = InterpolationMode.HighQualityBilinear;
                    graphics.PixelOffsetMode = PixelOffsetMode.Half;
                    graphics.DrawImage(original, bounds, 0, 0, original.Width, original.Height, GraphicsUnit.Pixel);
                }
                // Give the logotypes priority in the radio's rectangle budget.
                var focus = name == "boot"
                    ? Rectangle.FromLTRB(width*28/100, height*79/100, width*75/100, height*98/100)
                    : name == "opening_drones"
                    ? Rectangle.FromLTRB(width*4/100, height*54/100, width*95/100, height*95/100)
                    : name == "faa_intercept"
                    ? Rectangle.FromLTRB(width*66/100, height*2/100, width*99/100, height*30/100)
                    : Rectangle.Empty;
                var blocks = new NativePreviewArt(sampled).Partition(bounds, focus, capacity);
                var palette = new List<Rgb>();
                Quantize(new List<Block>(blocks), palette, dialogue ? 4 : 5);
                using (var output = new BinaryWriter(File.Create(target))) {
                    output.Write(new byte[] { 71, 84, 82, 49 }); // GTR1
                    output.Write((byte)width);
                    output.Write((byte)height);
                    output.Write((byte)palette.Count);
                    output.Write((ushort)blocks.Count);
                    foreach (Rgb color in palette) {
                        output.Write(Octet(color.R));
                        output.Write(Octet(color.G));
                        output.Write(Octet(color.B));
                    }
                    foreach (Block block in blocks) {
                        int index = 0;
                        double best = double.PositiveInfinity;
                        for (int i = 0; i < palette.Count; i++) {
                            double difference = block.Color.Difference(palette[i]);
                            if (difference < best) { index = i; best = difference; }
                        }
                        output.Write((byte)block.Bounds.X);
                        output.Write((byte)block.Bounds.Y);
                        output.Write((byte)block.Bounds.Width);
                        output.Write((byte)block.Bounds.Height);
                        output.Write((byte)(index+1));
                    }
                }
            }
        }
    }
}
'@

foreach ($file in Get-ChildItem -LiteralPath $Source -File -Filter '*.png' | Sort-Object Name) {
    $name = $file.BaseName
    $dialogue = $name -match '^p_.+0$'
    $intro = $name -match '^i_.+$' -and $name -notlike '*_sd'
    $arcadeScene = $name -match '^arcade_(?:ultra_dot|flappy_drone)_(?:hero|top_score)$'
    $scene = $name -match '^(boot|rooftop_menu|rf_warning|result_(banner|receipt)|menu|faa_room|opening_(city|street|pilots|drones)|venue_[a-z0-9_]+|mission_board|faa_(intercept|interview|certificate)|shortcut_(map|backpack|missions)|controls_[a-z0-9_]+|campaign_complete|(pause|slot)_header|[iv]_.+)$' -and $name -notlike '*_sd'
    if ($scene -or $arcadeScene -or $dialogue) {
        [NativePreviewArt]::Export($file.FullName, (Join-Path $Destination "preview_$name.gtr"), $dialogue)
    }
    if ($dialogue -or $intro) {
        $width, $height = if ($dialogue) { 64, 66 } else { 156, 162 }
        [NativePreviewArt]::ExportPortraitPixels($file.FullName, (Join-Path $Destination "preview_${name}_pixels.gtr"), $width, $height)
    }
}
