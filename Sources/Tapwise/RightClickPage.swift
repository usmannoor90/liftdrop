import AppKit
import SwiftUI
import TapwiseCore

/// The settings file the Finder extension reads.
enum RCStore {
    private static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(RCNames.settingsPath)
    }

    static func load() -> RCSettings {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(RCSettings.self, from: $0) } ?? .default
    }

    static func save(_ s: RCSettings) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(s), (try? data.write(to: url, options: .atomic)) != nil else { return }
        DistributedNotificationCenter.default().postNotificationName(.init(RCNames.settingsChanged), object: nil, userInfo: nil, deliverImmediately: true)
    }
}

/// Apple's own on/off switch for the extension (System Settings > Login Items
/// & Extensions > Finder), driven with pluginkit.
enum RCExtension {
    private static func pluginkit(_ args: [String]) -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
        p.arguments = args
        let out = Pipe()
        p.standardOutput = out
        p.standardError = Pipe()
        guard (try? p.run()) != nil else { return "" }
        p.waitUntilExit()
        return String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }

    /// nil: macOS doesn't know the extension (Tapwise isn't in a real folder like /Applications).
    static var isOn: Bool? { rcPluginkitIsOn(pluginkit(["-m", "-i", RCNames.extensionID])) }

    static func set(_ on: Bool) { _ = pluginkit(["-e", on ? "use" : "ignore", "-i", RCNames.extensionID]) }
}

struct RightClickPage: View {
    @StateObject private var settings = Box(RCStore.load())
    @StateObject private var registered = Box(true)

    private static let detail: [RCAction: (title: String, text: String, symbol: String)] = [
        .newFile: ("New File", "Right-click empty space or a folder: make a text, Rich Text, Markdown, HTML, CSS, JavaScript, Python, Swift or shell file. Never replaces a file.", "doc.badge.plus"),
        .newFolder: ("New Folder", "Make an \u{201C}untitled folder\u{201D} where you right-clicked.", "folder.badge.plus"),
        .copyPath: ("Copy Path", "Copy the full path of the items, or of the folder when you right-click empty space. Hold \u{2325} for a Windows-style path.", "doc.on.clipboard"),
        .copyName: ("Copy Name", "Copy the names of the selected items.", "textformat"),
    ]

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(get: { settings.value.enabled }, set: setEnabled)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Tapwise items in Finder\u{2019}s right-click menu", systemImage: "contextualmenu.and.cursorarrow").font(.headline)
                        Text("Adds the actions below to the menu you get when you right-click in a Finder window, on every drive.")
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .toggleStyle(.switch)
                if !registered.value {
                    Text("macOS can\u{2019}t see Tapwise\u{2019}s Finder extension yet. Move Tapwise to the Applications folder and open it from there.")
                        .foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
            }

            Section {
                ForEach(RCAction.allCases, id: \.self) { a in
                    let d = Self.detail[a]!
                    Toggle(isOn: Binding(get: { settings.value.actions[a, default: true] }, set: { set(a, $0) })) {
                        VStack(alignment: .leading, spacing: 4) {
                            Label(d.title, systemImage: d.symbol).font(.headline)
                            Text(d.text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .toggleStyle(.switch)
                    .disabled(!settings.value.enabled)
                }
            } header: {
                Text("Actions")
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Works in Finder windows on every drive, not on the Desktop. If the items don\u{2019}t show, check that Tapwise is on in System Settings \u{2192} General \u{2192} Login Items & Extensions \u{2192} Finder.")
                    Button("Open Login Items & Extensions") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                    }
                }
            }
        }
        .onAppear(perform: syncWithSystem)
    }

    private func setEnabled(_ on: Bool) {
        RCExtension.set(on)
        settings.value.enabled = on
        RCStore.save(settings.value)
        registered.value = RCExtension.isOn != nil
    }

    private func set(_ a: RCAction, _ on: Bool) {
        settings.value.actions[a] = on
        RCStore.save(settings.value)
    }

    /// The user may have switched the extension in System Settings: show that.
    private func syncWithSystem() {
        guard let on = RCExtension.isOn else { registered.value = false; return }
        registered.value = true
        if on != settings.value.enabled {
            settings.value.enabled = on
            RCStore.save(settings.value)
        }
    }
}
