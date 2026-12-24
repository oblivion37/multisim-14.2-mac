// Installs a HI-TECH C compiler without anyone having to click through its setup.
//
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.
//
// The setup programs have no silent mode. This one starts a setup, accepts the
// licence (the person already did, in the app), picks the free Lite mode where
// there is a choice, and presses Next until the setup is done.
//
// usage: hitech.exe C:\path\to\setup.exe
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

class HiTech
{
    delegate bool Visitor(IntPtr window, IntPtr data);
    [DllImport("user32")] static extern bool EnumChildWindows(IntPtr parent, Visitor visitor, IntPtr data);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string windowClass, string title);
    [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr window, StringBuilder text, int size);
    [DllImport("user32")] static extern int GetDlgCtrlID(IntPtr window);
    [DllImport("user32")] static extern bool IsWindowEnabled(IntPtr window);
    [DllImport("user32")] static extern bool IsWindowVisible(IntPtr window);
    [DllImport("user32")] static extern bool PostMessage(IntPtr window, uint message, IntPtr w, IntPtr l);

    const uint Click = 0xF5;
    const int NextButton = 101;

    static IntPtr Find(IntPtr parent, int id, string text)
    {
        IntPtr found = IntPtr.Zero;
        EnumChildWindows(parent, (window, data) =>
        {
            // The controls of earlier pages stay, hidden.
            if (GetDlgCtrlID(window) != id || !IsWindowVisible(window)) return true;
            var title = new StringBuilder(200);
            GetWindowText(window, title, title.Capacity);
            if (title.ToString().Replace("&", "").IndexOf(text, StringComparison.OrdinalIgnoreCase) < 0) return true;
            found = window;
            return false;
        }, IntPtr.Zero);
        return found;
    }

    static int Main(string[] arguments)
    {
        if (arguments.Length != 1 || !File.Exists(arguments[0])) return 2;
        var start = new ProcessStartInfo(arguments[0]) { WorkingDirectory = Path.GetDirectoryName(arguments[0]), UseShellExecute = false };
        using (Process setup = Process.Start(start))
        {
            var limit = Stopwatch.StartNew();
            while (limit.Elapsed < TimeSpan.FromMinutes(4))
            {
                if (setup.WaitForExit(500)) return setup.ExitCode;
                IntPtr window = FindWindow("HI-TECH Installer", null);
                if (window == IntPtr.Zero) continue;
                IntPtr next = Find(window, NextButton, "");
                if (next == IntPtr.Zero) continue;
                if (!IsWindowEnabled(next))
                {
                    IntPtr choice = Find(window, 304, "Lite mode");
                    if (choice == IntPtr.Zero) choice = Find(window, 302, "accept the terms");
                    if (choice != IntPtr.Zero) PostMessage(choice, Click, IntPtr.Zero, IntPtr.Zero);
                }
                else PostMessage(next, Click, IntPtr.Zero, IntPtr.Zero);
            }
            setup.Kill();
            return 1;
        }
    }
}
