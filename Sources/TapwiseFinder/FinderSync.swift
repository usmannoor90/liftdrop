import Cocoa
import FinderSync
import TapwiseCore

/// Tapwise's items in Finder's right-click menu. Runs sandboxed inside Finder:
/// it builds the menu and copies text itself, and hands anything that changes
/// files to the Tapwise app as a distributed notification.
@objc(TapwiseFinderSync)
final class TapwiseFinderSync: FIFinderSync {
    private var settings = RCSettings.default
    private var pending: [String] = []   // requests waiting for Tapwise to start
    private var giveUp: DispatchWorkItem?

    override init() {
        super.init()
        loadSettings()
        watchVolumes()
        let ws = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.watchVolumes() }
        }
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init(RCNames.settingsChanged), object: nil, queue: .main) { [weak self] _ in self?.loadSettings() }
        dnc.addObserver(forName: .init(RCNames.ready), object: nil, queue: .main) { [weak self] _ in self?.flush() }
    }

    // MARK: Settings and drives

    private func loadSettings() {
        // The real home folder: NSHomeDirectory() points into the sandbox container.
        let home = String(cString: getpwuid(getuid())!.pointee.pw_dir)
        let url = URL(fileURLWithPath: home).appendingPathComponent(RCNames.settingsPath)
        settings = (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(RCSettings.self, from: $0) } ?? .default
    }

    /// "/" alone covers only the startup disk; every mounted drive is listed too.
    private func watchVolumes() {
        let vols = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        FIFinderSyncController.default().directoryURLs = Set([URL(fileURLWithPath: "/")] + vols)
    }

    // MARK: Menu (built from memory only: Finder waits for it)

    override func menu(for kind: FIMenuKind) -> NSMenu? {
        guard settings.enabled, kind == .contextualMenuForItems || kind == .contextualMenuForContainer else { return nil }
        let m = NSMenu(title: "")
        let canCreate = kind == .contextualMenuForContainer || isSingleFolderSelected()
        if canCreate, settings.isOn(.newFile) {
            let item = NSMenuItem(title: "New File", action: nil, keyEquivalent: "")
            item.image = NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: nil)
            let sub = NSMenu(title: "New File")
            for g in RCFileGroup.allCases {
                // A greyed heading, like QuickRight's (NSMenuItem.sectionHeader needs macOS 14).
                let h = NSMenuItem(title: g.title, action: nil, keyEquivalent: "")
                h.isEnabled = false
                sub.addItem(h)
                for t in g.types {
                    let (title, symbol) = Self.fileType[t]!
                    let i = NSMenuItem(title: title, action: #selector(newFile(_:)), keyEquivalent: "")
                    i.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
                    // Finder copies menu items across processes: only the tag survives.
                    i.tag = RCFileType.allCases.firstIndex(of: t)!
                    sub.addItem(i)
                }
            }
            item.submenu = sub
            m.addItem(item)
        }
        if canCreate, settings.isOn(.newFolder) {
            add(m, "New Folder", "folder.badge.plus", #selector(newFolder(_:)))
        }
        if settings.isOn(.copyPath) { add(m, "Copy Path", "doc.on.clipboard", #selector(copyPath(_:))) }
        if settings.isOn(.copyName), kind == .contextualMenuForItems { add(m, "Copy Name", "textformat", #selector(copyName(_:))) }
        return m.items.isEmpty ? nil : m
    }

    static let fileType: [RCFileType: (title: String, symbol: String)] = [
        .txt: ("Text (.txt)", "doc.text"),
        .rtf: ("Rich Text (.rtf)", "doc.richtext"),
        .md: ("Markdown (.md)", "list.bullet.rectangle"),
        .html: ("HTML (.html)", "globe"),
        .css: ("CSS (.css)", "paintbrush"),
        .js: ("JavaScript (.js)", "curlybraces"),
        .py: ("Python (.py)", "chevron.left.forwardslash.chevron.right"),
        .swift: ("Swift (.swift)", "swift"),
        .sh: ("Shell (.sh)", "terminal"),
    ]

    private func add(_ m: NSMenu, _ title: String, _ symbol: String, _ action: Selector) {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: "")
        i.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        m.addItem(i)
    }

    private func isSingleFolderSelected() -> Bool {
        guard let items = FIFinderSyncController.default().selectedItemURLs(), items.count == 1 else { return false }
        return (try? items[0].resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
    }

    /// Where new items go: the right-clicked folder, else the window's folder.
    private func createTarget() -> URL? {
        let c = FIFinderSyncController.default()
        if isSingleFolderSelected() { return c.selectedItemURLs()?.first }
        return c.targetedURL()
    }

    // MARK: Actions done here

    @objc func copyPath(_ sender: AnyObject?) {
        let c = FIFinderSyncController.default()
        let urls = c.selectedItemURLs() ?? []
        var paths = (urls.isEmpty ? [c.targetedURL()].compactMap { $0 } : urls).map(\.path)
        if NSEvent.modifierFlags.contains(.option) { paths = paths.map(rcWindowsPath) }
        copy(paths.joined(separator: "\n"))
    }

    @objc func copyName(_ sender: AnyObject?) {
        copy((FIFinderSyncController.default().selectedItemURLs() ?? []).map(\.lastPathComponent).joined(separator: "\n"))
    }

    private func copy(_ s: String) {
        guard !s.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    // MARK: Actions done by Tapwise

    @objc func newFile(_ sender: AnyObject?) {
        guard let item = sender as? NSMenuItem, RCFileType.allCases.indices.contains(item.tag) else { return }
        send(.newFile, option: RCFileType.allCases[item.tag].rawValue)
    }

    @objc func newFolder(_ sender: AnyObject?) { send(.newFolder, option: nil) }

    private func send(_ action: RCAction, option: String?) {
        guard let dir = createTarget(),
              let s = RCRequest(action: action, target: dir.path, items: [], option: option).encoded() else { NSSound.beep(); return }
        pending.append(s)
        if NSRunningApplication.runningApplications(withBundleIdentifier: RCNames.appID).isEmpty {
            launchTapwise()
        } else {
            flush()
        }
    }

    private func flush() {
        giveUp?.cancel()
        let dnc = DistributedNotificationCenter.default()
        for s in pending { dnc.postNotificationName(.init(RCNames.request), object: s, userInfo: nil, deliverImmediately: true) }
        pending.removeAll()
    }

    /// Tapwise posts "ready" once it listens; until then requests wait (5 s at most).
    private func launchTapwise() {
        // .../Tapwise.app/Contents/PlugIns/TapwiseFinder.appex
        let app = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = false
        NSWorkspace.shared.openApplication(at: app, configuration: cfg)
        giveUp?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self, !self.pending.isEmpty else { return }
            self.pending.removeAll()
            NSSound.beep()
        }
        giveUp = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: w)
    }
}
