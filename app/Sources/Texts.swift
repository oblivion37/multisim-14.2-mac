// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.

import Foundation

/// Every text the app shows.
enum Texts {
    static let name = "Multisim 14.2"
    static let subtitle = "Unofficial installer for Mac"

    // Welcome
    static let welcome = "This installs NI Multisim 14.2 Education Edition with everything it needs, including the 8051 and PIC microcontrollers."
    @MainActor static var facts: [(symbol: String, text: String)] {[
        ("arrow.down.circle", Multisim.usesRosetta
            ? "Downloads about 2.8 GB from NI, Microsoft, GitHub, WineHQ and the Internet Archive."
            : "Downloads about 2.7 GB from NI, Microsoft, GitHub and the Internet Archive."),
        ("internaldrive", "Needs \(Multisim.neededSpace) GB of free space while it installs."),
        ("clock", "Takes about \(Multisim.usesRosetta ? "10 to 20" : "10") minutes after the download. You can keep using your Mac."),
        ("key", "Multisim needs a licence from NI. Without one, NI offers a 7-day evaluation."),
    ]}

    // Welcome, when Multisim is there but the Wine for it is not
    static let repair = "Multisim is installed, but the part that runs Windows programs on a Mac is missing or does not work with this version of macOS. This installs it again."
    static let repairFacts: [(symbol: String, text: String)] = [
        ("arrow.down.circle", "Downloads about 1.6 GB from GitHub and needs 8 GB of free space."),
        ("checkmark.circle", "Multisim, your circuits, settings and licence stay."),
    ]
    static let compilers = "Also install the C compilers for 8051 and PIC (HI-TECH)"
    static let accept = "I accept the licence terms of the software being installed:"
    static let acceptHiTech = "HI-TECH (on NI's disc)"
    static let install = "Install"
    static let quit = "Quit"
    static let cancel = "Cancel"

    // Progress
    static func stage(_ stage: Stage) -> String {
        switch stage {
        case .check: return "Checking your Mac"
        case .download: return "Downloading"
        case .wine: return "Preparing Windows support"
        case .dotnet: return "Installing Microsoft .NET"
        case .multisim: return "Installing Multisim"
        case .database: return "Setting up the component database"
        case .compilers: return "Installing the C compilers"
        case .finish: return "Finishing"
        }
    }
    static func downloaded(_ done: Int64, _ total: Int64) -> String {
        let style = ByteCountFormatter()
        style.countStyle = .file
        let done = style.string(fromByteCount: done), total = style.string(fromByteCount: total)
        return "\(done) of \(total)"
    }
    static func timeLeft(_ seconds: Double) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        return "about \(minutes) min left"
    }
    static func packages(_ done: Int, _ total: Int) -> String {
        "Package \(done) of \(total)"
    }
    static let rosetta = "Installing Apple's Rosetta, which runs Intel programs."
    static let dotnetHint = Multisim.usesRosetta ? "This step can take 10 minutes." : "This is the longest step, about 4 minutes."
    static let startedOver = "It got stuck, so the app started this part again. "
        + (Multisim.usesRosetta ? "This can take 10 minutes." : "This takes about 4 minutes.")
    static let stopTitle = "Stop the installation?"
    static let stopText = "What has been downloaded so far is kept, so you can continue later."
    static let stop = "Stop"
    static let keepGoing = "Continue Installing"

    // Problems
    static let problem = "The installation did not finish"
    static let tryAgain = "Try Again"
    @MainActor static func explanation(_ code: String) -> String {
        switch code {
        case "chip":
            return "This Mac has an Intel processor. Multisim 14.2 for Mac needs Apple silicon (M1 or later)."
        case "macos":
            return "Your version of macOS is too old. Update to macOS 15 or later in System Settings > General > Software Update."
        case "rosetta":
            return "Apple's Rosetta could not be installed. Multisim needs it on macOS 15 and 26. Check your internet connection and try again. If a school or company manages this Mac, ask them to allow Rosetta."
        case "space":
            return "There is not enough free space. Free up at least \(Multisim.neededSpace) GB and try again."
        case "disk":
            return "A file could not be saved. Check that there is enough free space, then try again."
        case "network":
            return "The download stopped. Check your internet connection and try again. It continues where it stopped."
        case "damaged":
            return "A downloaded file is not the one that was expected, so it was not used. Try again. If it happens every time, click Create Report and report it on GitHub."
        case "remove":
            return "Some files could not be deleted. Quit Multisim and try again."
        default:
            return "Something went wrong in the step “\(code)”. Try again. If it happens every time, click Create Report and report it on GitHub."
        }
    }

    // Reporting a problem
    static let createReport = "Create Report"
    static let reportIntro = """
    Multisim 14.2 for Mac, problem report

    This file is only about Multisim. Your name, the name of your Mac and the names
    of your files were taken out. It can mention parts of your circuits. Please read
    it before you send it.
    """
    static let reportReady = "The report is ready"
    static let reportReadyText = "Finder shows it now. It is only about Multisim and leaves out your name and your files. Issues on GitHub are public, so read it before you send it.\n\nTo report the problem, open a new issue and drag the file into it."
    static let openGitHub = "Open GitHub"
    static let done = "Done"
    static let ok = "OK"
    static let issues = URL(string: "https://github.com/oblivion37/multisim-14.2-mac/issues/new/choose")!

    // Ready
    static let ready = "Multisim 14.2 is ready"
    static let firstSteps: [(symbol: String, text: String)] = [
        ("folder", "macOS will ask for access to your Documents and Desktop. Click Allow, or Multisim cannot open and save files there."),
        ("network", "If macOS asks about devices on your local network, you can click Don't Allow. Only a network licence needs it."),
        ("key", "In NI's licence window choose Activate if you have a licence, or Evaluate and then No for the 7-day evaluation."),
        ("cpu", "For 8051 and PIC circuits, set TMAX to 0.001 and TSTEP to 1e-5 in Simulate > Analyses and simulation > Interactive Simulation."),
    ]
    static let compilersFailed = "The C compilers were not installed. Assembly works. To try again, hold the Option key while you open this app."
    static let open = "Open Multisim"

    // Starting
    static let starting = "Starting Multisim…"
    static let startingHint = Multisim.usesRosetta
        ? "This takes 15 to 30 seconds, the first time a minute or more."
        : "This takes 10 to 20 seconds, the first time up to a minute."
    static let closedTitle = "Multisim closed right after starting"
    static let crashedTitle = "Multisim closed because of an error"
    static let crashedText = "What you did not save is lost. If it happens again, click Create Report and report it on GitHub."
    static let closedText = "Try to open it again. If that does not help, hold the Option key while you open this app to uninstall it, then install it again."

    // Outside the Applications folder
    static let moveTitle = "Move Multisim 14.2 to Applications first"
    static let moveText = "Drag the app to the Applications folder, then open it from there."
    static let showApplications = "Show Applications"

    // Managing
    static let installed = "Multisim 14.2 is installed"
    static let manageText = "You see this window because the Option key was held down.\n\nIf something goes wrong in Multisim, click Create Report. It makes one text file about Multisim that you can add to an issue on GitHub. Your name and your files are not in it.\n\nUninstall removes Multisim, everything it installed and this app. Your circuits in the Documents folder stay."
    static let unfinished = "Multisim 14.2 is not completely installed"
    static let unfinishedText = "You see this window because the Option key was held down.\n\nTo finish the installation, quit and open the app again without the Option key. What has been downloaded so far is still there.\n\nUninstall removes everything that was downloaded and installed, and this app. Your circuits in the Documents folder stay."
    static let addCompilers = "Add C Compilers"
    static let stillOpen = "Close Multisim first"
    static let stillOpenText = "Save your circuits, close Multisim and try again."
    static let uninstall = "Uninstall…"
    static let uninstallTitle = "Uninstall Multisim 14.2?"
    static let uninstallText = "Your circuits in the Documents folder stay. Anything you saved on drive C is deleted. This cannot be undone."
    static let uninstallButton = "Uninstall"
    static let uninstalling = "Uninstalling…"
    static let removed = "Multisim 14.2 was uninstalled"
    static let removedText = "Everything it installed was deleted, and the app is in the Trash. Your circuits in the Documents folder are still there."
    static let removedByHandText = "Everything it installed was deleted. To finish, move this app to the Trash. Your circuits in the Documents folder are still there."

    // Menu
    static let about = "About Multisim 14.2 for Mac"
    static let credits = "Unofficial. Not made or endorsed by NI.\nBased on NI-Multisim-14-for-Linux-and-MacOS.\n\nThis is free software. You may share and change it under the GNU GPL v3 or later. There is no warranty.\n"
    static let readLicence = "Read the licence"
    static let edit = "Edit"
    static let copy = "Copy"
}
