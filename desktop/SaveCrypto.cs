using System;
using System.Runtime.InteropServices;
using System.Security;
using System.Security.Cryptography;
using System.Text;

internal static class SaveCrypto
{
    private const uint RawSmbios = 0x52534d42; // 'RSMB'
    private const int HeaderLength = 8;
    private const int MaxFirmwareBytes = 1024*1024;
    private const int UuidOffset = 8;
    private const int UuidLength = 16;
    private static readonly byte[] BindingDomain = Encoding.ASCII.GetBytes("Variable Gravity Grand Theft Drone Windows save binding v1\0");
    private static readonly Lazy<string> DeviceBinding = new Lazy<string>(ReadDeviceBinding);

    [DllImport("kernel32.dll")]
    private static extern uint GetSystemFirmwareTable(uint provider, uint tableId, [Out] byte[] buffer, uint size);

    private static string Hex(byte[] bytes)
    {
        return BitConverter.ToString(bytes).Replace("-", "").ToLowerInvariant();
    }

    public static string Entropy()
    {
        var bytes = new byte[32];
        try
        {
            using (var random = RandomNumberGenerator.Create()) random.GetBytes(bytes);
            return Hex(bytes);
        }
        catch (CryptographicException) { return null; }
        catch (PlatformNotSupportedException) { return null; }
        catch (SecurityException) { return null; }
        finally { Array.Clear(bytes, 0, bytes.Length); }
    }

    public static string Binding()
    {
        return DeviceBinding.Value;
    }

    private static string ReadDeviceBinding()
    {
        byte[] firmware = null;
        try
        {
            uint size = GetSystemFirmwareTable(RawSmbios, 0, null, 0);
            if (size < HeaderLength || size > MaxFirmwareBytes) return null;
            firmware = new byte[size];
            if (GetSystemFirmwareTable(RawSmbios, 0, firmware, size) != size) return null;
            return BindingFromFirmware(firmware);
        }
        catch (DllNotFoundException) { return null; }
        catch (EntryPointNotFoundException) { return null; }
        catch (CryptographicException) { return null; }
        catch (SecurityException) { return null; }
        finally { if (firmware != null) Array.Clear(firmware, 0, firmware.Length); }
    }

    internal static string BindingFromFirmware(byte[] firmware)
    {
        // Win32 RawSMBIOSData wraps the DMTF structure stream in an eight-byte header.
        if (firmware == null || firmware.Length < HeaderLength || firmware[1] < 2 ||
            firmware[1] == 2 && firmware[2] == 0) return null;
        uint tableLength = BitConverter.ToUInt32(firmware, 4);
        if (tableLength > firmware.Length-HeaderLength) return null;
        int end = HeaderLength+(int)tableLength;
        int offset = HeaderLength;
        while (offset+4 <= end)
        {
            byte type = firmware[offset];
            if (type == 127) break;
            int length = firmware[offset+1];
            int next = offset+length;
            if (length < 4 || next > end) return null;
            while (next+1 < end && (firmware[next] != 0 || firmware[next+1] != 0)) next++;
            if (next+1 >= end) return null;
            if (type == 1)
            {
                if (length < UuidOffset+UuidLength) return null;
                int uuid = offset+UuidOffset;
                bool repeated = true;
                for (int i = 1; i < UuidLength; i++) repeated &= firmware[uuid+i] == firmware[uuid];
                if (repeated) return null; // Includes the all-zero and all-FF absent UUID values.

                byte[] input = new byte[BindingDomain.Length+UuidLength];
                try
                {
                    Buffer.BlockCopy(BindingDomain, 0, input, 0, BindingDomain.Length);
                    Buffer.BlockCopy(firmware, uuid, input, BindingDomain.Length, UuidLength);
                    using (var sha = SHA256.Create()) return Hex(sha.ComputeHash(input));
                }
                finally { Array.Clear(input, 0, input.Length); }
            }
            offset = next+2;
        }
        return null;
    }
}
