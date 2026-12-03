using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal static class WindowsInputTest
{
    private static void Main(string[] args)
    {
        var axes = Controls.ParseAxes("Y,-X,5,-3");
        if (axes[0].Index != 1 || axes[0].Invert || axes[1].Index != 0 || !axes[1].Invert
            || axes[2].Index != 5 || axes[2].Invert || axes[3].Index != 3 || !axes[3].Invert)
            throw new Exception("Windows axis binding does not preserve the requested order or polarity.");
        var buttons = Controls.ParseButtons("1,32,9,0");
        if (buttons[0] != 1 || buttons[1] != (1u << 31) || buttons[2] != 256 || buttons[3] != 0)
            throw new Exception("Windows joystick button mapping is incorrect.");
        Reject(() => Controls.ParseAxes("X,Y,7,R"));
        Reject(() => Controls.ParseButtons("1,2,3,33"));
        Console.WriteLine("PASS Windows joystick axis names, inversion, and button bindings");
        XboxInput(axes, buttons);
        ArcadeSignalKeys();
        ReplayXbox(args[0], args[1], args[2]);
        ReplayAnalogXbox(args[0], args[1], args[2]);
        UsbJoystickInput();
        if (args.Length > 3) ReplayObservedEdgeTX(args[0], args[1], args[2], args[3]);
        ReplayAnalogTx15(args[0], args[1], args[2]);
        SupportPrivacy(args[0]);
        SupportMapping(args[0], axes, buttons);
        SaveEntropy();
        SaveBinding();
    }

    private static void ReplayXbox(string testFolder, string windows, string fixture)
    {
        const ushort up = 0x0001, down = 0x0002, left = 0x0004, right = 0x0008;
        const ushort view = 0x0020, lb = 0x0100, rb = 0x0200, a = 0x1000, y = 0x8000;
        var controls = new Controls(-1, Controls.ParseAxes(null), Controls.ParseButtons(null));
        using (var surface = new Surface(Path.Combine(windows, "assets"), Path.Combine(testFolder, "xbox-replay"), true))
        using (var lua = new Lua())
        {
            surface.Expose(lua);
            lua.Push(Path.Combine(windows, "game.lua").Replace('\\', '/'));
            lua.SetGlobal("gtd_bundle");
            lua.Run(fixture);
            lua.Call("check_cabinet_signal_bindings", null, 0, false);
            Console.WriteLine("PASS packaged arcade signal bindings for Xbox, TX-15 USB, keyboard and reconnect");

            ReplayTick(lua, controls, new Controls.Pad());
            ReplayTick(lua, controls, new Controls.Pad { RightTrigger = byte.MaxValue });
            ReplayTick(lua, controls, new Controls.Pad { Buttons = right, RX = 16384, RY = 24576, LX = -8192, LY = 4096 });
            lua.Call("check_xbox_title", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = down | a });
            lua.Call("check_xbox_settings", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = up });
            lua.Call("check_xbox_reversal", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = left });
            lua.Call("check_xbox_left", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { LeftTrigger = byte.MaxValue });
            lua.Call("check_xbox_settings_back", null, 0, false);

            lua.Call("prepare_xbox_flight", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = lb });
            lua.Call("check_xbox_shortcut", vm => { vm.Push("missions"); vm.Push("missions"); vm.Push(true); }, 3, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = lb });
            lua.Call("check_xbox_shortcut", vm => { vm.Push("missions"); vm.Push("missions"); vm.Push(false); }, 3, false);
            ReplayTick(lua, controls, new Controls.Pad { LeftTrigger = byte.MaxValue });
            lua.Call("check_xbox_shortcut_back", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = rb });
            lua.Call("check_xbox_shortcut", vm => { vm.Push("garage"); vm.Push("backpack"); vm.Push(true); }, 3, false);
            ReplayTick(lua, controls, new Controls.Pad { LeftTrigger = byte.MaxValue });
            lua.Call("check_xbox_shortcut_back", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = view });
            ReplayTick(lua, controls, new Controls.Pad { Buttons = down });
            ReplayTick(lua, controls, new Controls.Pad { Buttons = down });
            lua.Call("check_xbox_map", null, 0, false);
            ReplayTick(lua, controls, new Controls.Pad { Buttons = view });
            ReplayTick(lua, controls, new Controls.Pad { Buttons = y });
            lua.Call("capture_xbox_heading", null, 0, false);
            for (int i = 0; i < 8; i++) ReplayTick(lua, controls, new Controls.Pad { LX = short.MaxValue });
            ReplayTick(lua, controls, new Controls.Pad { Buttons = y });
            lua.Call("check_xbox_flight", null, 0, false);
        }
        Console.WriteLine("PASS Xbox triggers and shortcuts through the Windows host and packaged menus, map, camera and return");
    }

    private static void ReplayTick(Lua lua, Controls controls, Controls.Pad pad)
    {
        if (controls.Tick(lua, controls.ReadFrame(0, pad, false, 0)) != 0)
            throw new Exception("Packaged game exited during the Xbox replay.");
    }

    private struct AnalogSample
    {
        public double X, Y, Throttle, Yaw;
        public string Button;
    }

    private static short PadAxis(double value)
    {
        return (short)Math.Round(value * (value < 0 ? 32768 : 32767));
    }

    private static void ReplayAnalogXbox(string testFolder, string windows, string fixture)
    {
        var controls = new Controls(-1, Controls.ParseAxes(null), Controls.ParseButtons(null));
        ReplayAnalog(testFolder, windows, fixture, "gamepad", (lua, sample) =>
        {
            ushort buttons = 0;
            switch (sample.Button)
            {
                case "flight": buttons = 0x8000; break;
                case "back": buttons = 0x2000; break;
                case "dpad-up": buttons = 0x0001; break;
            }
            ReplayTick(lua, controls, new Controls.Pad
            {
                RX = PadAxis(sample.X), RY = PadAxis(-sample.Y),
                LX = PadAxis(sample.Yaw), LY = PadAxis(sample.Throttle),
                RightTrigger = sample.Button == "action" ? byte.MaxValue : (byte)0,
                Buttons = buttons,
            });
        });
    }

    private static uint UsbAxis(double value)
    {
        return (uint)Math.Round((value+1)*32767.5);
    }

    private static Dictionary<string, int[]> ReadObservedMixer(string trace)
    {
        const string prefix = "BR_MIX_DATA ", model = " EdgeTX Games,";
        var samples = new Dictionary<string, int[]>(StringComparer.Ordinal);
        foreach (string line in File.ReadLines(trace))
        {
            if (!line.StartsWith(prefix, StringComparison.Ordinal)) continue;
            int split = line.IndexOf(model, StringComparison.Ordinal);
            if (split <= prefix.Length) throw new Exception("Expected an EdgeTX Games mixer sample.");
            string name = line.Substring(prefix.Length, split-prefix.Length);
            string[] fields = line.Substring(split+model.Length).Split(',');
            if (fields.Length != 22) throw new Exception("Incomplete mixer sample: " + name);
            var values = new int[fields.Length];
            for (int i = 0; i < fields.Length; i++)
                if (!int.TryParse(fields[i], NumberStyles.Integer, CultureInfo.InvariantCulture, out values[i])
                    || Math.Abs((long)values[i]) > 1024)
                    throw new Exception("Invalid mixer value: " + name);
            samples.Add(name, values);
        }
        if (samples.Count != 27) throw new Exception("Expected neutral, eight stick samples, and 18 switch samples.");
        return samples;
    }

    private static uint ClassicAxis(int channel)
    {
        // EdgeTX packs signed mixer output into 11 bits. WinMM exposes 16-bit positions.
        int hid = Math.Min(channel + 1024, 2047);
        return (uint)Math.Round(hid * (65535.0 / 2047));
    }

    private static void ReplayObservedEdgeTX(string testFolder, string windows, string fixture, string log)
    {
        var samples = ReadObservedMixer(log);
        var controls = new Controls(0, Controls.ParseAxes("X,-Y,Z,V"), Controls.ParseButtons(null), true);
        using (var surface = new Surface(Path.Combine(windows, "assets"), Path.Combine(testFolder, "observed-tx15"), true))
        using (var lua = new Lua())
        {
            surface.Expose(lua);
            lua.Push(Path.Combine(windows, "game.lua").Replace('\\', '/'));
            lua.SetGlobal("gtd_bundle");
            lua.Run(fixture);
            lua.Call("prepare_observed_radio", null, 0, false);

            Action<string, int, int> send = (name, expectedAxis, expectedDirection) =>
            {
                int[] mixer = samples[name];
                var report = new Controls.Joy { X = ClassicAxis(mixer[0]), Y = ClassicAxis(mixer[1]),
                    Z = ClassicAxis(mixer[2]), V = ClassicAxis(mixer[3]) };
                for (int index = 0; index < 6; index++)
                {
                    int shift = index*2;
                    uint up = mixer[4+shift] > 0 ? 1u : 0u, down = mixer[5+shift] > 0 ? 2u : 0u;
                    uint pair = up | down;
                    uint expected = mixer[16+index] < 0 ? 1u : mixer[16+index] > 0 ? 2u : 0u;
                    if (pair != expected) throw new Exception("Observed channel pair differs from switch position: " + name);
                    report.Buttons |= pair << shift;
                }
                Controls.InputFrame frame = controls.ReadFrame(-1, new Controls.Pad(), report);
                if (frame.RadioButtons != report.Buttons || !frame.Springless || frame.Digital)
                    throw new Exception("WinMM-shaped observation lost its radio inputs: " + name);
                double[] axes = { frame.X, frame.Y, frame.Z, frame.Yaw };
                for (int axis = 0; axis < axes.Length; axis++)
                {
                    bool valid = axis == expectedAxis ? axes[axis]*expectedDirection > 0.75 : Math.Abs(axes[axis]) < 0.002;
                    if (!valid) throw new Exception("Observed movement reached the wrong game axis: " + name);
                }
                if (controls.Tick(lua, frame) != 0) throw new Exception("Observed mixer replay exited the game.");
                lua.Call("check_observed_radio_axes", vm => { foreach (double axis in axes) vm.Push(axis); }, 4, false);
            };

            send("NEUTRAL", -1, 0);
            for (int index = 0; index < 4; index++)
            {
                int axis = 3-index;
                int polarity = axis == 1 ? -1 : 1;
                send("AXIS " + index + " LOW", axis, -polarity);
                send("AXIS " + index + " HIGH", axis, polarity);
            }
            for (int index = 0; index < 6; index++)
            {
                int bank = index+1;
                string name = "S" + (char)('A'+index);
                foreach (string position in new[] { "UP", "MID", "DOWN" })
                {
                    int[] sample = samples[name + " " + position];
                    int end = position == "UP" ? -1 : position == "MID" && index < 4 ? 0 : 1;
                    for (int other = 0; other < 6; other++)
                        if (Math.Sign(sample[16+other]) != (other == index ? end : -1))
                            throw new Exception("Observed physical switch positions differ from trace label: " + name + " " + position);
                }
                if (index >= 4) continue; // SE has no binding, and SF is sampled with elapsed time below.
                string[] positions = { "UP", "MID", "DOWN", "DOWN", "MID", "DOWN", "UP" };
                for (int step = 0; step < positions.Length; step++)
                {
                    send(name + " " + positions[step], -1, 0);
                    int phase = step+1;
                    lua.Call("check_observed_radio_switch", vm => { vm.Push(bank); vm.Push(phase); }, 2, false);
                }
            }
            foreach (string position in new[] { "UP", "MID", "DOWN" })
            {
                send("SE " + position, -1, 0);
                lua.Call("check_observed_radio_action", vm => vm.Push("idle"), 1, false);
            }
            send("SF MID", -1, 0); // The two-position model reports the down end here.
            lua.Call("check_observed_radio_action", vm => vm.Push("idle"), 1, false);
            send("SF UP", -1, 0);
            lua.Call("check_observed_radio_action", vm => vm.Push("tap"), 1, false);
            for (int i = 0; i < 25; i++) send("SF DOWN", -1, 0);
            lua.Call("check_observed_radio_action", vm => vm.Push("held"), 1, false);
            send("SF UP", -1, 0);
            lua.Call("check_observed_radio_action", vm => vm.Push("held"), 1, false);
        }
        Console.WriteLine("PASS observed EdgeTX Games mixer through Windows axes, SA-SF pairs, GTD shortcuts, and cabinet signals");
    }

    private static void ReplayAnalogTx15(string testFolder, string windows, string fixture)
    {
        var controls = new Controls(0, Controls.ParseAxes("X,-Y,Z,V"), Controls.ParseButtons(null), true);
        uint switches = 0x555; // One bit set per switch pair, all in their up positions.
        ReplayAnalog(testFolder, windows, fixture, "usb", (lua, sample) =>
        {
            switch (sample.Button)
            {
                case "missions": switches ^= 3u; break;
                case "backpack": switches ^= 3u << 2; break;
                case "map": switches ^= 3u << 4; break;
                case "flight": switches ^= 3u << 6; break;
            }
            var report = new Controls.Joy
            {
                X = UsbAxis(sample.X), Y = UsbAxis(-sample.Y),
                Z = UsbAxis(sample.Throttle), V = UsbAxis(sample.Yaw),
                Buttons = sample.Button == "action" ? switches ^ (3u << 10) : switches,
            };
            if (sample.Button == "back") controls.Press(Keys.Escape);
            var input = controls.ReadFrame(-1, new Controls.Pad(),
                sample.Button == "disconnect" ? (Controls.Joy?)null : report);
            if (sample.Button == "back") controls.Release(Keys.Escape);
            if (controls.Tick(lua, input) != 0)
                throw new Exception("Packaged game exited during the USB radio replay.");
        });
    }

    private static void UsbJoystickInput()
    {
        var controls = new Controls(0, Controls.ParseAxes("V,-U,-Z,R"), Controls.ParseButtons("4,9,17,32"));
        var report = new Controls.Joy
        {
            V = 65535, U = 16384, Z = 65535, R = 49152,
            Buttons = (1u << 3) | (1u << 8) | (1u << 16) | (1u << 31),
        };
        var frame = controls.ReadFrame(-1, new Controls.Pad(), report);
        if (controls.Device != WindowsInputDevice.Usb_Joystick || !frame.Springless || frame.Digital
            || frame.X != 1 || Math.Abs(frame.Y-0.5) > 0.001 || frame.Z != -1 || Math.Abs(frame.Yaw-0.5) > 0.001
            || !frame.Action || !frame.Launch || !frame.Map || !frame.Back || frame.RadioButtons.HasValue)
            throw new Exception("Generic USB axes, polarity, throttle mode, or button bindings changed.");
        frame = controls.ReadFrame(-1, new Controls.Pad(), report);
        if (frame.Action || frame.Launch || frame.Map || frame.Back)
            throw new Exception("Holding a generic USB switch repeated its action.");
        frame = controls.ReadFrame(-1, new Controls.Pad(), null);
        if (controls.Device != WindowsInputDevice.Keyboard || !frame.Digital || frame.Springless)
            throw new Exception("Disconnecting a generic USB device did not restore keyboard input.");
        Console.WriteLine("PASS generic USB joystick axes, inverted calibration, switch edges and keyboard fallback");
    }

    private static void ArcadeSignalKeys()
    {
        var controls = new Controls(-1, Controls.ParseAxes(null), Controls.ParseButtons(null));
        Keys[] signals = { Keys.J, Keys.I, Keys.K, Keys.L };
        controls.Press(Keys.D);
        for (int i = 0; i < signals.Length; i++)
        {
            controls.Press(signals[i]);
            var frame = controls.ReadFrame(-1, new Controls.Pad(), null);
            if (frame.ArcadeLane != i + 1 || frame.X != 1)
                throw new Exception("Arcade signal keys must preserve direction order and independent steering.");
            controls.Press(signals[i]);
            if (controls.ReadFrame(-1, new Controls.Pad(), null).ArcadeLane != 0)
                throw new Exception("Holding a signal key must not repeat its lane.");
            controls.Release(signals[i]);
        }
        controls.Press(Keys.J);
        controls.Press(Keys.I);
        if (controls.ReadFrame(-1, new Controls.Pad(), null).ArcadeLane != 0)
            throw new Exception("Simultaneous arcade signal keys must leave the lane unselected.");
        Console.WriteLine("PASS J/I/K/L signal edges and independent keyboard steering");
    }

    private static void ReplayAnalog(string testFolder, string windows, string fixture, string device,
        Action<Lua, AnalogSample> send)
    {
        using (var surface = new Surface(Path.Combine(windows, "assets"),
            Path.Combine(testFolder, device + "-analog-replay"), true))
        using (var lua = new Lua())
        {
            surface.Expose(lua);
            lua.Push(Path.Combine(windows, "game.lua").Replace('\\', '/'));
            lua.SetGlobal("gtd_bundle");
            var sample = new AnalogSample();
            lua.NewTable();
            lua.Bind("analog", vm =>
            {
                sample.X = lua.Number(1);
                sample.Y = lua.Number(2);
                sample.Throttle = lua.Number(3);
                sample.Yaw = lua.Number(4);
                sample.Button = lua.String(5);
                return 0;
            });
            lua.SetGlobal("replay");
            lua.Run(fixture);
            lua.Call("prepare_analog_playthrough", vm => vm.Push(device), 1, false);
            for (int tick = 0; tick < 2500; tick++)
            {
                if (lua.Call("next_analog_frame", null, 0, true) == 0) return;
                send(lua, sample);
            }
            throw new Exception("Packaged " + device + " analog playthrough exceeded its frame budget.");
        }
    }

    private static void XboxInput(Controls.Axis[] axes, uint[] buttons)
    {
        const int slot = 2;
        const ushort up = 0x0001, down = 0x0002, left = 0x0004, right = 0x0008;
        const ushort menu = 0x0010, view = 0x0020, a = 0x1000, b = 0x2000, y = 0x8000;
        var controls = new Controls(-1, axes, buttons);
        var idle = new Controls.Pad();
        var frame = controls.ReadFrame(slot, idle, false, 0);
        if (controls.Device != WindowsInputDevice.XInput || frame.MenuX != 0 || frame.MenuY != 0)
            throw new Exception("An Xbox controller connected at startup must show its prompts before any button press.");

        var pad = new Controls.Pad { RX = short.MinValue, RY = short.MaxValue };
        frame = controls.ReadFrame(slot, pad, false, 0);
        if (controls.Device != WindowsInputDevice.XInput || frame.X != -1 || frame.Y != -1
            || frame.MenuX != -1 || frame.MenuY != -1 || frame.Digital || frame.Springless)
            throw new Exception("Xbox right stick did not reach full range in world and menu input.");

        pad = new Controls.Pad { LX = 23000, LY = short.MinValue };
        frame = controls.ReadFrame(slot, pad, false, 0);
        if (frame.X != 0 || frame.Y != 0 || frame.Z != -1 || frame.Yaw < 0.65
            || frame.MenuX < 0.65 || frame.MenuY != 1)
            throw new Exception("Xbox left stick should provide yaw and throttle in the world, and both menu axes.");

        ushort[] directions = { up, down, left, right };
        int[] expectedX = { 0, 0, -1, 1 }, expectedY = { -1, 1, 0, 0 };
        for (int i = 0; i < directions.Length; i++)
        {
            // Consecutive directions arrive without an idle sample. Both analog axes are also deflected.
            pad = new Controls.Pad { Buttons = directions[i], RX = short.MaxValue, RY = short.MaxValue };
            frame = controls.ReadFrame(slot, pad, false, 0);
            if (frame.DpadX != expectedX[i] || frame.DpadY != expectedY[i] || frame.Nav != expectedY[i]
                || frame.MenuX != expectedX[i] || frame.MenuY != expectedY[i] || frame.X != 1 || frame.Y != -1)
                throw new Exception("Xbox D-pad direction must override both analog menu axes and keep the world axes independent.");
            frame = controls.ReadFrame(slot, pad, false, 0);
            if (frame.DpadX != expectedX[i] || frame.DpadY != expectedY[i] || frame.Nav != 0
                || frame.MenuX != expectedX[i] || frame.MenuY != expectedY[i])
                throw new Exception("Holding an Xbox direction must retain the D-pad state and send a map edge only once.");
        }
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (frame.MenuX != 0 || frame.MenuY != 0 || frame.DpadX != 0 || frame.DpadY != 0)
            throw new Exception("Releasing a D-pad direction should not produce a new menu edge.");

        pad = new Controls.Pad { Buttons = down | right | a | y | view | menu, RX = -26000, RY = 23000 };
        frame = controls.ReadFrame(slot, pad, false, 0);
        if (frame.MenuX != 1 || frame.MenuY != 1 || frame.X >= 0 || frame.Y >= 0 || frame.Nav != 1
            || frame.DpadX != 1 || frame.DpadY != 1 || !frame.Action || !frame.Launch || !frame.Map || !frame.Back)
            throw new Exception("Xbox D-pad and button bindings collided with world axes or lost their actions.");
        frame = controls.ReadFrame(slot, pad, false, 0);
        if (frame.MenuX != 1 || frame.MenuY != 1 || frame.Nav != 0
            || frame.Action || frame.Launch || frame.Map || frame.Back)
            throw new Exception("D-pad directions must stay held while Xbox actions and map zoom send a single edge.");
        frame = controls.ReadFrame(slot, new Controls.Pad { Buttons = up | left | b }, false, 0);
        if (frame.MenuX != -1 || frame.MenuY != -1 || frame.DpadX != -1 || frame.DpadY != -1
            || frame.Nav != -1 || !frame.Back)
            throw new Exception("Xbox D-pad Up/Left or the B back action was lost.");

        controls.Press(Keys.Down);
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (controls.Device != WindowsInputDevice.Keyboard || frame.MenuY != 1)
            throw new Exception("Keyboard arrows must activate keyboard controls with an idle Xbox pad connected.");
        controls.Release(Keys.Down);
        frame = controls.ReadFrame(slot, new Controls.Pad { RX = 500, LY = -400 }, false, 0);
        if (controls.Device != WindowsInputDevice.Keyboard || frame.MenuY != 0)
            throw new Exception("Idle controller drift reset the keyboard prompt or retained a released direction.");
        controls.Press(Keys.Left);
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (frame.MenuX != -1 || frame.Yaw != -1)
            throw new Exception("The Left Arrow must navigate menus and aim the camera.");
        controls.Press(Keys.ShiftKey);
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (frame.MenuX != -1 || Math.Abs(frame.Yaw + 0.45) > 0.00001)
            throw new Exception("Shift should slow keyboard camera aim without slowing menu navigation.");
        controls.Release(Keys.ShiftKey);
        controls.Release(Keys.Left);
        controls.Press(Keys.Right);
        controls.Release(Keys.Right);
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (frame.MenuX != 1 || frame.Yaw != 1)
            throw new Exception("A quick arrow tap between frames must still navigate and aim.");
        frame = controls.ReadFrame(slot, new Controls.Pad { Buttons = a }, false, 0);
        if (controls.Device != WindowsInputDevice.XInput || !frame.Action)
            throw new Exception("Using the Xbox controller again did not switch the active controls.");
        frame = controls.ReadFrame(-1, idle, false, 0);
        if (controls.Device != WindowsInputDevice.Keyboard || frame.Action || !frame.Digital
            || frame.X != 0 || frame.Y != 0 || frame.Z != 0 || frame.Yaw != 0)
            throw new Exception("Unplugging the Xbox controller must restore idle keyboard input.");
        frame = controls.ReadFrame(slot, new Controls.Pad { Buttons = a }, false, 0);
        if (controls.Device != WindowsInputDevice.XInput || !frame.Action)
            throw new Exception("Reconnecting a pad left a stale A button edge.");
        controls.Press(Keys.Escape);
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (controls.Device != WindowsInputDevice.XInput || !frame.Back)
            throw new Exception("Escape must still go back during Xbox play without swapping the prompts.");
        controls.Press(Keys.E);
        frame = controls.ReadFrame(slot, new Controls.Pad { Buttons = down }, false, 0);
        if (controls.Device != WindowsInputDevice.Keyboard || !frame.Action || frame.Nav != 0 || frame.MenuY != 0)
            throw new Exception("A keyboard action must not inherit a simultaneous D-pad navigation edge.");

        frame = controls.ReadFrame(slot, new Controls.Pad { RightTrigger = 127, LeftTrigger = 127 }, false, 0);
        if (controls.Device != WindowsInputDevice.Keyboard || frame.Action || frame.Back)
            throw new Exception("Light trigger pressure should leave keyboard prompts and actions alone.");
        frame = controls.ReadFrame(slot, new Controls.Pad { RightTrigger = 128 }, false, 0);
        if (controls.Device != WindowsInputDevice.XInput || !frame.Action || frame.Back)
            throw new Exception("A right trigger press must take over the controls and emit Action only.");
        frame = controls.ReadFrame(slot, new Controls.Pad { RightTrigger = 81, LeftTrigger = 128 }, false, 0);
        if (frame.Action || !frame.Back)
            throw new Exception("The left trigger must emit Back independently while the right trigger remains held.");
        frame = controls.ReadFrame(slot, new Controls.Pad { RightTrigger = 255, LeftTrigger = 255 }, false, 0);
        if (frame.Action || frame.Back)
            throw new Exception("Held triggers must not repeat after moving across the hysteresis band.");
        frame = controls.ReadFrame(slot, new Controls.Pad { RightTrigger = 80, LeftTrigger = 80 }, false, 0);
        if (frame.Action || frame.Back)
            throw new Exception("Releasing triggers should only re-arm the next press.");
        frame = controls.ReadFrame(slot, new Controls.Pad { Buttons = a | b, RightTrigger = 255, LeftTrigger = 255 }, false, 0);
        if (!frame.Action || !frame.Back)
            throw new Exception("Trigger and button aliases must merge into the same active control channels.");

        var shortcuts = new Controls.Pad { Buttons = 0x0100 | 0x0200 };
        frame = controls.ReadFrame(slot, shortcuts, false, 0);
        if (!frame.Missions || !frame.Backpack || frame.Action || frame.Back || frame.Map || frame.Launch)
            throw new Exception("Xbox bumpers must send independent mission and backpack shortcuts.");
        frame = controls.ReadFrame(slot, shortcuts, false, 0);
        if (frame.Missions || frame.Backpack)
            throw new Exception("Holding the bumpers must not repeat menu shortcuts.");
        controls.Press(Keys.J);
        controls.Press(Keys.I);
        frame = controls.ReadFrame(slot, idle, false, 0);
        if (controls.Device != WindowsInputDevice.Keyboard || !frame.Missions || !frame.Backpack)
            throw new Exception("J and I must provide the corresponding keyboard shortcuts.");
        Console.WriteLine("PASS Xbox axes, D-pad, trigger hysteresis and switchback, bumper and keyboard shortcuts, reconnect and fine aim");
    }

    private static void SaveEntropy()
    {
        string key = SaveCrypto.Entropy();
        if (key == null || !Regex.IsMatch(key, @"\A[0-9a-f]{64}\z") || key == SaveCrypto.Entropy())
            throw new Exception("Windows secure key generation did not produce distinct 32-byte seeds.");
        Console.WriteLine("PASS Windows save entropy supplies distinct 32-byte random seeds");
    }

    private static void SaveBinding()
    {
        byte[] firmware = new byte[40];
        firmware[1] = 3;
        firmware[4] = 32;
        firmware[8] = 0;
        firmware[9] = 4;
        firmware[14] = 1;
        firmware[15] = 24;
        if (SaveCrypto.BindingFromFirmware(firmware) != null)
            throw new Exception("Windows save binding accepted an absent UUID.");
        for (int i = 22; i < 38; i++) firmware[i] = 0xff;
        if (SaveCrypto.BindingFromFirmware(firmware) != null)
            throw new Exception("Windows save binding accepted an unassigned UUID.");
        for (int i = 22; i < 38; i++) firmware[i] = (byte)i;
        string binding = SaveCrypto.BindingFromFirmware(firmware);
        if (binding == null || !Regex.IsMatch(binding, @"\A[0-9a-f]{64}\z") ||
            binding != SaveCrypto.BindingFromFirmware(firmware))
            throw new Exception("Windows firmware binding is not a stable hash.");
        firmware[37]++;
        if (binding == SaveCrypto.BindingFromFirmware(firmware))
            throw new Exception("Windows firmware binding failed to use the UUID bytes.");
        firmware[4] = 31;
        if (SaveCrypto.BindingFromFirmware(firmware) != null)
            throw new Exception("Windows firmware binding accepted a truncated string terminator.");
        Console.WriteLine("PASS Windows SMBIOS binding hashes valid UUIDs and rejects absent and truncated data");
    }

    private static void SupportPrivacy(string testFolder)
    {
        string folder = Path.Combine(testFolder, "windows-support");
        string reportPath = Path.Combine(folder, SupportReport.Name);
        const string fakePrivateText = @"C:\Users\SyntheticPilot\pilot@example.invalid";
        var version = new Version(0, 14, 2, 0);
        var report = new SupportReport(folder, version);
        report.Start(SupportReport.Stage.Game_Load);
        if (!report.Fail(SupportReport.Stage.Game_Load, new InvalidOperationException(fakePrivateText)))
            throw new Exception("Windows support crash report could not be written.");

        string reportText = File.ReadAllText(reportPath);
        if (reportText.Contains(fakePrivateText) || !reportText.Contains("build=0.14.2")
            || !reportText.Contains("status=failed") || !reportText.Contains("last_crash_reason=game-error"))
            throw new Exception("Windows crash reporting did not classify the failure privately.");

        string[] legacy = File.ReadAllLines(reportPath);
        Array.Resize(ref legacy, 10);
        File.WriteAllLines(reportPath, legacy);
        report = new SupportReport(folder, version);
        report.Frame(WindowsInputDevice.Usb_Joystick);
        reportText = File.ReadAllText(reportPath);
        if (!reportText.Contains("status=running") || !reportText.Contains("device=usb-joystick")
            || !reportText.Contains("last_crash_stage=game-load") || !reportText.Contains("last_crash_reason=game-error"))
            throw new Exception("Windows support history did not preserve the legacy crash classification.");

        report = new SupportReport(folder, version);
        report.Close();
        reportText = File.ReadAllText(reportPath);
        if (!reportText.Contains("last_crash_stage=game-load") || !reportText.Contains("last_crash_reason=game-error"))
            throw new Exception("Windows support history could not read the extended report.");

        File.WriteAllText(reportPath, reportText.Replace("last_crash_reason=game-error", "last_crash_reason=" + fakePrivateText));
        report = new SupportReport(folder, version);
        report.Close();
        reportText = File.ReadAllText(reportPath);
        if (reportText.Contains(fakePrivateText) || !reportText.Contains("status=closed")
            || !reportText.Contains("last_crash_stage=none") || !reportText.Contains("last_crash_reason=none"))
            throw new Exception("Windows support report carried unsafe previous-file content forward.");
        Console.WriteLine("PASS Windows support report categorizes errors and carries only allowlisted crash history.");
    }

    private static void SupportMapping(string testFolder, Controls.Axis[] axes, uint[] buttons)
    {
        string folder = Path.Combine(testFolder, "windows-support-mapping");
        string path = Path.Combine(folder, SupportReport.Name);
        var version = new Version(0, 14, 2, 0);
        var report = new SupportReport(folder, version);
        report.ConfigureInput(new Controls(23456, axes, buttons));
        report.Start(SupportReport.Stage.Game_Load);
        string text = File.ReadAllText(path);
        if (!text.Contains("usb_hid=pending") || !text.Contains("usb_axes_ail_ele_thr_rud=Y,-X,V,-R")
            || !text.Contains("usb_buttons_action_flight_map_back=1,32,9,0") || text.Contains("23456"))
            throw new Exception("Windows support report did not safely normalize the requested USB mapping.");

        report.Frame(WindowsInputDevice.XInput);
        text = File.ReadAllText(path);
        if (!text.Contains("device=xinput") || !text.Contains("usb_hid=requested-unavailable"))
            throw new Exception("Windows support report did not record the fallback after a missing USB controller.");

        report.Frame(WindowsInputDevice.Usb_Joystick);
        text = File.ReadAllText(path);
        if (!text.Contains("device=usb-joystick") || !text.Contains("usb_hid=active"))
            throw new Exception("Windows support report missed the USB connection transition.");

        report = new SupportReport(folder, version);
        report.ConfigureInput(new Controls(-1, axes, buttons));
        report.Frame(WindowsInputDevice.Keyboard);
        text = File.ReadAllText(path);
        if (!text.Contains("device=keyboard") || !text.Contains("usb_hid=not-requested")
            || !text.Contains("usb_axes_ail_ele_thr_rud=none") || !text.Contains("usb_buttons_action_flight_map_back=none"))
            throw new Exception("Windows support report exposed inactive USB configuration during keyboard play.");
        Console.WriteLine("PASS Windows support report shows safe mapping and requested USB availability at each transition.");
    }

    private static void Reject(Action parse)
    {
        try { parse(); }
        catch (ArgumentException) { return; }
        throw new Exception("Invalid binding was accepted.");
    }
}
