// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.

import AppKit
import SwiftUI

/// The steps of setup.sh, in order.
enum Stage: String, CaseIterable {
    case check, download, wine, dotnet, multisim, database, compilers, finish
}

enum Page: Equatable {
    case welcome, working, failed(String), ready, manage, uninstalling, removed
}

/// Runs setup.sh and turns what it reports into something the window can show.
@MainActor
final class Setup: ObservableObject {
    @Published var page: Page
    @Published var stage: Stage = .check
    @Published var fraction: Double?
    @Published var detail = ""
    @Published var accepted = false
    @Published var withCompilers = true
    @Published var compilersFailed = false
    @Published var appIsInTrash = false
    private var startedOver = false

    private var process: Process?
    private var activity: NSObjectProtocol?
    private var lineBuffer = Data()
    private var outcome: Page?
    private var isStopping = false
    private var speed: (bytes: Int64, time: Date)?
    private var averageSpeed = 0.0

    /// Multisim is there and only the Wine for it is not, so setup.sh leaves the
    /// rest alone.
    let isRepair: Bool
    let needsRosetta = Multisim.usesRosetta && !Multisim.hasRosetta

    init(page: Page) {
        self.page = page
        isRepair = page == .welcome && Multisim.isComplete
    }

    var isWorking: Bool { process != nil }

    func install() {
        run(["install"] + (withCompilers ? [] : ["--no-compilers"]), page: .working, success: .ready)
    }

    func installCompilers() {
        run(["compilers"], page: .working, success: .ready)
    }

    func uninstall() {
        run(["uninstall"], page: .uninstalling, success: .removed)
    }

    func stop() {
        // setup.sh stops its downloads and Wine itself when it is told to end.
        isStopping = true
        process?.terminate()
    }

    private func run(_ arguments: [String], page: Page, success: Page) {
        guard process == nil, let script = Bundle.main.url(forResource: "setup", withExtension: "sh") else { return }
        self.page = page
        stage = .check
        fraction = nil
        detail = ""
        outcome = nil
        isStopping = false
        compilersFailed = false
        startedOver = false
        speed = nil
        averageSpeed = 0
        lineBuffer = Data()

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path] + arguments
        var environment = ProcessInfo.processInfo.environment
        environment["HOME"] = Multisim.home.path
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil }
            DispatchQueue.main.async { MainActor.assumeIsolated { self.receive(data, success: success) } }
        }
        process.terminationHandler = { _ in
            // Give the last lines of output a moment to arrive first.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { MainActor.assumeIsolated { self.ended() } }
        }
        do {
            try process.run()
            self.process = process
            activity = ProcessInfo.processInfo.beginActivity(
                options: [.userInitiated, .idleSystemSleepDisabled], reason: "Installing Multisim")
        } catch {
            self.page = .failed("start")
        }
    }

    private func ended() {
        process = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        if let outcome {
            // The last thing to go is this app.
            if outcome == .removed { appIsInTrash = (try? FileManager.default.trashItem(at: Bundle.main.bundleURL, resultingItemURL: nil)) != nil }
            page = outcome
        } else if isStopping {
            page = Multisim.isInstalled ? .manage : .welcome
        } else {
            // It ended without a word, which it never should.
            page = .failed(page == .uninstalling ? "remove" : stage.rawValue)
        }
        if page != .welcome, !NSApp.isActive { NSApp.requestUserAttention(.informationalRequest) }
    }

    private func receive(_ data: Data, success: Page) {
        lineBuffer.append(data)
        while let end = lineBuffer.firstIndex(of: 0x0A) {
            let line = String(decoding: lineBuffer[lineBuffer.startIndex..<end], as: UTF8.self)
            lineBuffer.removeSubrange(lineBuffer.startIndex...end)
            handle(line.split(separator: " ").map(String.init), success: success)
        }
    }

    private func handle(_ words: [String], success: Page) {
        switch words.first {
        case "@@stage" where words.count == 2:
            guard let next = Stage(rawValue: words[1]) else { return }
            stage = next
            fraction = nil
            detail = next == .dotnet ? (startedOver ? Texts.startedOver : Texts.dotnetHint) : ""
        case "@@bytes" where words.count == 3:
            guard let done = Int64(words[1]), let total = Int64(words[2]), total > 0 else { return }
            fraction = min(1, Double(done) / Double(total))
            detail = Texts.downloaded(done, total)
            if let left = secondsLeft(done, total) { detail += " · " + Texts.timeLeft(left) }
        case "@@count" where words.count == 3:
            guard let done = Int(words[1]), let total = Int(words[2]), total > 0 else { return }
            fraction = min(1, Double(done) / Double(total))
            detail = Texts.packages(min(done + 1, total), total)
        case "@@rosetta":
            detail = Texts.rosetta
        case "@@again":
            startedOver = true
        case "@@no-compilers":
            compilersFailed = true
        case "@@fail" where words.count == 2:
            outcome = .failed(words[1])
        case "@@done":
            outcome = success
        default:
            break
        }
    }

    /// An estimate from a smoothed download speed, once there is enough to go by.
    private func secondsLeft(_ done: Int64, _ total: Int64) -> Double? {
        let now = Date()
        guard let last = speed else { speed = (done, now); return nil }
        let elapsed = now.timeIntervalSince(last.time)
        if elapsed >= 3 {
            let current = Double(done - last.bytes) / elapsed
            averageSpeed = averageSpeed == 0 ? current : averageSpeed * 0.8 + current * 0.2
            speed = (done, now)
        }
        return averageSpeed > 1000 && done < total ? Double(total - done) / averageSpeed : nil
    }
}
