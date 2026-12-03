using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows.Forms;

internal enum WindowsInputDevice { Unknown, Keyboard, XInput, Usb_Joystick }

internal sealed class Controls
{
    private readonly HashSet<Keys> down = new HashSet<Keys>();
    private readonly HashSet<Keys> pressed = new HashSet<Keys>();
    private readonly int joystick;
    private readonly Axis[] axes;
    private readonly uint[] usbButtons;
    private readonly bool tx15;
    public bool UsbRequested { get { return joystick >= 0; } }
    public string UsbAxisLabels { get; private set; }
    public string UsbButtonLabels { get; private set; }
    private static int padIndex = -1;
    private static long rumbleUntil;
    private static bool xinput = true;
    private int previousPadSlot = -1;
    private Pad previousPad;
    private bool leftTriggerHeld, rightTriggerHeld;
    private uint previousUsbButtons;
    private double usbX, usbY, usbZ, usbYaw;
    public int TapX = -1, TapY = -1;

    [StructLayout(LayoutKind.Sequential)]
    internal struct Pad
    {
        public uint Packet;
        public ushort Buttons;
        public byte LeftTrigger, RightTrigger;
        public short LX, LY, RX, RY;
    }

    internal struct InputFrame
    {
        public double X, Y, Z, Yaw;
        public double? MenuX, MenuY;
        public uint? RadioButtons;
        public bool Digital, Springless, Action, Launch, Map, Back, Diagnostics, Missions, Backpack;
        public int Nav, DpadX, DpadY, ArcadeLane;
    }

    private const int PadUp = 0x0001, PadDown = 0x0002, PadLeft = 0x0004, PadRight = 0x0008;
    private const int PadDirections = PadUp | PadDown | PadLeft | PadRight;
    private const int PadMenu = 0x0010, PadView = 0x0020, PadA = 0x1000, PadB = 0x2000, PadY = 0x8000;
    private const int PadLeftBumper = 0x0100, PadRightBumper = 0x0200;
    private const int LeftActivityDeadZone = 7849, RightActivityDeadZone = 8689;
    private const int TriggerPress = 128, TriggerRelease = 80;

    [StructLayout(LayoutKind.Sequential)]
    internal struct Joy
    {
        public uint Size, Flags, X, Y, Z, R, U, V, Buttons, ButtonNumber, Pov, Reserved1, Reserved2;
    }

    [DllImport("xinput1_4.dll")] private static extern int XInputGetState(int index, out Pad state);
    [DllImport("xinput1_4.dll")] private static extern int XInputSetState(int index, ref uint vibration);
    [DllImport("winmm.dll")] private static extern uint joyGetPosEx(uint index, ref Joy data);

    internal struct Axis
    {
        public int Index;
        public bool Invert;
    }

    public Controls(int joystick, Axis[] axes, uint[] usbButtons, bool tx15 = false)
    {
        this.joystick = joystick;
        this.axes = axes;
        this.usbButtons = usbButtons;
        this.tx15 = tx15;
        UsbAxisLabels = string.Join(",", axes.Select(axis => (axis.Invert ? "-" : "") + "XYZRUV"[axis.Index]));
        UsbButtonLabels = tx15 ? "12,8,6,12" : string.Join(",", usbButtons.Select(ButtonNumber));
    }

    private static int ButtonNumber(uint button)
    {
        int number = 0;
        while (button != 0) { ++number; button >>= 1; }
        return number;
    }

    public static Axis[] ParseAxes(string value)
    {
        string[] fields = (value ?? "X,Y,Z,R").Split(',');
        if (fields.Length != 4) throw new ArgumentException("--axes needs four entries, for example X,Y,Z,-R.");
        var result = new Axis[4];
        for (int i = 0; i < fields.Length; i++)
        {
            string name = fields[i].Trim().ToUpperInvariant();
            bool invert = name.StartsWith("-", StringComparison.Ordinal);
            if (invert) name = name.Substring(1);
            int axis;
            if (!int.TryParse(name, out axis)) axis = name.Length == 1 ? "XYZRUV".IndexOf(name[0]) : -1;
            if (axis < 0 || axis > 5) throw new ArgumentException("Use X, Y, Z, R, U or V for each axis (or indexes 0 to 5).");
            result[i] = new Axis { Index = axis, Invert = invert };
        }
        return result;
    }

    public static uint[] ParseButtons(string value)
    {
        string[] fields = (value ?? "0,0,0,0").Split(',');
        if (fields.Length != 4) throw new ArgumentException("--buttons needs Action, Flight, Map and Back in that order.");
        return fields.Select(field =>
        {
            int button;
            if (!int.TryParse(field, out button) || button < 0 || button > 32)
                throw new ArgumentException("USB joystick buttons are numbered 1 to 32. Use 0 to leave a button unmapped.");
            return button == 0 ? 0u : 1u << (button-1);
        }).ToArray();
    }
    public void Press(Keys key)
    {
        if (down.Add(key) || key == Keys.Up || key == Keys.Down) pressed.Add(key);
    }
    public void Release(Keys key) { down.Remove(key); }
    public void Clear() { down.Clear(); pressed.Clear(); }
    public bool SnapshotRequested { get { return pressed.Contains(Keys.F12); } }
    public WindowsInputDevice Device { get; private set; }

    private static bool GetPad(int index, out Pad state)
    {
        state = new Pad();
        if (!xinput) return false;
        try { return XInputGetState(index, out state) == 0; }
        catch (DllNotFoundException) { xinput = false; }
        catch (EntryPointNotFoundException) { xinput = false; }
        return false;
    }

    public static void Rumble(bool hard)
    {
        if (!xinput || padIndex < 0) return;
        uint vibration = hard ? 0x30005800u : 0x00003800u;
        XInputSetState(padIndex, ref vibration);
        rumbleUntil = Stopwatch.GetTimestamp() + Stopwatch.Frequency/8;
    }

    public static void StopRumble()
    {
        if (rumbleUntil == 0) return;
        if (padIndex >= 0)
        {
            uint vibration = 0;
            XInputSetState(padIndex, ref vibration);
        }
        rumbleUntil = 0;
    }

    private double KeysAxis(Keys positive, Keys negative)
    {
        return (down.Contains(positive) ? 1 : 0) - (down.Contains(negative) ? 1 : 0);
    }

    private static double AxisPosition(uint[] values, Axis binding)
    {
        double value = values[binding.Index]/32767.5 - 1;
        return binding.Invert ? -value : value;
    }

    private static bool GameKey(Keys key)
    {
        switch (key)
        {
            case Keys.W: case Keys.A: case Keys.S: case Keys.D:
            case Keys.Q: case Keys.Z: case Keys.R: case Keys.V:
            case Keys.Up: case Keys.Down: case Keys.Left: case Keys.Right:
            case Keys.E: case Keys.Enter: case Keys.F: case Keys.M: case Keys.J: case Keys.I: case Keys.K: case Keys.L:
                return true;
            default:
                return false;
        }
    }

    private static double NormalizePadAxis(short value)
    {
        return value < 0 ? value/32768.0 : value/32767.0;
    }

    private static long MagnitudeSquared(int x, int y) { return (long)x*x + (long)y*y; }

    private static bool StickMoved(short x, short y, short previousX, short previousY, int deadZone)
    {
        const int meaningfulDelta = 2048;
        return MagnitudeSquared(x, y) >= deadZone*deadZone &&
            (MagnitudeSquared(previousX, previousY) < deadZone*deadZone ||
                MagnitudeSquared(x-previousX, y-previousY) >= meaningfulDelta*meaningfulDelta);
    }

    private static int ButtonAxis(int buttons, int positive, int negative)
    {
        return ((buttons & positive) != 0 ? 1 : 0) - ((buttons & negative) != 0 ? 1 : 0);
    }

    private int ArcadeKeyLane()
    {
        int keys = (pressed.Contains(Keys.J) ? 1 : 0) | (pressed.Contains(Keys.I) ? 2 : 0)
            | (pressed.Contains(Keys.K) ? 4 : 0) | (pressed.Contains(Keys.L) ? 8 : 0);
        switch (keys)
        {
            case 1: return 1;
            case 2: return 2;
            case 4: return 3;
            case 8: return 4;
            default: return 0;
        }
    }

    private static bool TriggerPressed(byte position, ref bool held)
    {
        if (held)
        {
            if (position <= TriggerRelease) held = false;
            return false;
        }
        held = position >= TriggerPress;
        return held;
    }

    private Joy? PollJoystick()
    {
        if (joystick < 0) return null;
        var data = new Joy { Size = (uint)Marshal.SizeOf(typeof(Joy)), Flags = 0xFF };
        return joyGetPosEx((uint)joystick, ref data) == 0 ? (Joy?)data : null;
    }

    internal InputFrame ReadFrame(int padSlot, Pad pad, Joy? sample)
    {
        if (!sample.HasValue) return ReadFrame(padSlot, pad, false, 0);
        Joy data = sample.Value;
        uint[] values = { data.X, data.Y, data.Z, data.R, data.U, data.V };
        usbX = AxisPosition(values, axes[0]);
        usbY = AxisPosition(values, axes[1]);
        usbZ = AxisPosition(values, axes[2]);
        usbYaw = AxisPosition(values, axes[3]);
        InputFrame frame = ReadFrame(padSlot, pad, true, data.Buttons);
        if (tx15) frame.RadioButtons = data.Buttons;
        return frame;
    }

    internal InputFrame ReadFrame(int padSlot, Pad pad, bool springless, uint radioButtons)
    {
        if (padSlot < 0) pad = new Pad();
        Pad previous = padSlot == previousPadSlot ? previousPad : new Pad();
        if (padSlot != previousPadSlot) leftTriggerHeld = rightTriggerHeld = false;
        bool triggerBack = TriggerPressed(pad.LeftTrigger, ref leftTriggerHeld);
        bool triggerAction = TriggerPressed(pad.RightTrigger, ref rightTriggerHeld);
        int edge = pad.Buttons & ~previous.Buttons;
        bool padUsed = edge != 0 || triggerBack || triggerAction
            || StickMoved(pad.LX, pad.LY, previous.LX, previous.LY, LeftActivityDeadZone)
            || StickMoved(pad.RX, pad.RY, previous.RX, previous.RY, RightActivityDeadZone);
        double keyX = KeysAxis(Keys.D, Keys.A), keyY = KeysAxis(Keys.S, Keys.W);
        double keyZ = KeysAxis(Keys.R, Keys.V), keyYaw = KeysAxis(Keys.Z, Keys.Q);
        double keyMenuX = KeysAxis(Keys.Right, Keys.Left), keyMenuY = KeysAxis(Keys.Down, Keys.Up);
        if (!down.Contains(Keys.Right) && !down.Contains(Keys.Left))
            keyMenuX = (pressed.Contains(Keys.Right) ? 1 : 0) - (pressed.Contains(Keys.Left) ? 1 : 0);
        if (keyYaw == 0) keyYaw = keyMenuX;
        if (down.Contains(Keys.ShiftKey) || down.Contains(Keys.LShiftKey) || down.Contains(Keys.RShiftKey)) keyYaw *= 0.45;
        if (springless) Device = WindowsInputDevice.Usb_Joystick;
        else if (padSlot < 0 || TapX >= 0 || pressed.Any(GameKey)) Device = WindowsInputDevice.Keyboard;
        else if (padUsed || padSlot != previousPadSlot || Device == WindowsInputDevice.Usb_Joystick)
            Device = WindowsInputDevice.XInput;

        previousPadSlot = padSlot;
        previousPad = pad;
        uint radioEdge = tx15 ? 0 : radioButtons & ~previousUsbButtons;
        previousUsbButtons = radioButtons;
        int menuPadEdge = Device == WindowsInputDevice.Keyboard ? 0 : edge;
        var frame = new InputFrame {
            Action = pressed.Contains(Keys.E) || pressed.Contains(Keys.Enter) || triggerAction
                || (edge & PadA) != 0 || (radioEdge & usbButtons[0]) != 0,
            Launch = pressed.Contains(Keys.F) || (edge & PadY) != 0 || (radioEdge & usbButtons[1]) != 0,
            Map = pressed.Contains(Keys.M) || (edge & PadView) != 0 || (radioEdge & usbButtons[2]) != 0,
            Back = pressed.Contains(Keys.Escape) || triggerBack
                || (edge & (PadMenu | PadB)) != 0 || (radioEdge & usbButtons[3]) != 0,
            Missions = pressed.Contains(Keys.J) || (edge & PadLeftBumper) != 0,
            Backpack = pressed.Contains(Keys.I) || (edge & PadRightBumper) != 0,
            Diagnostics = pressed.Contains(Keys.F3),
            Nav = (pressed.Contains(Keys.Down) || (menuPadEdge & PadDown) != 0 ? 1 : 0) -
                (pressed.Contains(Keys.Up) || (menuPadEdge & PadUp) != 0 ? 1 : 0),
            DpadX = ButtonAxis(pad.Buttons, PadRight, PadLeft),
            DpadY = ButtonAxis(pad.Buttons, PadDown, PadUp),
            ArcadeLane = ArcadeKeyLane(),
            Springless = springless,
        };
        if (springless)
        {
            frame.X = keyX != 0 ? keyX : usbX;
            frame.Y = keyY != 0 ? keyY : usbY;
            frame.Z = keyZ != 0 ? keyZ : usbZ;
            frame.Yaw = keyYaw != 0 ? keyYaw : usbYaw;
            frame.Digital = keyZ != 0;
        }
        else if (Device == WindowsInputDevice.XInput)
        {
            frame.X = NormalizePadAxis(pad.RX);
            frame.Y = -NormalizePadAxis(pad.RY);
            frame.Z = NormalizePadAxis(pad.LY);
            frame.Yaw = NormalizePadAxis(pad.LX);
            bool useLeft = MagnitudeSquared(pad.LX, pad.LY) >= MagnitudeSquared(pad.RX, pad.RY);
            frame.MenuX = useLeft ? frame.Yaw : frame.X;
            frame.MenuY = useLeft ? -frame.Z : frame.Y;
        }
        else
        {
            frame.X = keyX;
            frame.Y = keyY;
            frame.Z = keyZ;
            frame.Yaw = keyYaw;
            frame.Digital = true;
            frame.MenuX = keyMenuX;
            frame.MenuY = keyMenuY;
        }
        if ((pad.Buttons & PadDirections) != 0 && Device != WindowsInputDevice.Keyboard)
        {
            // A digital direction controls the whole menu vector until the D-pad is released.
            frame.MenuX = frame.DpadX;
            frame.MenuY = frame.DpadY;
        }
        pressed.Clear();
        return frame;
    }

    public int Tick(Lua lua)
    {
        if (rumbleUntil != 0 && Stopwatch.GetTimestamp() >= rumbleUntil) StopRumble();
        var pad = new Pad();
        int found = -1;
        for (int i = 0; i < 4; i++)
        {
            if (GetPad(i, out pad)) { found = i; break; }
        }
        InputFrame frame = ReadFrame(found, pad, PollJoystick());
        if (padIndex != found)
        {
            StopRumble();
            padIndex = found;
        }
        return Tick(lua, frame);
    }

    internal int Tick(Lua lua, InputFrame frame)
    {
        return lua.Call("gtd_tick", vm => PushFrame(vm, frame), 24, true);
    }

    private void PushFrame(Lua lua, InputFrame frame)
    {
        lua.Push(frame.X); lua.Push(frame.Y); lua.Push(frame.Z); lua.Push(frame.Yaw); lua.Push(frame.Digital);
        lua.Push(frame.Springless);
        lua.Push(frame.Action); lua.Push(frame.Launch); lua.Push(frame.Map); lua.Push(frame.Back);
        lua.Push(frame.Diagnostics); lua.Push(frame.Nav);
        if (TapX < 0) { lua.PushNil(); lua.PushNil(); }
        else { lua.Push(TapX); lua.Push(TapY); }
        lua.Push(Device == WindowsInputDevice.Usb_Joystick ? "usb" : Device == WindowsInputDevice.XInput ? "gamepad" : "keyboard");
        lua.Push(UsbButtonLabels);
        if (frame.MenuX.HasValue) lua.Push(frame.MenuX.Value); else lua.PushNil();
        if (frame.MenuY.HasValue) lua.Push(frame.MenuY.Value); else lua.PushNil();
        lua.Push(frame.DpadX); lua.Push(frame.DpadY);
        lua.Push(frame.Missions); lua.Push(frame.Backpack);
        if (frame.RadioButtons.HasValue) lua.Push(frame.RadioButtons.Value); else lua.PushNil();
        lua.Push(frame.ArcadeLane);
        TapX = TapY = -1;
    }
}
