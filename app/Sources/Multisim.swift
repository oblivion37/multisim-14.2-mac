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

    /// This app keeps its own copy of Wine. One in Applications comes from
    /// installing with a script instead.
    private static var wine: URL? {
        [home.appendingPathComponent(".multisim-wine/MetalSharp-Wine.app"),
         URL(fileURLWithPath: "/Applications/MetalSharp-Wine.app")]
            .map { $0.appendingPathComponent("Contents/MacOS/wine") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    static var isInstalled: Bool {
        let files = FileManager.default
        return files.fileExists(atPath: program.path)
            && !files.fileExists(atPath: prefix.appendingPathComponent(".setup-unfinished").path)
            && wine != nil
    }

    static var hasCompilers: Bool {
        ["HC51/9.60/bin/c51.exe", "PICC/9.82/bin/picc.exe"].allSatisfy {
            FileManager.default.fileExists(atPath: prefix.appendingPathComponent(
                "drive_c/Program Files (x86)/HI-TECH Software/" + $0).path)
        }
    }

    private var process: Process?
    var isRunning: Bool { process?.isRunning ?? false }

    func start(opening files: [URL], ended: @escaping @MainActor () -> Void) throws {
        guard let wine = Self.wine else { throw CocoaError(.fileNoSuchFile) }
        let process = Process()
        process.executableURL = wine
        process.arguments = [Self.program.path] + files.map(Self.windowsPath)
        process.currentDirectoryURL = Self.program.deletingLastPathComponent()
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = Self.home.path
        environment["WINEPREFIX"] = Self.prefix.path
        environment["WINEDEBUG"] = "-all"
        // Multisim calculates with x87 instructions. FEX rounds those to 64 bits
        // in 32-bit programs unless it is told not to.
        environment["FEX_X87REDUCEDPRECISION"] = "0"
        environment["LC_ALL"] = "en_US.UTF-8"
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { ended() } }
        }
        try process.run()
        self.process = process
    }

    /// Opens more files. Multisim is already running, so this start only hands
    /// them over.
    func open(_ files: [URL]) {
        try? Multisim().start(opening: files) {}
    }

    func bringToFront() {
        guard let process else { return }
        NSRunningApplication(processIdentifier: process.processIdentifier)?.activate()
    }

    /// Whether Multisim shows a window yet.
    var hasWindow: Bool {
        guard let process,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return windows.contains { window in
            guard (window[kCGWindowOwnerPID as String] as? pid_t) == process.processIdentifier,
                  let bounds = window[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
            return (bounds["Width"] ?? 0) > 200 && (bounds["Height"] ?? 0) > 100
        }
    }

    /// Wine shows the whole Mac as drive Z.
    private static func windowsPath(_ file: URL) -> String {
        "Z:" + file.path.replacingOccurrences(of: "/", with: "\\")
    }
}
