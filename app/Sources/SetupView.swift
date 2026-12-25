// Multisim 14.2 for Mac
// Copyright (C) 2026  the Multisim 14.2 for Mac contributors
// GNU General Public License, version 3 or later. See the LICENSE file.

import SwiftUI

struct SetupView: View {
    @ObservedObject var setup: Setup
    let openMultisim: () -> Void
    let requestStop: () -> Void
    let requestCompilers: () -> Void
    let requestUninstall: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Divider()
            buttons
                .padding(.horizontal, 28)
                .padding(.vertical, 16)
        }
        .frame(width: 600, height: 540)
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Texts.name).font(.title.bold())
                Text(Texts.subtitle).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 18)
    }

    @ViewBuilder private var content: some View {
        switch setup.page {
        case .welcome: welcome
        case .working: working
        case .failed(let code): message("exclamationmark.triangle.fill", .orange, Texts.problem, Texts.explanation(code))
        case .ready: ready
        case .manage where Multisim.isInstalled: message("checkmark.circle.fill", .green, Texts.installed, Texts.manageText)
        case .manage: message("exclamationmark.triangle.fill", .orange, Texts.unfinished, Texts.unfinishedText)
        case .uninstalling:
            VStack(alignment: .leading, spacing: 16) {
                Text(Texts.uninstalling).font(.title2.bold())
                ProgressView().progressViewStyle(.linear)
            }
        case .removed: message("checkmark.circle.fill", .green, Texts.removed, setup.appIsInTrash ? Texts.removedText : Texts.removedByHandText)
        }
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(setup.isRepair ? Texts.repair : Texts.welcome).font(.title3)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(setup.isRepair ? Texts.repairFacts : Texts.facts, id: \.text) { row($0.symbol, $0.text) }
            }
            Spacer(minLength: 0)
            if !setup.isRepair { Toggle(Texts.compilers, isOn: $setup.withCompilers) }
            if !setup.isRepair || setup.needsRosetta {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(Texts.accept, isOn: $setup.accepted)
                    HStack(spacing: 14) {
                        if !setup.isRepair {
                            Link("NI Multisim", destination: URL(string: "https://www.ni.com/en/about-ni/legal/software-license-agreement.html")!)
                            Link("Microsoft .NET", destination: URL(string: "https://dotnet.microsoft.com/en-us/dotnet_library_license.htm")!)
                        }
                        if setup.needsRosetta { Link("Apple Rosetta", destination: URL(string: "https://www.apple.com/legal/sla/")!) }
                        if !setup.isRepair, setup.withCompilers { Text(Texts.acceptHiTech).foregroundStyle(.secondary) }
                    }
                    .padding(.leading, 20)
                }
            }
        }
    }

    private var working: some View {
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text(Texts.stage(setup.stage)).font(.title2.bold())
                if let fraction = setup.fraction {
                    ProgressView(value: fraction)
                } else {
                    ProgressView().progressViewStyle(.linear)
                }
                Text(setup.detail.isEmpty ? " " : setup.detail)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 9) {
                ForEach(stages, id: \.self) { stage in
                    let state = position(of: stage)
                    HStack(spacing: 10) {
                        Image(systemName: state < 0 ? "checkmark.circle.fill" : state == 0 ? "arrow.right.circle.fill" : "circle")
                            .foregroundStyle(state < 0 ? AnyShapeStyle(.green) : state == 0 ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                            .accessibilityHidden(true)
                        Text(Texts.stage(stage)).foregroundStyle(state > 0 ? .secondary : .primary)
                    }
                }
            }
        }
    }

    private var stages: [Stage] {
        if setup.isRepair { return [.check, .download, .wine] }
        return Stage.allCases.filter { $0 != .compilers || setup.withCompilers }
    }

    /// Below zero: done. Zero: now. Above zero: still to come.
    private func position(of stage: Stage) -> Int {
        let all = Stage.allCases
        return all.firstIndex(of: stage)! - all.firstIndex(of: setup.stage)!
    }

    private var ready: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label { Text(Texts.ready) } icon: { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                .font(.title2.bold())
            VStack(alignment: .leading, spacing: 14) {
                if setup.compilersFailed { row("exclamationmark.triangle", Texts.compilersFailed) }
                ForEach(Texts.firstSteps, id: \.text) { row($0.symbol, $0.text) }
            }
        }
    }

    private func message(_ symbol: String, _ color: Color, _ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label { Text(title) } icon: { Image(systemName: symbol).foregroundStyle(color) }
                .font(.title2.bold())
            Text(text).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .foregroundStyle(.tint)
                .frame(width: 22)
                .accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var buttons: some View {
        HStack {
            switch setup.page {
            case .welcome:
                // Only after an attempt that was stopped or went wrong.
                if FileManager.default.fileExists(atPath: Multisim.log.path) {
                    Button(Texts.createReport) { Report.create() }
                }
                Spacer()
                Button(Texts.quit) { NSApp.terminate(nil) }
                Button(Texts.install) { setup.install() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!setup.accepted && (!setup.isRepair || setup.needsRosetta))
            case .working:
                Spacer()
                Button(Texts.cancel, action: requestStop).keyboardShortcut(.cancelAction)
            case .failed(let code):
                Button(Texts.createReport) { Report.create() }
                Spacer()
                Button(Texts.quit) { NSApp.terminate(nil) }
                if code == "compilers" {
                    Button(Texts.tryAgain) { setup.installCompilers() }.keyboardShortcut(.defaultAction)
                } else if code == "remove" {
                    Button(Texts.tryAgain) { setup.uninstall() }.keyboardShortcut(.defaultAction)
                } else if code != "chip" && code != "macos" {
                    Button(Texts.tryAgain) { setup.install() }.keyboardShortcut(.defaultAction)
                }
            case .ready:
                Spacer()
                Button(Texts.open, action: openMultisim).keyboardShortcut(.defaultAction)
            case .manage:
                Button(Texts.uninstall, role: .destructive, action: requestUninstall)
                if Multisim.isInstalled, !Multisim.hasCompilers {
                    Button(Texts.addCompilers, action: requestCompilers)
                }
                Button(Texts.createReport) { Report.create() }
                Spacer()
                if Multisim.isInstalled {
                    Button(Texts.open, action: openMultisim).keyboardShortcut(.defaultAction)
                } else {
                    Button(Texts.quit) { NSApp.terminate(nil) }.keyboardShortcut(.defaultAction)
                }
            case .uninstalling:
                EmptyView()
            case .removed:
                Spacer()
                Button(Texts.quit) { NSApp.terminate(nil) }.keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
        .frame(minHeight: 28)
    }
}

struct StartingView: View {
    var body: some View {
        HStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(Texts.starting).font(.headline)
                Text(Texts.startingHint).foregroundStyle(.secondary)
                ProgressView().progressViewStyle(.linear)
            }
        }
        .padding(24)
        .frame(width: 360)
    }
}
