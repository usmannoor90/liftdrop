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
    /// What the user is typing in each file-types box (saved parsed, shown as typed).
    @StateObject private var typesText = Box(Dictionary(uniqueKeysWithValues: RCAction.allCases.map {
        ($0, RCStore.load().rules[$0]?.fileTypes.joined(separator: ", ") ?? "")
    }))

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
                        Text("Adds the actions below to the menu you get when you right-click in a Finder window, on every drive. Changes show on your next right-click.")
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
                ForEach(settings.value.order, id: \.self) { a in row(a) }
                    .onMove { from, to in update { $0.order.move(fromOffsets: from, toOffset: to) } }
            } header: {
                HStack {
                    Text("Menu layout")
                    Spacer()
                    Button("Enable all") { update { s in for a in RCAction.allCases { s.rules[a]?.on = true } } }
                    Button("Disable all") { update { s in for a in RCAction.allCases { s.rules[a]?.on = false } } }
                    Button("Reset") { reset() }
                }
                .controlSize(.small)
            } footer: {
                Text("Drag a row to change its place in Finder\u{2019}s menu. Tick where each item shows: right-clicking empty space in a window, a folder, or files. For files you can list types, like \u{201C}png, jpg\u{201D}; leave it empty for every type.")
                    .fixedSize(horizontal: false, vertical: true)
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
                    Text("Works in Finder windows on every drive, not on the Desktop. If the items don\u{2019}t show, check that Tapwise is on in System Settings \u{2192} General \u{2192} Login Items & Extensions \u{2192} Finder.")
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Login Items & Extensions") {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
                    }
                }
            }
            .disabled(!settings.value.enabled || !(settings.value.rules[.newFile]?.on ?? true))
        }
        .onAppear(perform: syncWithSystem)
    }

    @ViewBuilder private func row(_ a: RCAction) -> some View {
        let rule = settings.value.rules[a] ?? .default(for: a)
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary).help("Drag to reorder")
                VStack(alignment: .leading, spacing: 2) {
                    Label(a.title, systemImage: a.symbol).font(.headline)
                    Text(Self.help[a] ?? "").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Toggle("", isOn: Binding(get: { rule.on }, set: { on in update { $0.rules[a]?.on = on } }))
                    .toggleStyle(.switch).labelsHidden()
            }
            HStack(spacing: 14) {
                ForEach(RCPlace.allCases, id: \.self) { p in
                    if a.allowedPlaces.contains(p) {
                        Toggle(Self.placeName[p]!, isOn: Binding(
                            get: { rule.places.contains(p) },
                            set: { on in update { if on { $0.rules[a]?.places.insert(p) } else { $0.rules[a]?.places.remove(p) } } }))
                            .toggleStyle(.checkbox)
                    } else {
                        Text("\(Self.placeName[p]!) \u{2013}").foregroundStyle(.tertiary).help("Doesn\u{2019}t apply to \(a.title)")
                    }
                }
                if a.allowedPlaces.contains(.file), rule.places.contains(.file) {
                    TextField("All file types", text: Binding(
                        get: { typesText.value[a] ?? "" },
                        set: { text in
                            typesText.value[a] = text
                            update { $0.rules[a]?.fileTypes = rcParseExtensions(text) }
                        }))
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 200)
                        .help("File extensions, e.g. png, jpg. Empty: every file.")
                }
            }
            .padding(.leading, 26)
            .disabled(!rule.on)
        }
        .padding(.vertical, 4)
    }

    private func update(_ change: (inout RCSettings) -> Void) {
        change(&settings.value)
        RCStore.save(settings.value)
    }

    private func reset() {
        let enabled = settings.value.enabled
        settings.value = .default
        settings.value.enabled = enabled
        typesText.value = Dictionary(uniqueKeysWithValues: RCAction.allCases.map { ($0, "") })
        RCStore.save(settings.value)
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
