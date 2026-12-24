// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.
//
// One app for everything: it installs Multisim the first time it is opened, and
// starts Multisim every time after that.

import AppKit
import SwiftUI

@main
enum Main {
    @MainActor static func main() {
        let delegate = AppDelegate()
        NSApplication.shared.delegate = delegate
        withExtendedLifetime(delegate) { NSApplication.shared.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let multisim = Multisim()
    private var setup: Setup?
    private var window: NSWindow?
    private var filesToOpen: [URL] = []
    private var didLaunch = false
    private var multisimAppeared = false

    // MARK: Starting

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        didLaunch = true
        if !isInApplications {
            askToMove()
        } else if !Multisim.isInstalled {
            showSetup(page: .welcome)
        } else if NSEvent.modifierFlags.contains(.option) {
            showSetup(page: .manage)
        } else {
            startMultisim()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let files = urls.filter(\.isFileURL)
        if multisim.isRunning {
            multisim.open(files)
        } else {
            filesToOpen += files
            // Files that come with the launch arrive before it has finished.
            if didLaunch, setup == nil, Multisim.isInstalled { startMultisim() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if multisim.isRunning { multisim.bringToFront() } else { window?.makeKeyAndOrderFront(nil) }
        return false
    }

    /// Opened straight from the disk image or the Downloads folder, macOS runs
    /// an app from a hidden read-only copy.
    private var isInApplications: Bool {
        let folder = Bundle.main.bundleURL.deletingLastPathComponent().standardizedFileURL.path
        return ["/Applications", Multisim.home.standardizedFileURL.path + "/Applications"].contains { folder == $0 || folder.hasPrefix($0 + "/") }
    }

    private func askToMove() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = Texts.moveTitle
        alert.informativeText = Texts.moveText
        alert.addButton(withTitle: Texts.showApplications)
        alert.addButton(withTitle: Texts.quit)
        if alert.runModal() == .alertFirstButtonReturn {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
        }
        NSApp.terminate(nil)
    }

    // MARK: Multisim

    private func startMultisim() {
        window?.close()
        setup = nil
        let starting = makeWindow(StartingView(), closable: false)
        do {
            try multisim.start(opening: filesToOpen) { [weak self] in self?.multisimEnded() }
        } catch {
            starting.close()
            showSetup(page: .welcome)
            return
        }
        filesToOpen = []
        waitForWindow(since: Date(), starting: starting)
    }

    /// Keeps the "starting" window up until Multisim shows its own. Then Wine has
    /// Multisim's icon in the Dock, so this app gives up its own.
    private func waitForWindow(since start: Date, starting: NSWindow) {
        guard multisim.isRunning else { return }
        guard multisim.hasWindow || Date().timeIntervalSince(start) > 180 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.waitForWindow(since: start, starting: starting)
            }
            return
        }
        starting.close()
        multisimAppeared = true
        NSApp.setActivationPolicy(.accessory)
        multisim.bringToFront()
    }

    private func multisimEnded() {
        if !multisimAppeared {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate()
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = Texts.closedTitle
            alert.informativeText = Texts.closedText
            alert.runModal()
        }
        NSApp.terminate(nil)
    }

    // MARK: Setup

    private func showSetup(page: Page) {
        let setup = Setup(page: page)
        self.setup = setup
        window = makeWindow(SetupView(
            setup: setup,
            openMultisim: { [weak self] in self?.startMultisim() },
            requestStop: { [weak self] in self?.confirmStop() },
            requestUninstall: { [weak self] in self?.confirmUninstall() }), closable: true)
    }

    @discardableResult
    private func confirmStop() -> Bool {
        guard let setup, setup.isWorking else { return true }
        let alert = NSAlert()
        alert.messageText = Texts.stopTitle
        alert.informativeText = Texts.stopText
        alert.addButton(withTitle: Texts.keepGoing)
        alert.addButton(withTitle: Texts.stop)
        guard alert.runModal() == .alertSecondButtonReturn else { return false }
        setup.stop()
        return true
    }

    private func confirmUninstall() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = Texts.uninstallTitle
        alert.informativeText = Texts.uninstallText
        alert.addButton(withTitle: Texts.cancel)
        alert.addButton(withTitle: Texts.uninstallButton).hasDestructiveAction = true
        if alert.runModal() == .alertSecondButtonReturn { setup?.uninstall() }
    }

    // MARK: Windows, menu, quitting

    private func makeWindow<Content: View>(_ content: Content, closable: Bool) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = Texts.name
        window.styleMask = closable ? [.titled, .closable, .miniaturizable] : [.titled]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
        return window
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard sender === window else { return true }
        NSApp.terminate(nil)
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let setup, setup.isWorking else { return .terminateNow }
        guard confirmStop() else { return .terminateCancel }
        // Let setup.sh stop its downloads and Wine first.
        waitForSetup(since: Date())
        return .terminateLater
    }

    private func waitForSetup(since start: Date) {
        if setup?.isWorking != true || Date().timeIntervalSince(start) > 15 {
            NSApp.reply(toApplicationShouldTerminate: true)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.waitForSetup(since: start) }
        }
    }

    private func makeMenu() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: Texts.about, action: #selector(showAbout), keyEquivalent: "").target = self
        app.addItem(.separator())
        app.addItem(withTitle: Texts.quit, action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let edit = NSMenu(title: Texts.edit)
        edit.addItem(withTitle: Texts.copy, action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        let menu = NSMenu()
        for submenu in [app, edit] {
            let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
            item.submenu = submenu
            menu.addItem(item)
        }
        return menu
    }

    /// The GPL asks for a copyright notice, "no warranty" and the way to the
    /// licence here. The copyright line comes from Info.plist.
    @objc private func showAbout() {
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        let credits = NSMutableAttributedString(string: Texts.credits)
        credits.append(NSAttributedString(string: Texts.readLicence, attributes: [
            .link: URL(string: "https://www.gnu.org/licenses/gpl-3.0.html")!,
        ]))
        credits.addAttributes([
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: style,
        ], range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }
}
