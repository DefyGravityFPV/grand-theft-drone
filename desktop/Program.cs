using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows.Forms;

internal static class Program
{
    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    private static string Option(string[] args, string key)
    {
        int i = Array.IndexOf(args, key);
        return i >= 0 && i+1 < args.Length ? args[i+1] : null;
    }

    public static string DefaultSaveDirectory()
    {
        return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "Variable Gravity", "Grand Theft Drone");
    }

    private static Icon LoadApplicationIcon()
    {
        using (var source = typeof(Program).Assembly.GetManifestResourceStream("GrandTheftDrone.ico"))
            return source == null ? null : new Icon(source);
    }

    [STAThread]
    private static int Main(string[] args)
    {
        string script = Option(args, "--script");
        var stage = SupportReport.Stage.Arguments;
        SupportReport support = null;
        try
        {
            string saves = Path.GetFullPath(Option(args, "--saves") ?? DefaultSaveDirectory());
            if (script == null)
            {
                support = new SupportReport(saves, Assembly.GetExecutingAssembly().GetName().Version);
                support.Start(stage);
            }
            string root = Path.GetFullPath(Option(args, "--root") ?? AppDomain.CurrentDomain.BaseDirectory);
            stage = SupportReport.Stage.Lua_Init;
            if (support != null) support.Start(stage);
            using (var surface = new Surface(Path.Combine(root, "assets"), saves, script != null))
            using (var lua = new Lua())
            {
                surface.Expose(lua);
                lua.Push(Path.Combine(root, "game.lua").Replace('\\', '/'));
                lua.SetGlobal("gtd_bundle");
                if (script != null)
                {
                    lua.Run(Path.GetFullPath(script));
                    return 0;
                }
                stage = SupportReport.Stage.Input_Setup;
                support.Start(stage);
                string radio = Option(args, "--radio");
                bool tx15 = string.Equals(radio, "tx15", StringComparison.OrdinalIgnoreCase);
                if (radio != null && !tx15) throw new ArgumentException("Supported USB radio preset: --radio tx15.");
                int joystick;
                if (!int.TryParse(Option(args, "--joystick"), out joystick)) joystick = tx15 ? 0 : -1;
                var axes = Controls.ParseAxes(Option(args, "--axes") ?? (tx15 ? "X,-Y,Z,V" : null));
                var buttons = Controls.ParseButtons(Option(args, "--buttons"));
                var controls = new Controls(joystick, axes, buttons, tx15);
                support.ConfigureInput(controls);
                SetProcessDPIAware();
                Application.SetUnhandledExceptionMode(UnhandledExceptionMode.ThrowException);
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                stage = SupportReport.Stage.Game_Load;
                support.Start(stage);
                lua.Run(Path.Combine(root, "game.lua"));
                stage = SupportReport.Stage.Window_Init;
                support.Start(stage);
                using (var appIcon = LoadApplicationIcon())
                using (var game = new GameWindow(lua, surface, controls, support))
                {
                    if (appIcon != null) game.Icon = appIcon;
                    stage = SupportReport.Stage.Frame;
                    Application.Run(game);
                    if (game.Failure != null)
                    {
                        stage = game.FailureStage;
                        throw game.Failure;
                    }
                }
                stage = SupportReport.Stage.Shutdown;
            }
            if (support != null) support.Close();
            return 0;
        }
        catch (Exception error)
        {
            if (script != null) Console.Error.WriteLine(error);
            else
            {
                if (support == null)
                    support = new SupportReport(DefaultSaveDirectory(), Assembly.GetExecutingAssembly().GetName().Version);
                string message = support.Fail(stage, error)
                    ? "The game stopped. Share GTD-support.txt from the game data folder for help."
                    : "The game stopped and could not write a support report.";
                MessageBox.Show(message, "Grand Theft Drone", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
            return 1;
        }
    }
}

internal sealed class GameWindow : Form
{
    private readonly Lua lua;
    private readonly Surface surface;
    private readonly Controls controls;
    private readonly System.Windows.Forms.Timer timer;
    private readonly SupportReport support;
    public Exception Failure;
    public SupportReport.Stage FailureStage;

    public GameWindow(Lua lua, Surface surface, Controls controls, SupportReport support)
    {
        this.lua = lua;
        this.surface = surface;
        this.controls = controls;
        this.support = support;
        Text = "Grand Theft Drone";
        ClientSize = new Size(Surface.Width*2, Surface.Height*2);
        MinimumSize = new Size(Surface.Width, Surface.Height);
        StartPosition = FormStartPosition.CenterScreen;
        DoubleBuffered = true;
        KeyPreview = true;
        BackColor = Color.FromArgb(10, 15, 22);
        timer = new System.Windows.Forms.Timer { Interval = 32 };
        timer.Tick += (_, __) => Frame();
        Shown += (_, __) => { Frame(); timer.Start(); };
        Deactivate += (_, __) => controls.Clear();
        FormClosing += (_, closing) =>
        {
            timer.Stop();
            global::Controls.StopRumble();
            if (Failure != null) return;
            try
            {
                if (lua.Call("gtd_close", null, 0, true) == 0 && closing.CloseReason == CloseReason.UserClosing)
                {
                    closing.Cancel = true;
                    timer.Start();
                }
            }
            catch (Exception error) { Failure = error; FailureStage = SupportReport.Stage.Shutdown; }
        };
        MouseDown += (_, e) =>
        {
            var area = Area();
            if (e.Button == MouseButtons.Left && area.Contains(e.Location))
            {
                controls.TapX = (e.X-area.X)*Surface.Width/area.Width;
                controls.TapY = (e.Y-area.Y)*Surface.Height/area.Height;
            }
        };
    }

    protected override bool ProcessCmdKey(ref Message message, Keys key)
    {
        Keys input = key & Keys.KeyCode;
        if (input == Keys.Up || input == Keys.Down || input == Keys.Left || input == Keys.Right
            || input == Keys.Escape || input == Keys.Enter)
        {
            controls.Press(input);
            return true;
        }
        return base.ProcessCmdKey(ref message, key);
    }

    protected override void OnKeyDown(KeyEventArgs e) { controls.Press(e.KeyCode); base.OnKeyDown(e); }
    protected override void OnKeyUp(KeyEventArgs e) { controls.Release(e.KeyCode); base.OnKeyUp(e); }

    private Rectangle Area()
    {
        double scale = Math.Min(ClientSize.Width/(double)Surface.Width, ClientSize.Height/(double)Surface.Height);
        int width = (int)(Surface.Width*scale), height = (int)(Surface.Height*scale);
        return new Rectangle((ClientSize.Width-width)/2, (ClientSize.Height-height)/2, width, height);
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        e.Graphics.InterpolationMode = InterpolationMode.NearestNeighbor;
        e.Graphics.PixelOffsetMode = PixelOffsetMode.Half;
        e.Graphics.DrawImage(surface.Image, Area(), 0, 0, Surface.Width, Surface.Height, GraphicsUnit.Pixel);
    }

    private void Frame()
    {
        try
        {
            bool snapshot = controls.SnapshotRequested;
            int quit = controls.Tick(lua);
            support.Frame(controls.Device);
            if (quit != 0) { Close(); return; }
            if (snapshot)
            {
                string file = surface.Snapshot(DateTime.Now.ToString("yyyyMMdd-HHmmss-fff") + ".png");
                Text = "Grand Theft Drone - screenshot saved " + Path.GetFileName(file);
            }
            Invalidate();
        }
        catch (Exception error)
        {
            Failure = error;
            FailureStage = SupportReport.Stage.Frame;
            Close();
        }
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing) timer.Dispose();
        base.Dispose(disposing);
    }
}
