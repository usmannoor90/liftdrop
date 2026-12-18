import AppKit
import ApplicationServices
import TapwiseCore

/// Finder's own toolbar search field, removed or put back by editing Finder's
/// saved toolbar (the same setting View > Customize Toolbar changes). Spotlight
/// itself is never touched. In its place go a few spaces, so Finder leaves room
/// at the right end of the toolbar for Tapwise's bar.
enum FinderToolbar {
    private static let domain = "com.apple.finder" as CFString
    private static let key = "NSToolbar Configuration Browser" as CFString
    private static let searchItem = "com.apple.finder.SRCH"
    private static let space = "NSToolbarSpaceItem"
    private static let spaces = 7  // about 200 pt of room on macOS 26
    private static let savedIndexKey = "finderSearchIndex"  // where the field was, to put it back there
    private static let savedSpacesKey = "finderSearchSpaces"  // how many spaces Tapwise put there

    private static func read() -> (config: [String: Any], items: [String]) {
        CFPreferencesAppSynchronize(domain)
        let config = CFPreferencesCopyAppValue(key, domain) as? [String: Any] ?? [:]
        // Never customised: Finder uses its default list.
        let items = config["TB Item Identifiers"] as? [String] ?? config["TB Default Item Identifiers"] as? [String]
            ?? ["com.apple.finder.BACK", "com.apple.finder.SWCH", space, "com.apple.finder.ARNG",
                space, "com.apple.finder.SHAR", "com.apple.finder.LABL", "com.apple.finder.ACTN",
                space, searchItem]
        return (config, items)
    }

    /// Removes or restores the field, then restarts Finder so it shows.
    static func setSearchHidden(_ hide: Bool) {
        var (config, items) = read()
        let d = UserDefaults.standard
        // Take out what Tapwise put in earlier (also an older version's bare removal).
        if !items.contains(searchItem) {
            let i = min(d.object(forKey: savedIndexKey) as? Int ?? items.count, items.count)
            let n = d.integer(forKey: savedSpacesKey)
            if n > 0, i + n <= items.count, items[i..<i + n].allSatisfy({ $0 == space }) { items.removeSubrange(i..<i + n) }
            items.insert(searchItem, at: i)
        }
        if hide, let i = items.firstIndex(of: searchItem) {
            d.set(i, forKey: savedIndexKey)
            d.set(spaces, forKey: savedSpacesKey)
            items.replaceSubrange(i...i, with: Array(repeating: space, count: spaces))
        }
        config["TB Item Identifiers"] = items
        CFPreferencesSetAppValue(key, config as CFDictionary, domain)
        CFPreferencesAppSynchronize(domain)
        restartFinder()
    }

    /// Same as `killall Finder`: macOS relaunches it right away and reopens its
    /// windows. (A polite quit would leave Finder closed.)
    private static func restartFinder() {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder")
            .forEach { kill($0.processIdentifier, SIGTERM) }
    }
}

// Layout, in points. The bar takes the height and top of Finder's own toolbar
// buttons, measured live; these are the fallbacks and the gaps around it.
let BAR_HEIGHT = 34.0
let BAR_TOP = 10.0
let BAR_TRAILING = 12.0  // from the window's right edge, like Finder's last button
let BAR_GAP = 10.0  // from the toolbar button to its left
let BAR_MIN_WIDTH = 160.0
let BAR_MAX_WIDTH = 260.0
let LIST_WIDTH = 440.0
let LIST_GAP = 8.0  // between the bar and the results card
let ROW_HEIGHT = 40.0
let LIST_MAX_ROWS = 8
let MAX_RESULTS = 200
let FOLLOW_SECONDS = 1.0 / 30  // how often the bar follows the Finder window

/// Tapwise's own search bar: a glass capsule in the right end of the front
/// Finder window's toolbar, and a glass card of results under it. Both are
/// non-activating panels, so typing leaves Finder frontmost (like Spotlight).
/// Going to another folder clears the search.
final class FinderSearchBar: NSObject, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate {
    static let shared = FinderSearchBar()

    private let bar = KeyPanel()
    private let list = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless],
                               backing: .buffered, defer: true)
    private let field = NSTextField()
    private let clear = NSButton()
    private let header = NSTextField(labelWithString: "")
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private var timer: Timer?
    private var finderApp: AXUIElement?
    private var results: [URL] = []
    private var searching = false
    private var generation = 0  // bumps on every change; older searches stop
    private var folder: URL?
    private var windowKey = ""  // title + folder of the Finder window, to notice navigation
    private var slotKey = ""
    private var slot = NSRect.zero  // bar rect in the window, from its top-left corner

    private override init() {
        super.init()
        for p in [bar, list] as [NSPanel] {
            p.level = .floating
            p.isFloatingPanel = true
            p.hidesOnDeactivate = false
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
        list.becomesKeyOnlyIfNeeded = true

        // The bar: magnifier, text, clear button.
        let glass = Glass(radius: BAR_HEIGHT / 2)
        let icon = NSImageView(image: NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil)!)
        icon.symbolConfiguration = .init(pointSize: 13, weight: .medium)
        icon.contentTintColor = .secondaryLabelColor
        field.placeholderString = "Search"
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13)
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.delegate = self
        field.setAccessibilityLabel("Tapwise search")
        clear.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Clear search")
        clear.isBordered = false
        clear.contentTintColor = .tertiaryLabelColor
        clear.target = self
        clear.action = #selector(clearClicked)
        clear.isHidden = true
        let row = NSStackView(views: [icon, field, clear])
        row.spacing = 6
        row.edgeInsets = NSEdgeInsets(top: 0, left: 12, bottom: 0, right: 10)
        glass.content.addSubview(row)
        pin(row, to: glass.content)
        bar.contentView = glass.view

        // The results card: a one-line header, then the list.
        let card = Glass(radius: 16)
        header.font = .systemFont(ofSize: 11, weight: .semibold)
        header.textColor = .secondaryLabelColor
        header.lineBreakMode = .byTruncatingMiddle
        table.addTableColumn(NSTableColumn(identifier: .init("r")))
        table.headerView = nil
        table.style = .inset
        table.rowHeight = ROW_HEIGHT
        table.backgroundColor = .clear
        table.intercellSpacing = .zero
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(rowClicked)
        table.doubleAction = #selector(rowDoubleClicked)
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        let stack = NSStackView(views: [header, scroll])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 0, bottom: 6, right: 0)
        header.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        card.content.addSubview(stack)
        pin(stack, to: card.content)
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: stack.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -16),
            scroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        list.contentView = card.view

        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: bar,
                                               queue: .main) { _ in finderPanelHasKeyboard = false }
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: bar,
                                               queue: .main) { [weak self] _ in
            finderPanelHasKeyboard = true
            self?.search()  // back in the bar: search again, the folder may have changed
        }
    }

    private func pin(_ v: NSView, to p: NSView) {
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: p.leadingAnchor),
                                     v.trailingAnchor.constraint(equalTo: p.trailingAnchor),
                                     v.topAnchor.constraint(equalTo: p.topAnchor),
                                     v.bottomAnchor.constraint(equalTo: p.bottomAnchor)])
    }

    func setEnabled(_ on: Bool) {
        timer?.invalidate()
        timer = nil
        if on {
            timer = Timer.scheduledTimer(withTimeInterval: FOLLOW_SECONDS, repeats: true) { [weak self] _ in self?.follow() }
        } else {
            bar.orderOut(nil)
            list.orderOut(nil)
        }
    }

    /// Cmd+F in Finder: take the keyboard and select what was typed before.
    func focus() {
        follow()
        guard bar.isVisible else { return }
        bar.makeKey()
        bar.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    // MARK: Following the Finder window

    private func follow() {
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder",
              let w = focusedWindow(), let frame = windowFrame(w) else {
            if !bar.isKeyWindow { bar.orderOut(nil); list.orderOut(nil) }
            return
        }
        let key = "\(attr(w, "AXTitle") as? String ?? "")\n\(attr(w, "AXDocument") as? String ?? "")"
        if key != windowKey {  // another folder or window: the old search doesn't apply
            windowKey = key
            reset()
        }
        let sk = "\(key)\(frame.size)"
        if sk != slotKey {
            slotKey = sk
            slot = measureSlot(w, frame)
        }
        let barRect = NSRect(x: frame.minX + slot.minX, y: frame.maxY - slot.maxY, width: slot.width, height: slot.height)
        if bar.frame != barRect { bar.setFrame(barRect, display: true) }
        if !bar.isVisible { bar.orderFront(nil) }
        placeList(under: barRect, in: frame)
    }

    /// Where the bar goes: right of the last toolbar button, up to the window's
    /// right edge, at the buttons' height. Measured once per window size.
    private func measureSlot(_ w: AXUIElement, _ frame: NSRect) -> NSRect {
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let winTopLeft = CGPoint(x: frame.minX, y: top - frame.maxY)
        let right = frame.width - BAR_TRAILING
        var slot = NSRect(x: right - BAR_MAX_WIDTH, y: BAR_TOP, width: BAR_MAX_WIDTH, height: BAR_HEIGHT)
        let toolbar = (attr(w, "AXChildren") as? [AXUIElement] ?? []).first { attr($0, "AXRole") as? String == "AXToolbar" }
        let buttons = (toolbar.flatMap { attr($0, "AXChildren") as? [AXUIElement] } ?? []).compactMap(rect)
            .map { $0.offsetBy(dx: -winTopLeft.x, dy: -winTopLeft.y) }  // window-relative, top-left origin
            .filter { $0.width < frame.width / 2 && $0.maxX < right }
        if let last = buttons.max(by: { $0.maxX < $1.maxX }) {
            let left = last.maxX + BAR_GAP
            let width = min(max(right - left, BAR_MIN_WIDTH), BAR_MAX_WIDTH)
            slot = NSRect(x: right - width, y: last.minY, width: width, height: last.height)
        }
        return slot
    }

    private func placeList(under barRect: NSRect, in window: NSRect) {
        guard !field.stringValue.isEmpty else { list.orderOut(nil); return }
        let rows = min(max(results.count, 1), LIST_MAX_ROWS)
        let height = 10 + 18 + Double(rows) * ROW_HEIGHT + 12
        let width = min(LIST_WIDTH, window.width - 2 * BAR_TRAILING)
        let rect = NSRect(x: barRect.maxX - width, y: barRect.minY - LIST_GAP - height, width: width, height: height)
        if list.frame != rect { list.setFrame(rect, display: true) }
        if !list.isVisible { list.orderFront(nil) }
    }

    private func finder() -> AXUIElement? {
        if let finderApp { return finderApp }
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder")
            .first?.processIdentifier else { return nil }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.05)  // runs on the main thread: never wait on Finder
        finderApp = app
        return app
    }

    private func attr(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(el, name as CFString, &v)
        if err == .invalidUIElement || err == .cannotComplete { finderApp = nil }  // Finder restarted
        return v
    }

    /// An element's frame in AX coordinates (top-left origin).
    private func rect(_ el: AXUIElement) -> CGRect? {
        guard let p = attr(el, "AXPosition"), let s = attr(el, "AXSize") else { return nil }
        var pos = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(p as! AXValue, .cgPoint, &pos)
        AXValueGetValue(s as! AXValue, .cgSize, &size)
        return CGRect(origin: pos, size: size)
    }

    private func focusedWindow() -> AXUIElement? {
        guard let app = finder(), let w = attr(app, "AXFocusedWindow"), CFGetTypeID(w) == AXUIElementGetTypeID()
        else { return nil }
        return (w as! AXUIElement)
    }

    /// The window's frame in screen points (bottom-left origin), or nil for the
    /// desktop, dialogs and Get Info windows.
    private func windowFrame(_ w: AXUIElement) -> NSRect? {
        guard attr(w, "AXSubrole") as? String == "AXStandardWindow", let r = rect(w),
              r.width > BAR_MIN_WIDTH * 2, let primary = NSScreen.screens.first else { return nil }
        // AX measures from the top of the primary screen, AppKit from its bottom.
        return NSRect(x: r.minX, y: primary.frame.maxY - r.minY - r.height, width: r.width, height: r.height)
    }

    /// The folder the front Finder window shows. Finder reports it as the
    /// window's document; AppleScript is the fallback (asks for Automation once).
    private func currentFolder() -> URL? {
        if let w = focusedWindow(), let doc = attr(w, "AXDocument") as? String, let url = URL(string: doc),
           url.isFileURL { return url }
        let script = NSAppleScript(source: "tell application \"Finder\" to get POSIX path of (target of front Finder window as alias)")
        guard let path = script?.executeAndReturnError(nil).stringValue else { return nil }
        return URL(fileURLWithPath: path)
    }

    // MARK: Searching

    func controlTextDidChange(_ note: Notification) { search() }

    private func search() {
        generation += 1
        let query = field.stringValue.trimmingCharacters(in: .whitespaces)
        clear.isHidden = field.stringValue.isEmpty
        if folder == nil { folder = currentFolder() }
        guard !query.isEmpty, let root = folder else { show([], done: true); return }
        let gen = generation
        searching = true
        updateHeader()
        // shortcut: walks the folder on every keystroke; fine for normal folders, slow for a whole drive.
        // The fast indexed search replaces this.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var found: [URL] = []
            let walk = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil,
                                                      options: [.skipsHiddenFiles, .skipsPackageDescendants])
            var seen = 0
            while let url = walk?.nextObject() as? URL, found.count < MAX_RESULTS {
                seen += 1
                if seen % 64 == 0, self?.generation != gen { return }  // a newer search started
                if url.lastPathComponent.localizedCaseInsensitiveContains(query) { found.append(url) }
            }
            DispatchQueue.main.async { if self?.generation == gen { self?.show(found, done: true) } }
        }
    }

    private func show(_ urls: [URL], done: Bool) {
        results = urls
        searching = !done
        table.reloadData()
        if !urls.isEmpty { table.selectRowIndexes([0], byExtendingSelection: false) }
        updateHeader()
        follow()
    }

    private func updateHeader() {
        let place = folder?.lastPathComponent ?? "this folder"
        let q = field.stringValue.trimmingCharacters(in: .whitespaces)
        header.stringValue = searching ? "Searching \(place)\u{2026}"
            : results.isEmpty ? "No matches for \u{201C}\(q)\u{201D} in \(place)"
            : results.count >= MAX_RESULTS ? "First \(MAX_RESULTS) matches in \(place)"
            : "\(results.count) \(results.count == 1 ? "match" : "matches") in \(place)"
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy sel: Selector) -> Bool {
        switch sel {
        case #selector(NSResponder.moveDown(_:)): move(1)
        case #selector(NSResponder.moveUp(_:)): move(-1)
        case #selector(NSResponder.insertNewline(_:)): reveal(table.selectedRow)
        case #selector(NSResponder.cancelOperation(_:)): close()
        default: return false
        }
        return true
    }

    private func move(_ by: Int) {
        guard !results.isEmpty else { return }
        let row = min(max(table.selectedRow + by, 0), results.count - 1)
        table.selectRowIndexes([row], byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    private func reveal(_ row: Int) {
        guard results.indices.contains(row) else { return }
        NSWorkspace.shared.activateFileViewerSelecting([results[row]])
        close()
    }

    @objc private func rowClicked() { reveal(table.clickedRow) }
    @objc private func rowDoubleClicked() {
        guard results.indices.contains(table.clickedRow) else { return }
        NSWorkspace.shared.open(results[table.clickedRow])
        close()
    }
    @objc private func clearClicked() {
        reset()
        bar.makeFirstResponder(field)
    }

    /// Empties the bar and forgets the folder.
    private func reset() {
        generation += 1
        field.stringValue = ""
        clear.isHidden = true
        folder = nil
        show([], done: true)
    }

    /// Clears the bar and hands the keyboard back to Finder.
    private func close() {
        reset()
        bar.orderOut(nil)  // drops the keyboard; the next follow() shows the bar again
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.activate()
    }

    // MARK: Results list

    func numberOfRows(in tableView: NSTableView) -> Int { results.count }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let url = results[row]
        let icon = NSImageView(image: NSWorkspace.shared.icon(forFile: url.path))
        icon.imageScaling = .scaleProportionallyUpOrDown
        let name = NSTextField(labelWithString: url.lastPathComponent)
        name.font = .systemFont(ofSize: 13)
        name.lineBreakMode = .byTruncatingMiddle
        let inside = folder.map { url.deletingLastPathComponent().path.replacingOccurrences(of: $0.path, with: "") } ?? ""
        let place = NSTextField(labelWithString: inside.isEmpty ? "In this folder" : "In \u{2026}\(inside)")
        place.font = .systemFont(ofSize: 11)
        place.textColor = .secondaryLabelColor
        place.lineBreakMode = .byTruncatingHead
        let text = NSStackView(views: [name, place])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1
        let cell = NSStackView(views: [icon, text])
        cell.spacing = 10
        cell.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        NSLayoutConstraint.activate([icon.widthAnchor.constraint(equalToConstant: 26),
                                     icon.heightAnchor.constraint(equalToConstant: 26)])
        return cell
    }
}

/// Liquid Glass on macOS 26 and later, a blurred material before it, with
/// rounded corners. Subviews go in `content`.
private struct Glass {
    let view: NSView, content: NSView

    init(radius: CGFloat) {
        if #available(macOS 26, *) {
            let g = NSGlassEffectView()
            g.cornerRadius = radius
            let c = NSView()
            g.contentView = c
            view = g
            content = c
        } else {
            let v = NSVisualEffectView()
            v.material = .popover
            v.state = .active
            v.blendingMode = .behindWindow
            v.maskImage = NSImage(size: NSSize(width: radius * 2 + 1, height: radius * 2 + 1), flipped: false) {
                NSBezierPath(roundedRect: $0, xRadius: radius, yRadius: radius).fill()
                return true
            }
            v.maskImage?.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
            v.maskImage?.resizingMode = .stretch
            view = v
            content = v
        }
    }
}

/// A borderless panel can't take the keyboard unless it says so.
private final class KeyPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
    }
    override var canBecomeKey: Bool { true }
}
