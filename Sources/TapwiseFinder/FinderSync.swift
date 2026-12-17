import Cocoa
import FinderSync
import TapwiseCore

/// Tapwise's items in Finder's right-click menu. Runs sandboxed inside Finder:
/// it builds the menu and copies text itself, and hands anything that changes
/// files to the Tapwise app as a distributed notification.
@objc(TapwiseFinderSync)
final class TapwiseFinderSync: FIFinderSync {
    private var settings = RCSettings.default
    private var pending: [RCRequest] = []   // requests waiting for Tapwise to start
    private var giveUp: DispatchWorkItem?
    /// Items Tapwise holds from Cut; Paste Here shows only while there are some.
    private var cutCount = 0
    /// Whether Finder shows hidden files, as Tapwise last reported.
    private var showingHidden = false
    /// Paths showing the scissors badge.
    private var badged: Set<String> = []
    private let openCheck = RCOpenCheck()

    override init() {
        super.init()
        loadSettings()
        watchVolumes()
        let ws = NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification] {
            ws.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.watchVolumes() }
        }
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init(RCNames.settingsChanged), object: nil, queue: .main) { [weak self] _ in
            self?.loadSettings()
            self?.openCheck.clear()  // a newly added app may have been installed since
        }
        dnc.addObserver(forName: .init(RCNames.ready), object: nil, queue: .main) { [weak self] _ in self?.flush() }
        dnc.addObserver(forName: .init(RCNames.cutChanged), object: nil, queue: .main) { [weak self] n in
            // The broadcast reaches every app, so it has the count only; the paths are in a file only we can read.
            self?.cutCount = rcCutDecode(n.object as? String).count
            self?.badge(rcCutDecode(Self.privateFile(RCNames.cutPath)).paths)
        }
        FIFinderSyncController.default().setBadgeImage(Self.scissors, label: "Cut", forBadgeIdentifier: "cut")
        dnc.addObserver(forName: .init(RCNames.hiddenChanged), object: nil, queue: .main) { [weak self] n in
            self?.showingHidden = (n.object as? String) == "1"
        }
    }

    // MARK: Cut badges

    /// Cut files get a scissors badge until they are pasted or the cut ends.
    /// After an update the old copy keeps running beside the new one: a copy whose
    /// program file was replaced stays quiet. (A lock held for good can't do this:
    /// each file picker runs its own copy, and that copy would take it from Finder's.)
    private static let ownInode = programInode()
    private static func programInode() -> UInt64 {
        var st = stat()
        return stat(Bundle.main.executablePath ?? "", &st) == 0 ? UInt64(st.st_ino) : 0
    }
    static func isCurrentCopy() -> Bool { programInode() == ownInode }

    /// Whether this copy answers this right-click (see rcClaimMenu).
    static func claimMenu() -> Bool {
        let fd = open(NSTemporaryDirectory() + "menu.claim", O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { return true }  // can't tell: better a doubled menu than none
        defer { close(fd) }  // also lets go of the lock
        flock(fd, LOCK_EX)
        var buf = [UInt8](repeating: 0, count: 64)
        let n = pread(fd, &buf, buf.count, 0)
        let last = n > 0 ? String(decoding: buf[0..<n], as: UTF8.self) : nil
        let now = Date().timeIntervalSince1970, pid = getpid()
        guard rcClaimMenu(last: last, now: now, pid: pid) else { return false }
        let mine = Array("\(now) \(pid)".utf8)
        ftruncate(fd, 0)
        _ = pwrite(fd, mine, mine.count, 0)
        return true
    }

    private func badge(_ paths: [String]) {
        let now = Set(paths)
        let c = FIFinderSyncController.default()
        for p in badged.subtracting(now) { c.setBadgeIdentifier("", for: URL(fileURLWithPath: p)) }
        for p in now.subtracting(badged) { c.setBadgeIdentifier("cut", for: URL(fileURLWithPath: p)) }
        badged = now
    }

    /// White scissors on an orange disc, drawn at badge size.
    private static let scissors = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { r in
        NSColor.systemOrange.setFill()
        NSBezierPath(ovalIn: r.insetBy(dx: 2, dy: 2)).fill()
        let config = NSImage.SymbolConfiguration(pointSize: 34, weight: .bold)
            .applying(.init(paletteColors: [.white]))
        if let s = NSImage(systemSymbolName: "scissors", accessibilityDescription: "Cut")?.withSymbolConfiguration(config) {
            let size = s.size
            s.draw(in: NSRect(x: r.midX - size.width / 2, y: r.midY - size.height / 2, width: size.width, height: size.height))
        }
        return true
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
        // macOS sometimes runs two copies of this extension (after an update) and
        // Finder merges their menus: only the copy holding the lock answers.
        // File pickers in other apps (upload windows) run their own copy too, but
        // our actions do nothing there: show the items in Finder only.
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else { return nil }
        guard Self.isCurrentCopy(), Self.claimMenu() else { return nil }
        guard kind == .contextualMenuForItems || kind == .contextualMenuForContainer else { return nil }
        let selected = kind == .contextualMenuForItems ? (FIFinderSyncController.default().selectedItemURLs() ?? []) : []
        // From the URLs alone (hasDirectoryPath): Finder waits for this menu, so no disk reads.
        let files = selected.filter { !$0.hasDirectoryPath }
        let place: RCPlace = selected.isEmpty ? .empty : files.isEmpty ? .folder : .file
        // What each app must open: the window's folder, or every selected item.
        let kinds = selected.isEmpty ? [RCOpenCheck.folder] : selected.map { $0.hasDirectoryPath ? RCOpenCheck.folder : $0.pathExtension }
        var (items, more) = settings.menu(at: place, extensions: files.map(\.pathExtension)) { [openCheck] in
            openCheck.canOpen($0, kinds: kinds)
        }
        // New items go into one folder: not offered on several folders at once.
        if place == .folder, selected.count > 1 {
            items.removeAll { $0 == .action(.newFile) || $0 == .action(.newFolder) || $0 == .action(.paste) }
        }
        if cutCount == 0 { items.removeAll { $0 == .action(.paste) } }

        let m = NSMenu(title: "")
        for item in items {
            switch item {
            case .action(let a):
                let i = NSMenuItem(title: a.title, action: Self.selector[a], keyEquivalent: "")
                i.image = NSImage(systemSymbolName: a.symbol, accessibilityDescription: nil)
                if a == .paste, cutCount > 1 { i.title = "Paste \(cutCount) Items Here" }
                if a == .hiddenFiles {
                    i.title = rcHiddenFilesTitle(showing: showingHidden)
                    i.image = NSImage(systemSymbolName: showingHidden ? "eye.slash" : "eye", accessibilityDescription: nil)
                }
                if a == .newFile {
                    guard let sub = newFileMenu() else { continue }
                    i.action = nil
                    i.submenu = sub
                }
                m.addItem(i)
            case .app(let app):
                m.addItem(appItem(app, title: item.title))
            }
        }
        if settings.enabled, !more.isEmpty || settings.showChooseApp {
            let i = NSMenuItem(title: "Open in", action: nil, keyEquivalent: "")
            i.image = NSImage(systemSymbolName: RCAction.openIn.symbol, accessibilityDescription: nil)
            let sub = NSMenu(title: "")
            for app in more { sub.addItem(appItem(app, title: app.name)) }
            if settings.showChooseApp {
                if !more.isEmpty { sub.addItem(.separator()) }
                sub.addItem(NSMenuItem(title: "Choose App\u{2026}", action: #selector(chooseApp(_:)), keyEquivalent: ""))
            }
            i.submenu = sub
            m.addItem(i)
        }
        return m.items.isEmpty ? nil : m
    }

    private func appItem(_ app: RCApp, title: String) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: #selector(openIn(_:)), keyEquivalent: "")
        i.image = Self.icon(app.path)
        // Finder copies menu items across processes: only the tag survives.
        i.tag = settings.apps.firstIndex(of: app)!
        return i
    }

    private static var icons: [String: NSImage] = [:]

    /// The app's own icon at menu size, cached: Finder waits for the menu.
    private static func icon(_ path: String) -> NSImage {
        if let i = icons[path] { return i }
        let i = NSWorkspace.shared.icon(forFile: path)
        i.size = NSSize(width: 16, height: 16)
        icons[path] = i
        return i
    }

    private static let selector: [RCAction: Selector] = [
        .newFile: #selector(newFile(_:)), .newFolder: #selector(newFolder(_:)),
        .copyPath: #selector(copyPath(_:)), .copyName: #selector(copyName(_:)),
        .cut: #selector(cut(_:)), .paste: #selector(paste(_:)),
        .hiddenFiles: #selector(hiddenFiles(_:)),
    ]

    /// Grouped like QuickRight's: a greyed heading per group, an icon per type.
    private func newFileMenu() -> NSMenu? {
        let sub = NSMenu(title: RCAction.newFile.title)
        for g in RCFileGroup.allCases {
            let types = settings.newFileTypes(in: g)
            guard !types.isEmpty else { continue }
            // Disabled item as heading: NSMenuItem.sectionHeader needs macOS 14.
            let h = NSMenuItem(title: g.title, action: nil, keyEquivalent: "")
            h.isEnabled = false
            sub.addItem(h)
            for t in types {
                let i = NSMenuItem(title: t.title, action: #selector(newFile(_:)), keyEquivalent: "")
                i.image = NSImage(systemSymbolName: t.symbol, accessibilityDescription: nil)
                // Finder copies menu items across processes: only the tag survives.
                i.tag = RCFileType.allCases.firstIndex(of: t)!
                sub.addItem(i)
            }
        }
        if !settings.customFileTypes.isEmpty {
            let h = NSMenuItem(title: "Your Types", action: nil, keyEquivalent: "")
            h.isEnabled = false
            sub.addItem(h)
            for (n, e) in settings.customFileTypes.enumerated() {
                let i = NSMenuItem(title: "\(e.uppercased()) File (.\(e))", action: #selector(newFile(_:)), keyEquivalent: "")
                i.image = NSImage(systemSymbolName: "doc", accessibilityDescription: nil)
                i.tag = Self.customTag + n
                sub.addItem(i)
            }
        }
        return sub.items.isEmpty ? nil : sub
    }

    private func isSingleFolderSelected() -> Bool {
        guard let items = FIFinderSyncController.default().selectedItemURLs(), items.count == 1 else { return false }
        return items[0].hasDirectoryPath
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

    /// Tags from here on are the user's own types, by position.
    private static let customTag = 1000

    @objc func newFile(_ sender: AnyObject?) {
        guard let item = sender as? NSMenuItem else { return }
        if RCFileType.allCases.indices.contains(item.tag) {
            send(.newFile, option: RCFileType.allCases[item.tag].rawValue)
        } else if settings.customFileTypes.indices.contains(item.tag - Self.customTag) {
            send(.newFile, option: "ext:" + settings.customFileTypes[item.tag - Self.customTag])
        }
    }

    @objc func newFolder(_ sender: AnyObject?) { send(.newFolder, option: nil) }

    @objc func paste(_ sender: AnyObject?) { send(.paste, option: nil) }

    @objc func hiddenFiles(_ sender: AnyObject?) {
        showingHidden.toggle()  // Tapwise confirms with hiddenChanged
        send(.hiddenFiles, option: nil)
    }

    @objc func cut(_ sender: AnyObject?) {
        let c = FIFinderSyncController.default()
        let items = (c.selectedItemURLs() ?? []).map(\.path)
        guard !items.isEmpty, let dir = c.targetedURL() else { NSSound.beep(); return }
        guard queue(RCRequest(action: .cut, target: dir.path, items: items, option: nil)) else { return }
        cutCount = items.count  // Tapwise confirms with cutChanged
    }

    @objc func chooseApp(_ sender: AnyObject?) {
        let c = FIFinderSyncController.default()
        let items = (c.selectedItemURLs() ?? []).map(\.path)
        guard let dir = c.targetedURL() else { NSSound.beep(); return }
        queue(RCRequest(action: .openIn, target: dir.path, items: items, option: RCNames.chooseApp))
    }

    @objc func openIn(_ sender: AnyObject?) {
        guard let item = sender as? NSMenuItem, settings.apps.indices.contains(item.tag) else { return }
        let c = FIFinderSyncController.default()
        let items = (c.selectedItemURLs() ?? []).map(\.path)
        guard let dir = c.targetedURL() else { NSSound.beep(); return }
        queue(RCRequest(action: .openIn, target: dir.path, items: items, option: settings.apps[item.tag].id))
    }

    private func send(_ action: RCAction, option: String?) {
        guard let dir = createTarget() else { NSSound.beep(); return }
        queue(RCRequest(action: action, target: dir.path, items: [], option: option))
    }

    /// false (and a beep) when the request is too big to send.
    @discardableResult
    private func queue(_ r: RCRequest) -> Bool {
        guard r.encoded() != nil else { NSSound.beep(); return false }
        pending.append(r)
        if NSRunningApplication.runningApplications(withBundleIdentifier: RCNames.appID).isEmpty {
            launchTapwise()
        } else {
            flush()
        }
        return true
    }

    /// A file in the app's settings folder, from the real home (ours is the sandbox's).
    private static func privateFile(_ path: String) -> String? {
        let home = String(cString: getpwuid(getuid())!.pointee.pw_dir)
        return try? String(contentsOf: URL(fileURLWithPath: home).appendingPathComponent(path), encoding: .utf8)
    }

    private func flush() {
        giveUp?.cancel()
        let dnc = DistributedNotificationCenter.default()
        // Read at each send: the app may have made it after this extension started.
        let secret = Self.privateFile(RCNames.tokenPath)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        for r in pending {
            guard let s = rcSign(r, secret: secret).encoded() else { continue }
            dnc.postNotificationName(.init(RCNames.request), object: s, userInfo: nil, deliverImmediately: true)
        }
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
