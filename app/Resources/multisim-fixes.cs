// Multisim 14.2 for Mac: corrects what goes wrong with Multisim's windows in Wine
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
    const uint WM_CTLCOLORDLG = 0x136, WM_PRINT = 0x317;
    const int PRF_NONCLIENT = 2, PRF_CLIENT = 4;
    const uint RDW_VALIDATE = 0x08, RDW_NOCHILDREN = 0x40;
    const uint GW_HWNDNEXT = 2, GW_CHILD = 5;
    const int COLOR_BTNFACE = 15, RGN_OR = 2, NULLREGION = 1;
    const uint OBJ_MEMDC = 10;

    // Both are called from outside .NET, which does not count as using them.
    static readonly HookProc hookProc = OnHook;
    static readonly WindowProc dialogProc = OnDialogMessage;

    static readonly Dictionary<IntPtr, IntPtr> dialogs = new Dictionary<IntPtr, IntPtr>(); // window, its own procedure
    static IntPtr hook, menuShadows, menuAnimation;
    static bool ready;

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
        foreach (KeyValuePair<IntPtr, IntPtr> dialog in new Dictionary<IntPtr, IntPtr>(dialogs))
            SetWindowLong(dialog.Key, GWL_WNDPROC, dialog.Value);
    }

    static IntPtr OnHook(int code, IntPtr window, IntPtr data)
    {
        if (code == HCBT_CREATEWND)
        {
            KeepMenusPlain();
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

    [DllImport("kernel32")] static extern uint GetCurrentThreadId();
    [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string name);
    [DllImport("kernel32", CharSet = CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr library, string name);
    [DllImport("user32")] static extern IntPtr SetWindowsHookEx(int kind, HookProc hook, IntPtr library, uint thread);
    [DllImport("user32")] static extern bool UnhookWindowsHookEx(IntPtr hook);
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
