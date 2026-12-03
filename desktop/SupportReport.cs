using System;
using System.IO;

internal sealed class SupportReport
{
    public const string Name = "GTD-support.txt";
    private const string Header = "GTD SUPPORT 1";

    internal enum Stage { None, Arguments, Lua_Init, Input_Setup, Game_Load, Window_Init, Frame, Shutdown }
    private enum Status { Starting, Running, Closed, Failed }
    private enum Reason { None, Input_Mapping, Access_Denied, Missing_File, Missing_Folder, Storage_IO,
        Missing_Runtime, Wrong_Runtime, Out_Of_Memory, Game_Error, Host_Error }

    private readonly string folder;
    private readonly Version version;
    private Controls controls;
    private WindowsInputDevice device;
    private Stage lastCrashStage;
    private Reason lastCrashReason;
    private bool running;

    public SupportReport(string folder, Version version)
    {
        this.folder = folder;
        this.version = version;
        ReadPreviousCrash();
    }

    public void Start(Stage stage)
    {
        Write(Status.Starting, stage, Reason.None);
    }

    public void ConfigureInput(Controls mapping)
    {
        controls = mapping;
    }

    public void Frame(WindowsInputDevice input)
    {
        if (running && device == input) return;
        running = true;
        device = input;
        Write(Status.Running, Stage.Frame, Reason.None);
    }

    public void Close()
    {
        Write(Status.Closed, Stage.Shutdown, Reason.None);
    }

    public bool Fail(Stage stage, Exception error)
    {
        // Input may have been polled before the first game frame threw.
        if (controls != null && controls.Device != WindowsInputDevice.Unknown) device = controls.Device;
        lastCrashStage = stage;
        lastCrashReason = Classify(stage, error);
        return Write(Status.Failed, stage, lastCrashReason);
    }

    private static Reason Classify(Stage stage, Exception error)
    {
        if (stage == Stage.Input_Setup && error is ArgumentException) return Reason.Input_Mapping;
        if (error is UnauthorizedAccessException) return Reason.Access_Denied;
        if (error is FileNotFoundException) return Reason.Missing_File;
        if (error is DirectoryNotFoundException) return Reason.Missing_Folder;
        if (error is IOException) return Reason.Storage_IO;
        if (error is DllNotFoundException || error is EntryPointNotFoundException) return Reason.Missing_Runtime;
        if (error is BadImageFormatException) return Reason.Wrong_Runtime;
        if (error is OutOfMemoryException) return Reason.Out_Of_Memory;
        if (error is InvalidOperationException &&
            (stage == Stage.Game_Load || stage == Stage.Frame || stage == Stage.Shutdown)) return Reason.Game_Error;
        return Reason.Host_Error;
    }

    private static string Token(Enum value)
    {
        return value.ToString().ToLowerInvariant().Replace('_', '-');
    }

    private static T PreviousCode<T>(string line, string key) where T : struct
    {
        if (!line.StartsWith(key, StringComparison.Ordinal)) return default(T);
        string value = line.Substring(key.Length);
        foreach (T code in Enum.GetValues(typeof(T)))
            if (value == Token((Enum)(object)code)) return code;
        return default(T);
    }

    private void ReadPreviousCrash()
    {
        try
        {
            string path = Path.Combine(folder, Name);
            var info = new FileInfo(path);
            if (!info.Exists || info.Length > 1024) return;
            string[] lines = File.ReadAllLines(path);
            if (lines.Length < 10 || lines[0] != Header) return;
            lastCrashStage = PreviousCode<Stage>(lines[8], "last_crash_stage=");
            lastCrashReason = PreviousCode<Reason>(lines[9], "last_crash_reason=");
            if (lastCrashStage == Stage.None || lastCrashReason == Reason.None)
            {
                lastCrashStage = Stage.None;
                lastCrashReason = Reason.None;
            }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private string UsbState()
    {
        if (controls == null) return "unknown";
        if (!controls.UsbRequested) return "not-requested";
        if (device == WindowsInputDevice.Usb_Joystick) return "active";
        return device == WindowsInputDevice.Unknown ? "pending" : "requested-unavailable";
    }

    private bool Write(Status status, Stage stage, Reason reason)
    {
        // Write only compile-time strings, bounded scalar values, and allowlisted state.
        try
        {
            Directory.CreateDirectory(folder);
            File.WriteAllLines(Path.Combine(folder, Name), new[]
            {
                Header,
                "platform=windows",
                "build=" + (version.Build >= 0 ? version.ToString(3) : "unknown"),
                "device=" + Token(device),
                "display=480x320",
                "status=" + Token(status),
                "stage=" + Token(stage),
                "reason=" + Token(reason),
                "last_crash_stage=" + Token(lastCrashStage),
                "last_crash_reason=" + Token(lastCrashReason),
                "usb_hid=" + UsbState(),
                "usb_axes_ail_ele_thr_rud=" + (controls != null && controls.UsbRequested ? controls.UsbAxisLabels : "none"),
                "usb_buttons_action_flight_map_back=" + (controls != null && controls.UsbRequested ? controls.UsbButtonLabels : "none"),
            });
            return true;
        }
        catch (IOException) { return false; }
        catch (UnauthorizedAccessException) { return false; }
    }
}
