// Win32 launch boundary for the Windows Sandbox client. Never switch desktops.
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Text;

public sealed class PrivateTestDesktop : IDisposable
{
    private readonly string name = "PrivateTest_" + Guid.NewGuid().ToString("N");
    private IntPtr handle;
    private IntPtr launcher;

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    private struct Startup
    {
        public int size;
        public string reserved, desktop, title;
        public int x, y, width, height, cols, rows, color, flags;
        public short show, length;
        public IntPtr extra, stdin, stdout, stderr;
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct ProcessInfo { public IntPtr process, thread; public uint pid, tid; }
    private delegate bool Visit(IntPtr hwnd, IntPtr data);

    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr CreateDesktopW(string desktop, IntPtr device, IntPtr mode,
        uint flags, uint access, IntPtr attributes);
    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool GetUserObjectInformationW(IntPtr obj, int index, out int result, int size, out int used);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool CreateProcessW(string path, StringBuilder command, IntPtr processSecurity,
        IntPtr threadSecurity, bool inherit, uint flags, IntPtr environment, string directory,
        ref Startup startup, out ProcessInfo info);
    [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr obj);
    [DllImport("kernel32.dll")] private static extern uint WaitForSingleObject(IntPtr obj, uint timeout);
    [DllImport("user32.dll")] private static extern bool CloseDesktop(IntPtr desktop);
    [DllImport("user32.dll")] private static extern bool EnumDesktopWindows(IntPtr desktop, Visit visit, IntPtr data);
    [DllImport("user32.dll")] private static extern bool EnumWindows(Visit visit, IntPtr data);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);

    public PrivateTestDesktop()
    {
        const uint read = 1, createWindow = 2, enumerate = 64, write = 128;
        handle = CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, read | createWindow | enumerate | write, IntPtr.Zero);
        if (handle == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error());
    }

    public void CheckIsolation()
    {
        int input, used;
        if (handle == IntPtr.Zero || !GetUserObjectInformationW(handle, 6, out input, 4, out used) ||
            input != 0 || used != 4)
            throw new InvalidOperationException("The test desktop must be inactive.");
    }

    public void LaunchSandbox(string config)
    {
        CheckIsolation();
        if (launcher != IntPtr.Zero) throw new InvalidOperationException("Already launched.");
        string path = System.IO.Path.Combine(Environment.SystemDirectory, "WindowsSandbox.exe");
        var args = new StringBuilder("\"" + path + "\" \"" + config + "\"");
        var start = new Startup { size = Marshal.SizeOf(typeof(Startup)), desktop = "WinSta0\\" + name };
        ProcessInfo process;
        if (!CreateProcessW(path, args, IntPtr.Zero, IntPtr.Zero, false, 0, IntPtr.Zero,
                            Environment.SystemDirectory, ref start, out process))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        CloseHandle(process.thread);
        launcher = process.process;
    }

    public int WindowCount(uint pid, bool onTestDesktop)
    {
        int count = 0;
        Visit match = delegate(IntPtr window, IntPtr data) {
            uint owner;
            GetWindowThreadProcessId(window, out owner);
            if (owner == pid && IsWindowVisible(window)) count++;
            return true;
        };
        // During launch an empty desktop can return false. Keep waiting for
        // positive proof of a private window before authorizing the guest.
        if (onTestDesktop) return EnumDesktopWindows(handle, match, IntPtr.Zero) ? count : 0;
        if (!EnumWindows(match, IntPtr.Zero))
            throw new InvalidOperationException("Could not verify client window placement.");
        return count;
    }

    public void Dispose()
    {
        bool exited = true;
        if (launcher != IntPtr.Zero)
        {
            exited = WaitForSingleObject(launcher, 5000) == 0;
            CloseHandle(launcher);
            launcher = IntPtr.Zero;
        }
        if (handle != IntPtr.Zero && !CloseDesktop(handle))
            throw new InvalidOperationException("Private desktop handle did not close.");
        handle = IntPtr.Zero;
        if (!exited) throw new InvalidOperationException("Launcher exit unverified. Check the Sandbox inventory.");
    }
}
