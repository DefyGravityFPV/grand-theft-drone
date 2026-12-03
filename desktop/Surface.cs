using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Media;
using System.Text;

internal sealed class Surface : IDisposable
{
    public const int Width = 480, Height = 320;
    public readonly Bitmap Image = new Bitmap(Width, Height, PixelFormat.Format32bppPArgb);
    public readonly string SaveDirectory;
    private readonly string assetDirectory;
    private readonly Stopwatch time = Stopwatch.StartNew();
    private readonly Graphics g;
    private readonly Dictionary<string, Image> bitmaps = new Dictionary<string, Image>();
    private readonly Dictionary<string, SoundPlayer> sounds = new Dictionary<string, SoundPlayer>();
    private readonly Dictionary<int, SolidBrush> brushes = new Dictionary<int, SolidBrush>();
    private readonly Dictionary<int, Pen> pens = new Dictionary<int, Pen>();
    private readonly Dictionary<string, Font> fonts = new Dictionary<string, Font>();
    private readonly StringFormat textFormat = (StringFormat)StringFormat.GenericTypographic.Clone();
    private readonly Point[] triangle = new Point[3];
    private int draws;
    private bool quiet;

    public Surface(string assetDirectory, string saveDirectory, bool quiet)
    {
        this.assetDirectory = assetDirectory;
        this.SaveDirectory = saveDirectory;
        this.quiet = quiet;
        g = Graphics.FromImage(Image);
        g.InterpolationMode = InterpolationMode.NearestNeighbor;
        g.PixelOffsetMode = PixelOffsetMode.Half;
        g.SmoothingMode = SmoothingMode.None;
        g.TextRenderingHint = TextRenderingHint.SingleBitPerPixelGridFit;
        textFormat.FormatFlags |= StringFormatFlags.NoClip | StringFormatFlags.MeasureTrailingSpaces;
        fonts["tiny"] = new Font("Consolas", 11, FontStyle.Regular, GraphicsUnit.Pixel);
        fonts["adTiny"] = new Font("Consolas", 8, FontStyle.Regular, GraphicsUnit.Pixel);
        fonts["small"] = new Font("Consolas", 12, FontStyle.Regular, GraphicsUnit.Pixel);
        fonts["normal"] = new Font("Consolas", 15, FontStyle.Regular, GraphicsUnit.Pixel);
        fonts["adBold"] = new Font("Arial", 16, FontStyle.Bold, GraphicsUnit.Pixel);
        fonts["heading"] = new Font("Consolas", 25, FontStyle.Bold, GraphicsUnit.Pixel);
        fonts["adDisplay"] = new Font("Arial Black", 34, FontStyle.Regular, GraphicsUnit.Pixel);
        fonts["adTall"] = new Font("Impact", 42, FontStyle.Regular, GraphicsUnit.Pixel);
    }

    private SolidBrush Brush(int rgb, int alpha)
    {
        int key = (alpha << 24) | rgb;
        SolidBrush brush;
        if (!brushes.TryGetValue(key, out brush)) brushes[key] = brush = new SolidBrush(Color.FromArgb(key));
        return brush;
    }

    private Pen PenAt(int rgb)
    {
        Pen pen;
        if (!pens.TryGetValue(rgb, out pen)) pens[rgb] = pen = new Pen(Color.FromArgb(rgb | unchecked((int)0xff000000)));
        return pen;
    }

    private static int Round(double value) { return (int)Math.Floor(value+0.5); }
    private static bool LocalName(string name)
    {
        return name != null && name.Length > 0 && Path.GetFileName(name) == name &&
            name.IndexOfAny(Path.GetInvalidFileNameChars()) < 0 && name != ".." && name != ".";
    }

    private Image BitmapFor(string key)
    {
        Image image;
        if (!LocalName(key)) return null;
        if (!bitmaps.TryGetValue(key, out image))
        {
            string path = Path.Combine(assetDirectory, key + ".png");
            if (key.StartsWith("arcade_", StringComparison.Ordinal) && !File.Exists(path))
                path = Path.Combine(assetDirectory, key + ".bmp");
            image = File.Exists(path) ? new Bitmap(path) : null;
            bitmaps[key] = image;
        }
        return image;
    }

    private int Fill(Lua lua, int opacity)
    {
        int x = lua.Int(1), y = lua.Int(2);
        int w = Round(lua.Number(1)+lua.Number(3)) - x;
        int h = Round(lua.Number(2)+lua.Number(4)) - y;
        if (w > 0 && h > 0 && x < Width && y < Height && x+w > 0 && y+h > 0)
        {
            g.FillRectangle(Brush(lua.Int(5), opacity), x, y, w, h);
            draws++;
        }
        return 0;
    }

    public void Expose(Lua lua)
    {
        lua.NewTable();
        lua.Bind("saveEntropy", _ => { lua.Push(SaveCrypto.Entropy()); return 1; });
        lua.Bind("saveDeviceBinding", _ => { lua.Push(SaveCrypto.Binding()); return 1; });
        if (!quiet && string.Equals(SaveDirectory, Program.DefaultSaveDirectory(), StringComparison.OrdinalIgnoreCase))
        {
            lua.Bind("openSupportFolder", _ =>
            {
                bool opened = false;
                try
                {
                    if (Directory.Exists(SaveDirectory))
                    {
                        Process.Start(new ProcessStartInfo(SaveDirectory) { UseShellExecute = true, Verb = "open" });
                        opened = true;
                    }
                }
                catch (System.ComponentModel.Win32Exception) { }
                lua.Push(opened);
                return 1;
            });
        }
        lua.Bind("fill", _ => Fill(lua, 255));
        lua.Bind("shade", _ => Fill(lua, Math.Min(255, Math.Max(0, Round(lua.Number(6)*2.55)))));
        lua.Bind("line", _ =>
        {
            int x = lua.Int(1), y = lua.Int(2), a = lua.Int(3), b = lua.Int(4);
            if (Math.Max(x, a) < 0 || Math.Max(y, b) < 0 ||
                Math.Min(x, a) >= Width || Math.Min(y, b) >= Height) return 0;
            g.DrawLine(PenAt(lua.Int(5)), x, y, a, b);
            draws++;
            return 0;
        });
        lua.Bind("tri", _ =>
        {
            for (int i = 0; i < 3; i++) triangle[i] = new Point(lua.Int(1+2*i), lua.Int(2+2*i));
            int x = Math.Min(triangle[0].X, Math.Min(triangle[1].X, triangle[2].X));
            int y = Math.Min(triangle[0].Y, Math.Min(triangle[1].Y, triangle[2].Y));
            int a = Math.Max(triangle[0].X, Math.Max(triangle[1].X, triangle[2].X));
            int b = Math.Max(triangle[0].Y, Math.Max(triangle[1].Y, triangle[2].Y));
            if (a < 0 || b < 0 || x >= Width || y >= Height) return 0;
            g.FillPolygon(Brush(lua.Int(7), 255), triangle);
            draws++;
            return 0;
        });
        lua.Bind("text", _ =>
        {
            g.DrawString(lua.String(3), fonts[lua.String(5)], Brush(lua.Int(4), 255),
                lua.Int(1), lua.Int(2), textFormat);
            draws++;
            return 0;
        });
        lua.Bind("measure", _ =>
        {
            lua.Push(g.MeasureString(lua.String(1), fonts[lua.String(2)], Width*2, textFormat).Width);
            return 1;
        });
        lua.Bind("fontHeight", _ =>
        {
            lua.Push((double)fonts[lua.String(1)].GetHeight(g));
            return 1;
        });
        lua.Bind("bitmap", _ =>
        {
            var image = BitmapFor(lua.String(1));
            if (image != null)
            {
                int x = lua.Int(2), y = lua.Int(3), scale = lua.Int(4);
                var bounds = new Rectangle(x, y, Math.Max(1, Round(image.Width*scale/100.0)),
                    Math.Max(1, Round(image.Height*scale/100.0)));
                if (bounds.IntersectsWith(new Rectangle(0, 0, Width, Height)))
                {
                    if (scale == 100) g.DrawImageUnscaled(image, x, y);
                    else g.DrawImage(image, bounds, 0, 0, image.Width, image.Height, GraphicsUnit.Pixel);
                    draws++;
                }
            }
            lua.Push(image != null);
            return 1;
        });
        lua.Bind("beginFrame", _ => { draws = 0; return 0; });
        lua.Bind("drawCount", _ => { lua.Push(draws); return 1; });
        lua.Bind("now", _ => { lua.Push(time.Elapsed.TotalSeconds); return 1; });
        lua.Bind("read", _ =>
        {
            string name = lua.String(1);
            string value = null;
            if (LocalName(name))
            {
                string path = Path.Combine(SaveDirectory, name);
                try
                {
                    if (File.Exists(path) && new FileInfo(path).Length <= 4096)
                        value = File.ReadAllText(path, Encoding.UTF8);
                }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            lua.Push(value);
            return 1;
        });
        lua.Bind("write", _ =>
        {
            string name = lua.String(1);
            bool success = false;
            if (LocalName(name))
            {
                try
                {
                    Directory.CreateDirectory(SaveDirectory);
                    string path = Path.Combine(SaveDirectory, name);
                    using (var file = new FileStream(path, FileMode.Create, FileAccess.Write, FileShare.None))
                    {
                        byte[] payload = Encoding.UTF8.GetBytes(lua.String(2));
                        file.Write(payload, 0, payload.Length);
                        file.Flush(true);
                    }
                    success = true;
                }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
            lua.Push(success);
            return 1;
        });
        lua.Bind("audioAvailable", _ =>
        {
            string name = lua.String(1);
            lua.Push(LocalName(name) && File.Exists(Path.Combine(assetDirectory, name + ".wav")));
            return 1;
        });
        lua.Bind("play", _ =>
        {
            string name = lua.String(1);
            if (!quiet && LocalName(name))
            {
                SoundPlayer player;
                if (!sounds.TryGetValue(name, out player))
                {
                    string path = Path.Combine(assetDirectory, name + ".wav");
                    if (!File.Exists(path)) return 0;
                    sounds[name] = player = new SoundPlayer(path);
                }
                player.Play();
            }
            return 0;
        });
        lua.Bind("stopAudio", _ =>
        {
            foreach (SoundPlayer player in sounds.Values) player.Stop();
            return 0;
        });
        lua.Bind("haptic", _ =>
        {
            string cue = lua.String(1);
            if (!quiet) Controls.Rumble(cue == "impact" || cue == "shopBump" || cue == "benchFault");
            return 0;
        });
        lua.Bind("snapshot", _ =>
        {
            string name = lua.String(1);
            if (!LocalName(name)) throw new ArgumentException("A local screenshot filename is required.");
            Snapshot(name);
            return 0;
        });
        lua.SetGlobal("host");
    }

    public string Snapshot(string name)
    {
        string folder = Path.Combine(SaveDirectory, "Screenshots");
        Directory.CreateDirectory(folder);
        string path = Path.Combine(folder, name);
        g.Flush();
        Image.Save(path, ImageFormat.Png);
        return path;
    }

    public void Dispose()
    {
        foreach (var image in bitmaps.Values) if (image != null) image.Dispose();
        foreach (var value in sounds.Values) value.Dispose();
        foreach (var value in brushes.Values) value.Dispose();
        foreach (var value in pens.Values) value.Dispose();
        foreach (var value in fonts.Values) value.Dispose();
        textFormat.Dispose();
        g.Dispose();
        Image.Dispose();
    }
}
