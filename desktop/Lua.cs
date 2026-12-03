using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

internal sealed class Lua : IDisposable
{
    private const string Library = "lua53.dll";
    private const CallingConvention Cdecl = CallingConvention.Cdecl;
    private readonly List<Function> delegates = new List<Function>();
    public readonly IntPtr State;
    public string CallbackError;

    [UnmanagedFunctionPointer(Cdecl)]
    public delegate int Function(IntPtr state);

    [DllImport(Library, CallingConvention = Cdecl)] private static extern IntPtr luaL_newstate();
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void luaL_openlibs(IntPtr state);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_close(IntPtr state);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern int luaL_loadfilex(IntPtr state, byte[] path, IntPtr mode);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern int lua_pcallk(IntPtr state, int args, int results, int error, IntPtr ctx, IntPtr fn);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_pushcclosure(IntPtr state, Function callback, int count);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_settop(IntPtr state, int index);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_setfield(IntPtr state, int index, string name);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern int lua_getglobal(IntPtr state, string name);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_setglobal(IntPtr state, string name);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_createtable(IntPtr state, int array, int records);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern double lua_tonumberx(IntPtr state, int index, IntPtr result);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern IntPtr lua_tolstring(IntPtr state, int index, out UIntPtr length);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern IntPtr lua_pushlstring(IntPtr state, byte[] value, UIntPtr length);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_pushnumber(IntPtr state, double value);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_pushboolean(IntPtr state, int value);
    [DllImport(Library, CallingConvention = Cdecl)] private static extern void lua_pushnil(IntPtr state);

    public Lua()
    {
        State = luaL_newstate();
        if (State == IntPtr.Zero) throw new InvalidOperationException("Could not allocate the Lua VM.");
        luaL_openlibs(State);
    }

    public void NewTable() { lua_createtable(State, 0, 16); }
    public void SetGlobal(string name) { lua_setglobal(State, name); }

    public void Bind(string name, Function callback)
    {
        Function guarded = delegate(IntPtr state)
        {
            try { return callback(state); }
            catch (Exception error)
            {
                CallbackError = name + ": " + error.Message;
                return 0;
            }
        };
        delegates.Add(guarded);
        lua_pushcclosure(State, guarded, 0);
        lua_setfield(State, -2, name);
    }

    public int Int(int index) { return (int)Math.Floor(lua_tonumberx(State, index, IntPtr.Zero) + 0.5); }
    public double Number(int index) { return lua_tonumberx(State, index, IntPtr.Zero); }
    public string String(int index)
    {
        UIntPtr length;
        var pointer = lua_tolstring(State, index, out length);
        if (pointer == IntPtr.Zero) return null;
        var bytes = new byte[checked((int)length.ToUInt64())];
        Marshal.Copy(pointer, bytes, 0, bytes.Length);
        return Encoding.UTF8.GetString(bytes);
    }

    public void Push(string value)
    {
        if (value == null) { PushNil(); return; }
        var bytes = Encoding.UTF8.GetBytes(value);
        lua_pushlstring(State, bytes, (UIntPtr)bytes.Length);
    }
    public void Push(double value) { lua_pushnumber(State, value); }
    public void Push(bool value) { lua_pushboolean(State, value ? 1 : 0); }
    public void PushNil() { lua_pushnil(State); }

    private void Check(int error)
    {
        if (error == 0 && CallbackError == null) return;
        var message = CallbackError ?? String(-1) ?? "Unknown Lua error.";
        CallbackError = null;
        lua_settop(State, 0);
        throw new InvalidOperationException(message);
    }

    public void Run(string path)
    {
        Check(luaL_loadfilex(State, Encoding.UTF8.GetBytes(path + "\0"), IntPtr.Zero));
        Check(lua_pcallk(State, 0, 0, 0, IntPtr.Zero, IntPtr.Zero));
    }

    public int Call(string function, Action<Lua> arguments, int count, bool result)
    {
        lua_getglobal(State, function);
        if (arguments != null) arguments(this);
        Check(lua_pcallk(State, count, result ? 1 : 0, 0, IntPtr.Zero, IntPtr.Zero));
        int number = result ? Int(-1) : 0;
        lua_settop(State, 0);
        return number;
    }

    public void Dispose() { lua_close(State); }
}
