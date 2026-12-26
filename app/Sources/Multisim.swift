// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.

import AppKit

/// The installed Multisim: where it is, and how to start it.
@MainActor
final class Multisim {
    /// The home folder. MULTISIM_HOME can point to another one, to test the setup
    /// without touching a working installation.
    static let home = ProcessInfo.processInfo.environment["MULTISIM_HOME"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.homeDirectoryForCurrentUser
    private static let prefix = home.appendingPathComponent(".multisim142")
    private static let program = prefix.appendingPathComponent(
        "drive_c/Program Files (x86)/National Instruments/Circuit Design Suite 14.2/multisim.exe")
    static let log = home.appendingPathComponent("Library/Logs/Multisim 14.2 for Mac.log")
    /// What Wine prints while Multisim runs: errors, and where a crash happened.
    static let runLog = home.appendingPathComponent("Library/Logs/Multisim 14.2 while running.log")
    /// Where in Multisim the last crash happened. Wine writes it, see setup.sh.
    static let crashLog = prefix.appendingPathComponent("drive_c/windows/temp/crash.txt")

    /// There are two kinds of the same Wine. The arm64 one needs macOS 27. Before
    /// that it is the x86_64 one, which runs with Apple's Rosetta. setup.sh chooses
    /// the same way. MULTISIM_WINE is there to test the other one.
    nonisolated static let usesRosetta = ProcessInfo.processInfo.environment["MULTISIM_WINE"].map { $0 == "x86_64" } ?? (macOS < 27)
    nonisolated private static let macOS = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    /// In GB, while it installs. The same numbers are in setup.sh.
    static var neededSpace: Int { isComplete ? 8 : usesRosetta ? 18 : 16 }
    static var hasRosetta: Bool {
        FileManager.default.fileExists(atPath: "/Library/Apple/usr/libexec/oah/libRosettaRuntime")
    }

    /// This app keeps its own copy of Wine and uses no other: Multisim would hang at
    /// the start. When macOS is updated, the x86_64 one stays in use on macOS 27.
    /// macOS 28 has no Rosetta for it any more, so there the app offers to install the
    /// arm64 one.
    private static var wine: URL? {
        var apps: [String] = []
        if !usesRosetta { apps.append("MetalSharp-Wine.app") }
        if macOS < 28 { apps.append("MetalSharp-Wine-x86_64.app") }
        return apps.map { home.appendingPathComponent(".multisim-wine/\($0)/Contents/MacOS/wine") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private static func isX86(_ wine: URL) -> Bool { wine.path.contains("/MetalSharp-Wine-x86_64.app/") }
    static var wineKind: String { wine.map { isX86($0) ? "x86_64, with Rosetta" : "arm64" } ?? "none" }

    /// Multisim itself, even if the Wine to run it is missing.
    static var isComplete: Bool {
        FileManager.default.fileExists(atPath: program.path)
            && !FileManager.default.fileExists(atPath: prefix.appendingPathComponent(".setup-unfinished").path)
    }

    /// The mark says that setup.sh was stopped while it put another Wine in place.
    static var isInstalled: Bool {
        isComplete && wine != nil && !FileManager.default.fileExists(atPath: prefix.appendingPathComponent(".wine-changed").path)
    }

    /// Whether there is anything to uninstall, even from an installation that was
    /// stopped halfway.
    static var hasFiles: Bool {
        [".multisim142", ".multisim-wine", "Library/Caches/multisim-14.2-mac"].contains {
            FileManager.default.fileExists(atPath: home.appendingPathComponent($0).path)
        }
    }

    static var hasCompilers: Bool {
        ["HC51/9.60/bin/c51.exe", "PICC/9.82/bin/picc.exe"].allSatisfy {
            FileManager.default.fileExists(atPath: prefix.appendingPathComponent(
                "drive_c/Program Files (x86)/HI-TECH Software/" + $0).path)
        }
    }

    /// Corrects what Wine gets wrong about Multisim's windows, and speeds up circuits.
    /// setup.sh makes it from multisim-fixes.cs, and puts that next to it.
    private static let fixes = program.deletingLastPathComponent().appendingPathComponent("MultisimFixes.dll")
    static var hasFixes: Bool { FileManager.default.fileExists(atPath: fixes.path) }

    private var process: Process?
    private var preparation: Process?
    var isRunning: Bool { process?.isRunning ?? false }

    /// Adds the fixes first if an earlier version of this app installed Multisim.
    /// It also works without them, so it starts in any case.
    func prepare(then start: @escaping @MainActor () -> Void) {
        guard let source = Bundle.main.path(forResource: "multisim-fixes", ofType: "cs"),
              let script = Bundle.main.path(forResource: "setup", ofType: "sh"),
              !Self.hasFixes || !FileManager.default.contentsEqual(atPath: source, andPath: Self.fixes.deletingPathExtension().path + ".cs")
        else { return start() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script, "fixes"]
        process.environment = ProcessInfo.processInfo.environment.merging(["HOME": Self.home.path]) { $1 }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in DispatchQueue.main.async { MainActor.assumeIsolated { start() } } }
        preparation = process
        do { try process.run() } catch { start() }
    }

    /// `ended` is told whether Multisim ended because of an error.
    func start(opening files: [URL], ended: @escaping @MainActor (_ crashed: Bool) -> Void) throws {
        let log = Self.openRunLog()
        Self.note("Multisim starts", in: log)
        try? FileManager.default.removeItem(at: Self.readyFile)
        let isX86 = Self.wine.map(Self.isX86) ?? false
        process = try Self.run(files, log: log) { process in
            // 9 and 15: Force Quit, or the Mac shuts down. The x86_64 Wine only says 1.
            let killed = process.terminationReason == .uncaughtSignal
                ? [9, 15].contains(process.terminationStatus) : isX86 && process.terminationStatus == 1
            let crashed = process.terminationStatus != 0 && !killed
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    Self.note("Multisim ended, \(process.terminationReason == .exit ? "exit code" : "signal") \(process.terminationStatus)", in: log)
                    ended(crashed)
                }
            }
        }
        keepShort(log)
    }

    /// For when Multisim is still starting: there is nothing to save yet.
    func stop() {
        if preparation?.isRunning == true { preparation?.terminate() }
        guard let process, process.isRunning else { return }
        process.terminate()
        // With the x86_64 Wine that was only the program that waits for Multisim.
        guard let wine = Self.wine, Self.isX86(wine) else { return }
        let end = Process()
        end.executableURL = wine.deletingLastPathComponent().appendingPathComponent("wineserver")
        end.arguments = ["-k"]
        end.environment = ["HOME": Self.home.path, "WINEPREFIX": Self.prefix.path]
        try? end.run()
    }

    /// Written by the fixes when Multisim's main window appears.
    private static let readyFile = prefix.appendingPathComponent("drive_c/windows/temp/multisim-ready")

    /// Before that, another start would not hand its files over but open a second
    /// Multisim.
    var takesFiles: Bool { !Self.hasFixes || FileManager.default.fileExists(atPath: Self.readyFile.path) }

    /// Opens more files. Multisim is already running, so this start only hands
    /// them over.
    func open(_ files: [URL]) {
        _ = try? Self.run(files, log: Self.openRunLog())
    }

    private static func run(_ files: [URL], log: FileHandle, ended: (@Sendable (Process) -> Void)? = nil) throws -> Process {
        guard let wine else { throw CocoaError(.fileNoSuchFile) }
        let process = Process()
        process.executableURL = wine
        process.arguments = [program.path] + files.map(windowsPath)
        process.currentDirectoryURL = program.deletingLastPathComponent()
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = home.path
        environment["WINEPREFIX"] = prefix.path
        environment["WINEDEBUG"] = "fixme-all" // errors only
        // Wine's driver for game controllers also opens some mice and keyboards. macOS
        // would then ask whether Multisim may receive keystrokes. It needs neither.
        environment["WINEDLLOVERRIDES"] = "winebus.sys=d"
        // Multisim calculates with x87 instructions. FEX rounds those to 64 bits
        // in 32-bit programs unless it is told not to.
        environment["FEX_X87REDUCEDPRECISION"] = "0"
        environment["LC_ALL"] = "en_US.UTF-8"
        // Gives the x86_64 Wine its name in the Dock and a quick start, see wine-fixes.c.
        let library = home.appendingPathComponent(".multisim-wine/wine-fixes.dylib")
        if isX86(wine), FileManager.default.fileExists(atPath: library.path) {
            environment["DYLD_INSERT_LIBRARIES"] = library.path
        }
        if hasFixes {
            environment["APPDOMAIN_MANAGER_ASM"] = "MultisimFixes, Version=0.0.0.0, Culture=neutral, PublicKeyToken=null"
            environment["APPDOMAIN_MANAGER_TYPE"] = "MultisimFixes"
        }
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = log
        process.standardError = log
        process.terminationHandler = ended
        try process.run()
        return process
    }

    // MARK: The log

    /// The same way setup.sh writes it.
    static func time(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return format.string(from: date)
    }

    /// Adds to the log of earlier runs, so that the run that went wrong is still
    /// in it after Multisim was opened again.
    private static func openRunLog() -> FileHandle {
        try? FileManager.default.createDirectory(at: runLog.deletingLastPathComponent(), withIntermediateDirectories: true)
        let file = Darwin.open(runLog.path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0o600)
        guard file >= 0 else { return .nullDevice }
        let log = FileHandle(fileDescriptor: file, closeOnDealloc: true)
        empty(log, over: 1_000_000)
        return log
    }

    private static func note(_ text: String, in log: FileHandle) {
        try? log.write(contentsOf: Data("\(time(Date()))  \(text)\n".utf8))
    }

    private static func empty(_ log: FileHandle, over limit: UInt64) {
        guard let size = try? log.seekToEnd(), size > limit else { return }
        try? log.truncate(atOffset: 0)
        note("the log was too long and starts again here", in: log)
    }

    /// An error that repeats all the time must not fill the disk.
    private func keepShort(_ log: FileHandle) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
            guard let self, self.isRunning else { return }
            Self.empty(log, over: 20_000_000)
            self.keepShort(log)
        }
    }

    func bringToFront() { app?.activate() }

    /// Whether Multisim shows a window yet. Looking at the windows on the screen
    /// would miss it while another app is in full screen.
    var hasWindow: Bool { app != nil }

    /// Wine makes a program a regular app with its first window. The arm64 Wine runs
    /// Multisim as the program that was started. The x86_64 one starts another
    /// program for it, so look for the first one with windows that runs in this Wine.
    private var app: NSRunningApplication? {
        guard let process, process.isRunning, let wine = Self.wine else { return nil }
        if !Self.isX86(wine) {
            return NSRunningApplication(processIdentifier: process.processIdentifier).flatMap { $0.activationPolicy == .regular ? $0 : nil }
        }
        let folder = wine.deletingLastPathComponent().deletingLastPathComponent().resolvingSymlinksInPath().path + "/"
        return NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.executableURL?.resolvingSymlinksInPath().path.hasPrefix(folder) == true }
            .min { ($0.launchDate ?? .distantFuture) < ($1.launchDate ?? .distantFuture) }
    }

    /// Wine shows the whole Mac as drive Z.
    private static func windowsPath(_ file: URL) -> String {
        "Z:" + file.path.replacingOccurrences(of: "/", with: "\\")
    }
}
