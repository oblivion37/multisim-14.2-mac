// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.

import AppKit
import SystemConfiguration

/// One text file to send along with a problem: this Mac, what the installation
/// logged, and the errors Wine printed while Multisim ran. Nothing else is read,
/// and names are taken out, because people will put it on a public page.
@MainActor
enum Report {
    /// In a folder of its own, so that Finder shows this file and no other logs.
    static let file = Multisim.home.appendingPathComponent("Library/Logs/Multisim 14.2 report/Multisim 14.2 report.txt")

    /// Writes it, shows it in Finder and says how to send it.
    static func create() {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text().write(to: file, atomically: true, encoding: .utf8)
        } catch {
            NSAlert(error: error).runModal()
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([file])
        let alert = NSAlert()
        alert.messageText = Texts.reportReady
        alert.informativeText = Texts.reportReadyText
        alert.addButton(withTitle: Texts.openGitHub)
        alert.addButton(withTitle: Texts.done)
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(Texts.issues) }
    }

    static func text() -> String {
        let info = Bundle.main.infoDictionary ?? [:]
        let free = (try? Multisim.home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
            .volumeAvailableCapacityForImportantUsage ?? 0
        let facts = [
            ("Made", Multisim.time(Date())),
            ("App", "\(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))"),
            ("macOS", ProcessInfo.processInfo.operatingSystemVersionString),
            ("Mac", "\(system("hw.model")), \(system("machdep.cpu.brand_string")), \(ProcessInfo.processInfo.physicalMemory >> 30) GB memory"),
            ("Free space", "\(free / 1_000_000_000) GB"),
            ("Multisim", Multisim.isComplete ? "installed" : "not installed"),
            ("Wine", Multisim.wineKind),
            ("C compilers", Multisim.hasCompilers ? "installed" : "not installed"),
            ("Fixes", Multisim.hasFixes ? "installed" : "not installed"),
        ]
        return """
        \(Texts.reportIntro)

        \(facts.map { ($0.0 + ":").padding(toLength: 13, withPad: " ", startingAt: 0) + $0.1 }.joined(separator: "\n"))


        ==== While Multisim was running ====

        \(withoutNames(end(of: Multisim.runLog)))


        ==== Last crash\(changed(Multisim.crashLog)) ====

        \(withoutNames(end(of: Multisim.crashLog)))


        ==== Installation ====

        \(withoutNames(end(of: Multisim.log)))

        """
    }

    private static func changed(_ file: URL) -> String {
        guard let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return "" }
        return ", " + Multisim.time(date)
    }

    /// The last part of a log. It can be long, and the end is what counts.
    private static func end(of log: URL) -> String {
        guard let file = try? FileHandle(forReadingFrom: log) else { return "(nothing logged)" }
        defer { try? file.close() }
        let limit: UInt64 = 400_000
        let size = (try? file.seekToEnd()) ?? 0
        try? file.seek(toOffset: size > limit ? size - limit : 0)
        let text = String(decoding: (try? file.readToEnd()) ?? Data(), as: UTF8.self)
        return size > limit ? "(only the end)\n" + text : text
    }

    // MARK: Taking names out

    /// Takes out the names of the user and the Mac, and of files outside the
    /// folders that Multisim, Wine and the setup use themselves. Wine writes paths
    /// in both the Mac and the Windows way, sometimes with every backslash doubled.
    /// A path without quotes may contain spaces, so the rest of its line goes too.
    static func withoutNames(_ text: String) -> String {
        let personal = "Documents|Desktop|Downloads|Movies|Music|Pictures|Videos|Mobile Documents|CloudStorage|Volumes"
        let known = "Library|AppData|Temp|\\.multisim142|\\.multisim-wine|\\.config"
        var text = text.replacingOccurrences(of: "\r\n", with: "\n")
        for (pattern, replacement) in [
            ("(?<!/System)([\\\\/](?:\(personal))[\\\\/]+)[^\"\\r\\n]+", "$1(file)"),
            ("([\\\\/]Users[\\\\/]++[^\\\\/\"\\r\\n]++[\\\\/]++)(?!(?:\(known)|\(personal))[\\\\/])[^\"\\r\\n]+", "$1(file)"),
            ("[^\\\\/\"\\r\\n]+(\\.(?:(?:ms|mp)[0-9]{1,2}|ewb))\\b", "(file)$1"),
            ("[\\w.+-]+@[\\w-]+(?:\\.[\\w-]+)+", "(mail address)"),
            ("/var/folders/[^/\\s]+/[^/\\s]+", "/var/folders/(user)"),
        ] {
            text = text.replacingOccurrences(of: pattern, with: replacement, options: [.regularExpression, .caseInsensitive])
        }
        for (name, replacement) in names {
            // Not inside a longer word: "al" must not change "installed".
            let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: name) + "(?![\\p{L}\\p{N}])"
            text = text.replacingOccurrences(of: pattern, with: replacement, options: [.regularExpression, .caseInsensitive])
        }
        return text
    }

    /// What to take out, longest first, so that a full name goes before its parts.
    private static let names: [(String, String)] = {
        let user = NSUserName(), person = NSFullUserName()
        var found = [user: "(user)", person: "(user)"]
        for part in person.split(whereSeparator: { !$0.isLetter }) where part.count > 2 { found[String(part)] = "(user)" }
        let macs = [SCDynamicStoreCopyComputerName(nil, nil) as String?, SCDynamicStoreCopyLocalHostName(nil) as String?, hostName]
        for mac in macs.compactMap({ $0 }) where mac.count > 3 && mac != "localhost" {
            found[mac] = "(this Mac)"
            // Windows cuts a computer's name to 15 characters.
            found[String(mac.prefix(15))] = "(this Mac)"
        }
        return found.filter { !$0.key.isEmpty }.sorted { $0.key.count > $1.key.count }.map { ($0.key, $0.value) }
    }()

    private static var hostName: String? {
        var name = [CChar](repeating: 0, count: 256)
        guard gethostname(&name, name.count - 1) == 0 else { return nil }
        return String(cString: name).split(separator: ".").first.map(String.init)
    }

    private static func system(_ key: String) -> String {
        var size = 0
        guard sysctlbyname(key, nil, &size, nil, 0) == 0, size > 0 else { return "?" }
        var value = [CChar](repeating: 0, count: size)
        guard sysctlbyname(key, &value, &size, nil, 0) == 0 else { return "?" }
        return String(cString: value)
    }
}
