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

/// Editors and terminals offered under "Add app" when installed.
private let suggestedApps = [
    "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "dev.zed.Zed", "com.sublimetext.4", "com.apple.dt.Xcode",
    "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty", "com.apple.TextEdit",
]

struct RightClickPage: View {
    @StateObject private var settings = Box(RCStore.load())
    @StateObject private var registered = Box(true)
    /// What the user is typing in each file-types box, by item id (saved parsed, shown as typed).
    @StateObject private var typesText = Box([String: String]())

    private static let help: [RCAction: String] = [
        .newFile: "Make a new file where you right-clicked. Never replaces a file.",
        .newFolder: "Make an \u{201C}untitled folder\u{201D} where you right-clicked.",
        .copyPath: "Copy the full path. Hold \u{2325} for a Windows-style path.",
        .copyName: "Copy the names of the selected items.",
    ]

    private static let placeName: [RCPlace: String] = [.empty: "Empty space", .folder: "Folders", .file: "Files"]

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(get: { settings.value.enabled }, set: setEnabled)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Tapwise items in Finder\u{2019}s right-click menu", systemImage: "contextualmenu.and.cursorarrow").font(.headline)
                        Text("Adds the items below to the menu you get when you right-click in a Finder window, on every drive. Changes show on your next right-click.")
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
                ForEach(settings.value.allItems, id: \.id) { item in row(item) }
                    .onMove { from, to in update { $0.order.move(fromOffsets: from, toOffset: to) } }
            } header: {
                HStack {
                    Text("Menu layout")
                    Spacer()
                    addAppMenu
                    Button("Enable all") { setAll(true) }
                    Button("Disable all") { setAll(false) }
                    Button("Reset") { reset() }
                }
                .controlSize(.small)
            } footer: {
                footerText("Drag a row, or use the arrows, to change its place in Finder\u{2019}s menu. Tick where each item shows: right-clicking empty space in a window, a folder, or files. For files you can list types, like \u{201C}png, jpg\u{201D}; leave it empty for every type. Add any app to get \u{201C}Open in\u{201D} for it: a folder opens in it (a terminal opens there), files open in it.")
            }
            .disabled(!settings.value.enabled)

            Section {
                ForEach(RCFileGroup.allCases, id: \.self) { g in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(g.title).font(.subheadline).foregroundStyle(.secondary)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading, spacing: 6) {
                            ForEach(g.types, id: \.self) { t in
                                Toggle(isOn: Binding(get: { !settings.value.hiddenFileTypes.contains(t) },
                                                     set: { on in update { if on { $0.hiddenFileTypes.remove(t) } else { $0.hiddenFileTypes.insert(t) } } })) {
                                    Label(t.title, systemImage: t.symbol)
                                }
                                .toggleStyle(.checkbox)
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
            } header: {
                Text("New File types")
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    footerText("Works in Finder windows on every drive, not on the Desktop. If the items don\u{2019}t show, check that Tapwise is on in System Settings \u{2192} General \u{2192} Login Items & Extensions \u{2192} Finder.")
                    Button("Open Login Items & Extensions") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .disabled(!settings.value.enabled || settings.value.rules[.newFile]?.on == false)
        }
        .onAppear(perform: syncWithSystem)
    }

    // MARK: Rows

    @ViewBuilder private func row(_ item: RCItem) -> some View {
        let rule = settings.value.rule(item.id) ?? .default(for: .openIn)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary).help("Drag to reorder")
                icon(item).frame(width: 18, height: 18)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.headline)
                    Text(subtitle(item)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                moveButtons(item)
                if case .app(let app) = item {
                    Button { update { $0.removeApp(app.id) } } label: { Image(systemName: "trash") }
                        .buttonStyle(.borderless).help("Remove \(item.title)")
                }
                Toggle("", isOn: Binding(get: { rule.on }, set: { on in update { $0.update(item.id) { $0.on = on } } }))
                    .toggleStyle(.switch).labelsHidden()
            }
            HStack(spacing: 14) {
                ForEach(RCPlace.allCases.filter(item.allowedPlaces.contains), id: \.self) { p in
                    Toggle(Self.placeName[p]!, isOn: Binding(
                        get: { rule.places.contains(p) },
                        set: { on in update { $0.update(item.id) { r in if on { r.places.insert(p) } else { r.places.remove(p) } } } }))
                        .toggleStyle(.checkbox)
                }
                if item.allowedPlaces.contains(.file), rule.places.contains(.file) {
                    TextField("File types", text: Binding(
                        get: { typesText.value[item.id] ?? rule.fileTypes.joined(separator: ", ") },
                        set: { text in
                            typesText.value[item.id] = text
                            update { $0.update(item.id) { $0.fileTypes = rcParseExtensions(text) } }
                        }), prompt: Text("All file types"))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 200)
                        .help("File extensions, e.g. png, jpg. Empty: every file.")
                }
            }
            .padding(.leading, 54)
            .disabled(!rule.on)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private func icon(_ item: RCItem) -> some View {
        switch item {
        case .action(let a): Image(systemName: a.symbol).foregroundStyle(Color.accentColor)
        case .app(let app): Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable()
        }
    }

    private func subtitle(_ item: RCItem) -> String {
        switch item {
        case .action(let a): return Self.help[a] ?? ""
        case .app(let app):
            return FileManager.default.fileExists(atPath: app.path) ? app.path : "Not found: \(app.path)"
        }
    }

    private func moveButtons(_ item: RCItem) -> some View {
        let i = settings.value.order.firstIndex(of: item.id) ?? 0
        return HStack(spacing: 2) {
            Button { move(item.id, by: -1) } label: { Image(systemName: "chevron.up") }
                .disabled(i == 0).help("Move up")
            Button { move(item.id, by: 1) } label: { Image(systemName: "chevron.down") }
                .disabled(i == settings.value.order.count - 1).help("Move down")
        }
        .buttonStyle(.borderless)
    }

    // MARK: Add app

    private var addAppMenu: some View {
        Menu {
            let added = Set(settings.value.apps.map(\.path))
            let found = suggestedApps.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
                .filter { !added.contains($0.path) }
            ForEach(found, id: \.self) { url in
                Button { addApp(url) } label: {
                    Label { Text(appName(url)) } icon: { Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)) }
                }
            }
            if !found.isEmpty { Divider() }
            Button("Other App\u{2026}") { chooseApp() }
        } label: {
            Label("Add app", systemImage: "plus")
        }
        .fixedSize()
    }

    private func appName(_ url: URL) -> String {
        (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
    }

    private func addApp(_ url: URL) {
        update { $0.addApp(name: appName(url), path: url.path) }
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        panel.message = "Choose an app for \u{201C}Open in\u{201D} in Finder\u{2019}s right-click menu."
        if panel.runModal() == .OK, let url = panel.url { addApp(url) }
    }

    // MARK: Changes

    private func footerText(_ s: String) -> some View {
        Text(s).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func update(_ change: (inout RCSettings) -> Void) {
        change(&settings.value)
        RCStore.save(settings.value)
    }

    private func move(_ id: String, by step: Int) {
        update { s in
            guard let i = s.order.firstIndex(of: id), s.order.indices.contains(i + step) else { return }
            s.order.swapAt(i, i + step)
        }
    }

    private func setAll(_ on: Bool) {
        update { s in for id in s.order { s.update(id) { $0.on = on } } }
    }

    /// Back to the built-in defaults; added apps stay, switched on, at the end.
    private func reset() {
        update { s in
            let apps = s.apps.map { app -> RCApp in var a = app; a.rule = .default(for: .openIn); return a }
            let enabled = s.enabled
            s = .default
            s.enabled = enabled
            s.apps = apps
            s.order += apps.map { "app:" + $0.id }
        }
        typesText.value = [:]
    }

    private func setEnabled(_ on: Bool) {
        RCExtension.set(on)
        update { $0.enabled = on }
        registered.value = RCExtension.isOn != nil
    }

    /// The user may have switched the extension in System Settings: show that.
    private func syncWithSystem() {
        guard let on = RCExtension.isOn else { registered.value = false; return }
        registered.value = true
        if on != settings.value.enabled { update { $0.enabled = on } }
    }
}
