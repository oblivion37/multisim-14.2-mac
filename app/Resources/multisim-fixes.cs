// Multisim 14.2 for Mac: corrects what goes wrong with Multisim in Wine
//
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.
//
// setup.sh compiles this into Multisim's folder. Multisim uses .NET, and .NET
// loads a class like this one at the start if two environment variables name it.
// The app sets them. NI's own files are not changed.

using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Policy;
using System.Text;

public sealed class MultisimFixes : AppDomainManager
{
    const int WH_CBT = 5, HCBT_CREATEWND = 3, HCBT_ACTIVATE = 5;
    const int GWL_WNDPROC = -4, GWL_ID = -12, GWL_STYLE = -16, WS_CHILD = 0x40000000;
    const uint WM_PAINT = 0x0F, WM_ERASEBKGND = 0x14, WM_NCDESTROY = 0x82, WM_NCCALCSIZE = 0x83;
    const uint WM_CTLCOLORDLG = 0x136, WM_PRINT = 0x317, WM_IDLEUPDATECMDUI = 0x363;
    const int PRF_NONCLIENT = 2, PRF_CLIENT = 4;
    const uint RDW_VALIDATE = 0x08, RDW_NOCHILDREN = 0x40;
    const uint GW_HWNDNEXT = 2, GW_CHILD = 5;
    const int COLOR_BTNFACE = 15, RGN_OR = 2, NULLREGION = 1;
    const uint OBJ_MEMDC = 10, PAGE_READWRITE = 4;

    // These are called from outside .NET, which does not count as using them.
    static readonly HookProc hookProc = OnHook;
    static readonly WindowProc dialogProc = OnDialogMessage;
    static readonly UpdateProc updateProc = OnUpdate;
    static readonly IdleProc idleProc = OnIdle;
    static readonly TimerProc wakeProc = OnWake;
    static readonly CommandProc commandProc = OnCommand;

    static readonly Dictionary<IntPtr, IntPtr> dialogs = new Dictionary<IntPtr, IntPtr>(); // window, its own procedure
    static IntPtr hook, menuShadows, menuAnimation;
    static bool ready;

    static UpdateProc updateAll; // these three are MFC's and NI's own
    static IdleProc idle;
    static CommandProc send;
    static readonly Dictionary<IntPtr, IntPtr> replaced = new Dictionary<IntPtr, IntPtr>(); // place, what was there
    static readonly Dictionary<IntPtr, int> nextUpdate = new Dictionary<IntPtr, int>(); // window, not before
    static bool circuitRan, mathReplaced, toleranceSet;
    static int circuitTime;
    static IntPtr wake;

    public override void InitializeNewDomain(AppDomainSetup setup)
    {
        try { Start(); }
        catch (Exception error) { Console.Error.WriteLine("multisim-fixes: " + error); }
    }

    // A new domain would look for this file in a folder of its own. .NET's class
    // does nothing and is always there.
    public override AppDomain CreateDomain(string name, Evidence evidence, AppDomainSetup setup)
    {
        setup = setup ?? new AppDomainSetup();
        setup.AppDomainManagerAssembly = typeof(AppDomainManager).Assembly.FullName;
        setup.AppDomainManagerType = typeof(AppDomainManager).FullName;
        return base.CreateDomain(name, evidence, setup);
    }

    static void Start()
    {
        // Programs that Multisim starts get its environment, but do not have this file.
        Environment.SetEnvironmentVariable("APPDOMAIN_MANAGER_ASM", null);
        Environment.SetEnvironmentVariable("APPDOMAIN_MANAGER_TYPE", null);
        hook = SetWindowsHookEx(WH_CBT, hookProc, IntPtr.Zero, GetCurrentThreadId());
        AppDomain.CurrentDomain.ProcessExit += delegate { Stop(); };
    }

    // No window may call this class any more when .NET has shut down.
    static void Stop()
    {
        UnhookWindowsHookEx(hook);
        foreach (KeyValuePair<IntPtr, IntPtr> place in replaced) Write(place.Key, place.Value);
        if (wake != IntPtr.Zero) KillTimer(IntPtr.Zero, wake);
        foreach (KeyValuePair<IntPtr, IntPtr> dialog in new Dictionary<IntPtr, IntPtr>(dialogs))
            SetWindowLong(dialog.Key, GWL_WNDPROC, dialog.Value);
    }

    static IntPtr OnHook(int code, IntPtr window, IntPtr data)
    {
        if (code == HCBT_CREATEWND)
        {
            KeepMenusPlain();
            LimitUpdates();
            UseFastMath();
            KeepLedsFromFreezing();
            if (ClassOf(window) == "#32770") // a dialog
                dialogs[window] = SetWindowLong(window, GWL_WNDPROC, Marshal.GetFunctionPointerForDelegate(dialogProc));
        }
        else if (code == HCBT_ACTIVATE && !ready && ClassOf(window) == "Multisim14.2")
        {
            ready = true;
            SayReady();
        }
        return CallNextHookEx(hook, code, window, data);
    }

    static string ClassOf(IntPtr window)
    {
        StringBuilder name = new StringBuilder(16);
        GetClassName(window, name, name.Capacity);
        return name.ToString();
    }

    // Multisim only takes further circuits once its main window is there, which is
    // after the licence window. The app waits for this file before it sends any.
    static void SayReady()
    {
        try { File.WriteAllText(@"C:\windows\temp\multisim-ready", ""); }
        catch (Exception error) { Console.Error.WriteLine("multisim-fixes: " + error); }
    }

    static IntPtr OnDialogMessage(IntPtr window, uint message, IntPtr w, IntPtr l)
    {
        IntPtr own;
        if (!dialogs.TryGetValue(window, out own)) return DefWindowProc(window, message, w, l);
        switch (message)
        {
            case WM_NCCALCSIZE:
                RemoveFalseMenu(window);
                break;
            case WM_PAINT:
                KeepFrames(window);
                break;
            case WM_ERASEBKGND:
                FillBackground(window, w);
                break;
            case WM_PRINT:
                if (((int)l & (PRF_NONCLIENT | PRF_CLIENT)) != (PRF_NONCLIENT | PRF_CLIENT)) break;
                POINT origin = MoveInsideFrame(window, w);
                IntPtr result = CallWindowProc(own, window, message, w, l);
                SetViewportOrgEx(w, origin.X, origin.Y, IntPtr.Zero);
                return result;
            case WM_NCDESTROY:
                dialogs.Remove(window);
                SetWindowLong(window, GWL_WNDPROC, own);
                break;
        }
        return CallWindowProc(own, window, message, w, l);
    }

    // A circuit that slows down or stands still. While it runs, Multisim updates all of its
    // buttons and windows as soon as 20 ms have passed since the last update began, and once
    // more for every new time in the status bar. In Wine an update means hundreds of questions
    // to another process. If that takes longer than 20 ms, the next one is due at once and
    // nothing is left for the circuit. A few updates a second are enough.
    static void LimitUpdates()
    {
        IntPtr tools = GetModuleHandle("SHARUTIL.dll");
        if (updateAll != null || tools == IntPtr.Zero) return;
        IntPtr update = PlaceOf(tools, "mfc140u.dll", "13106"); // CWnd::SendMessageToDescendants
        IntPtr atIdle = PlaceOf(GetModuleHandle(null), "mfc140u.dll", "10433"); // CWinApp::OnIdle
        if (update == IntPtr.Zero || atIdle == IntPtr.Zero) return;
        updateAll = (UpdateProc)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(update), typeof(UpdateProc));
        idle = (IdleProc)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(atIdle), typeof(IdleProc));
        Replace(update, Marshal.GetFunctionPointerForDelegate(updateProc));
        Replace(atIdle, Marshal.GetFunctionPointerForDelegate(idleProc));
    }

    // Analog circuits that crawl, above all with Rosetta. The equations of diodes and
    // transistors are full of pow, exp and log. Wine's versions of these use old processor
    // instructions that Rosetta has to imitate, which takes about ten times as long as
    // Microsoft's versions. .NET brought those along, so the circuit engine gets them.
    static void UseFastMath()
    {
        IntPtr engine = GetModuleHandle("SPICEIFS.dll"), fast = GetModuleHandle("ucrtbase_clr0400.dll");
        if (mathReplaced || engine == IntPtr.Zero || fast == IntPtr.Zero) return;
        mathReplaced = true;
        foreach (KeyValuePair<string, IntPtr> place in PlacesOf(engine, "api-ms-win-crt-math-l1-1-0.dll"))
        {
            IntPtr address = GetProcAddress(fast, place.Key);
            if (address != IntPtr.Zero) Replace(place.Value, address);
        }
    }

    // A circuit that freezes for a minute or two when a switch is flipped while all LEDs are
    // off. Rounding errors make the currents of eight equal LEDs jump by two trillionths of
    // an ampere together. The engine wants to be exact to one, tries in vain and takes ever
    // smaller steps. Multisim has a setting for this, ABSTOL, and NI's manual says that many
    // circuits do not need the default of 1e-12. So this raises it when a circuit without a
    // value of its own is run interactively.
    static void KeepLedsFromFreezing()
    {
        IntPtr sender = GetModuleHandle("SpiceifsSch.dll");
        if (send != null || sender == IntPtr.Zero) return;
        IntPtr place = PlaceOf(sender, "SPICEIFS.dll", "?ExecuteShellCmd@CXSpiceSimInterface@xspiceif@@QAEHPB_W@Z");
        if (place == IntPtr.Zero) return;
        send = (CommandProc)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(place), typeof(CommandProc));
        Replace(place, Marshal.GetFunctionPointerForDelegate(commandProc));
    }

    // Multisim talks to the engine in text. For every run it sends "set reset-options", then the
    // circuit's settings one by one, and then the analysis. An interactive one follows the
    // clock ("throttle") or has no end, which is 1e30 seconds.
    static int OnCommand(IntPtr engine, IntPtr command)
    {
        string text = Marshal.PtrToStringUni(command) ?? "";
        if (text == "set reset-options") toleranceSet = false;
        else if (text.StartsWith("set abstol ")) toleranceSet = true;
        else if (!toleranceSet && text.StartsWith("tran ") && (text.EndsWith(" throttle") || text.Contains(" 1000000000000000019884624838656 ")))
        {
            IntPtr tolerance = Marshal.StringToHGlobalUni("set abstol = 1e-10");
            send(engine, tolerance);
            Marshal.FreeHGlobal(tolerance);
        }
        return send(engine, command);
    }

    // A program file has a table with a place for every function that it uses from another file.
    // The functions have names, only those of MFC have numbers.
    static IEnumerable<KeyValuePair<string, IntPtr>> PlacesOf(IntPtr file, string library)
    {
        int entry = Marshal.ReadInt32(file, Marshal.ReadInt32(file, 0x3C) + 0x80);
        for (int name; (name = Marshal.ReadInt32(file, entry + 12)) != 0; entry += 20)
        {
            if (!library.Equals(Marshal.PtrToStringAnsi(file + name), StringComparison.OrdinalIgnoreCase)) continue;
            int functions = Marshal.ReadInt32(file, entry), places = Marshal.ReadInt32(file, entry + 16);
            for (int at = 0, function; (function = Marshal.ReadInt32(file, functions + at)) != 0; at += 4)
                yield return new KeyValuePair<string, IntPtr>(
                    function < 0 ? (function & 0xFFFF).ToString() : Marshal.PtrToStringAnsi(file + function + 2), file + places + at);
        }
    }

    static IntPtr PlaceOf(IntPtr file, string library, string function)
    {
        foreach (KeyValuePair<string, IntPtr> place in PlacesOf(file, library))
            if (place.Key == function) return place.Value;
        return IntPtr.Zero;
    }

    static void Replace(IntPtr place, IntPtr address)
    {
        replaced[place] = Marshal.ReadIntPtr(place);
        Write(place, address);
    }

    static void Write(IntPtr place, IntPtr address)
    {
        uint before;
        if (!VirtualProtect(place, (IntPtr)IntPtr.Size, PAGE_READWRITE, out before)) return;
        Marshal.WriteIntPtr(place, address);
        VirtualProtect(place, (IntPtr)IntPtr.Size, before, out before);
    }

    static void OnUpdate(IntPtr window, uint message, IntPtr w, IntPtr l, int deep, int known)
    {
        int next;
        if (message == WM_IDLEUPDATECMDUI) // SHARUTIL.dll only sends this one while a circuit runs
        {
            circuitRan = true;
            circuitTime = Environment.TickCount;
            if (nextUpdate.TryGetValue(window, out next) && next - circuitTime > 0) return;
        }
        updateAll(window, message, w, l, deep, known);
        if (message != WM_IDLEUPDATECMDUI) return;
        int end = Environment.TickCount;
        nextUpdate[window] = end + Math.Max(200, 5 * (end - circuitTime));
        circuitTime = end;
    }

    // Multisim calls this itself for every new time in the status bar. The update above shows
    // it as well. The timer is for the end of the circuit: with it, the next idle time comes
    // even if nobody touches the mouse.
    static int OnIdle(IntPtr app, int count)
    {
        if (!circuitRan || Environment.TickCount - circuitTime > 300) return idle(app, count);
        if (wake == IntPtr.Zero) wake = SetTimer(IntPtr.Zero, IntPtr.Zero, 300, wakeProc);
        return 0;
    }

    static void OnWake(IntPtr window, uint message, IntPtr id, uint time)
    {
        KillTimer(IntPtr.Zero, id);
        wake = IntPtr.Zero;
    }

    // Black edges, and a black flash when a menu opens: a menu's shadow and its
    // fading in are mixed with what is behind the menu, and Wine sees only black
    // there. Multisim turns both on again when it loads its settings, so this is
    // done before every new window.
    static void KeepMenusPlain()
    {
        if (menuShadows == IntPtr.Zero || menuAnimation == IntPtr.Zero)
        {
            IntPtr library = GetModuleHandle("BCGControlBar.dll");
            if (library == IntPtr.Zero) return;
            menuShadows = GetProcAddress(library, "?m_bMenuShadows@CBCGMenuBar@@1HA");
            menuAnimation = GetProcAddress(library, "?m_AnimationType@CBCGPopupMenu@@1W4ANIMATION_TYPE@1@A");
            if (menuShadows == IntPtr.Zero || menuAnimation == IntPtr.Zero) return;
        }
        Marshal.WriteInt32(menuShadows, 0);
        Marshal.WriteInt32(menuAnimation, 0);
    }

    // The choice of a gate (A, B, C, D) was missing for chips that have several:
    // Multisim gives that dialog a number. Windows ignores it, but Wine takes it
    // for a menu and makes room for a menu bar. Real menus have larger numbers.
    static void RemoveFalseMenu(IntPtr window)
    {
        if (((int)GetWindowLong(window, GWL_STYLE) & WS_CHILD) != 0) return;
        uint menu = (uint)GetWindowLong(window, GWL_ID);
        if (menu != 0 && menu <= 0xFFFF) SetWindowLong(window, GWL_ID, IntPtr.Zero);
    }

    // Multisim's dialogs draw themselves into a picture first, as large as the
    // window with its frame, and then copy that to the screen. Three things go
    // wrong in Wine.

    // Black strips on the right and at the bottom: Wine only fills a part that is
    // as large as the inside of the window.
    static void FillBackground(IntPtr window, IntPtr dc)
    {
        RECT all;
        if (GetObjectType(dc) != OBJ_MEMDC || GetClipBox(dc, out all) <= NULLREGION) return;
        IntPtr brush = SendMessage(window, WM_CTLCOLORDLG, dc, window);
        FillRect(dc, ref all, brush != IntPtr.Zero ? brush : GetSysColorBrush(COLOR_BTNFACE));
    }

    // Buttons shown twice and text out of place: Wine draws the contents into the
    // corner of the picture, as if there were no frame.
    static POINT MoveInsideFrame(IntPtr window, IntPtr dc)
    {
        RECT frame;
        POINT inside = new POINT(), old;
        GetWindowRect(window, out frame);
        ClientToScreen(window, ref inside);
        OffsetViewportOrgEx(dc, inside.X - frame.Left, inside.Y - frame.Top, out old);
        return old;
    }

    // Lists without a frame or scroll bar: the picture covers them. Windows draws
    // them again afterwards, Wine does not, so leave these places out.
    static void KeepFrames(IntPtr window)
    {
        POINT origin = new POINT();
        IntPtr places = IntPtr.Zero;
        ClientToScreen(window, ref origin);
        for (IntPtr child = GetWindow(window, GW_CHILD); child != IntPtr.Zero; child = GetWindow(child, GW_HWNDNEXT))
        {
            RECT outside, inside;
            if (!IsWindowVisible(child) || !GetWindowRect(child, out outside) || !GetClientRect(child, out inside)) continue;
            if (outside.Right - outside.Left == inside.Right && outside.Bottom - outside.Top == inside.Bottom) continue;
            IntPtr place = CreateRectRgn(outside.Left - origin.X, outside.Top - origin.Y, outside.Right - origin.X, outside.Bottom - origin.Y);
            if (places == IntPtr.Zero)
            {
                places = place;
                continue;
            }
            CombineRgn(places, places, place, RGN_OR);
            DeleteObject(place);
        }
        if (places == IntPtr.Zero) return;
        RedrawWindow(window, IntPtr.Zero, places, RDW_VALIDATE | RDW_NOCHILDREN);
        DeleteObject(places);
    }

    [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    delegate IntPtr HookProc(int code, IntPtr w, IntPtr l);
    delegate IntPtr WindowProc(IntPtr window, uint message, IntPtr w, IntPtr l);
    delegate void UpdateProc(IntPtr window, uint message, IntPtr w, IntPtr l, int deep, int known);
    [UnmanagedFunctionPointer(CallingConvention.ThisCall)] delegate int IdleProc(IntPtr app, int count);
    [UnmanagedFunctionPointer(CallingConvention.ThisCall)] delegate int CommandProc(IntPtr engine, IntPtr command);
    delegate void TimerProc(IntPtr window, uint message, IntPtr id, uint time);

    [DllImport("kernel32")] static extern uint GetCurrentThreadId();
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string name);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr library, string name);
    [DllImport("kernel32")] static extern bool VirtualProtect(IntPtr place, IntPtr size, uint protection, out uint before);
    [DllImport("user32")] static extern IntPtr SetWindowsHookEx(int kind, HookProc hook, IntPtr library, uint thread);
    [DllImport("user32")] static extern bool UnhookWindowsHookEx(IntPtr hook);
    [DllImport("user32")] static extern IntPtr SetTimer(IntPtr window, IntPtr id, uint after, TimerProc call);
    [DllImport("user32")] static extern bool KillTimer(IntPtr window, IntPtr id);
    [DllImport("user32")] static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr w, IntPtr l);
    [DllImport("user32", EntryPoint = "GetWindowLongW")] static extern IntPtr GetWindowLong(IntPtr window, int index);
    [DllImport("user32", EntryPoint = "SetWindowLongW")] static extern IntPtr SetWindowLong(IntPtr window, int index, IntPtr value);
    [DllImport("user32", EntryPoint = "CallWindowProcW")] static extern IntPtr CallWindowProc(IntPtr proc, IntPtr window, uint message, IntPtr w, IntPtr l);
    [DllImport("user32", EntryPoint = "DefWindowProcW")] static extern IntPtr DefWindowProc(IntPtr window, uint message, IntPtr w, IntPtr l);
    [DllImport("user32", EntryPoint = "SendMessageW")] static extern IntPtr SendMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr window, StringBuilder name, int size);
    [DllImport("user32")] static extern IntPtr GetWindow(IntPtr window, uint which);
    [DllImport("user32")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32")] static extern bool GetWindowRect(IntPtr window, out RECT rect);
    [DllImport("user32")] static extern bool GetClientRect(IntPtr window, out RECT rect);
    [DllImport("user32")] static extern bool ClientToScreen(IntPtr window, ref POINT point);
    [DllImport("user32")] static extern bool RedrawWindow(IntPtr window, IntPtr rect, IntPtr region, uint flags);
    [DllImport("user32")] static extern int FillRect(IntPtr dc, ref RECT rect, IntPtr brush);
    [DllImport("user32")] static extern IntPtr GetSysColorBrush(int color);
    [DllImport("gdi32")] static extern uint GetObjectType(IntPtr thing);
    [DllImport("gdi32")] static extern int GetClipBox(IntPtr dc, out RECT rect);
    [DllImport("gdi32")] static extern bool OffsetViewportOrgEx(IntPtr dc, int x, int y, out POINT old);
    [DllImport("gdi32")] static extern bool SetViewportOrgEx(IntPtr dc, int x, int y, IntPtr old);
    [DllImport("gdi32")] static extern IntPtr CreateRectRgn(int left, int top, int right, int bottom);
    [DllImport("gdi32")] static extern int CombineRgn(IntPtr to, IntPtr a, IntPtr b, int how);
    [DllImport("gdi32")] static extern bool DeleteObject(IntPtr thing);
}
