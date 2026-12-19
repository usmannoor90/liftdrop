import AppKit
import ApplicationServices

// macOS shows no Finder Sync items on empty space in iCloud Drive, nor on files
// inside its folders, so there the app shows the same menu itself. This finds
// what was right-clicked, through Accessibility. Any doubt gives nil: the click
// then goes to Finder as usual.

/// What was right-clicked in an iCloud Drive window.
public struct FinderSpot {
    public let folder: URL      // the window's folder
    public let selected: [URL]  // what the menu acts on; empty for empty space
    fileprivate let clicked: AXUIElement?
    fileprivate let view: AXUIElement

    /// Selects the clicked item, as Finder does on a right-click.
    public func select() {
        guard let clicked else { return }
        if AXUIElementSetAttributeValue(clicked, kAXSelectedAttribute as CFString, kCFBooleanTrue) != .success {
            AXUIElementSetAttributeValue(view, kAXSelectedChildrenAttribute as CFString, [clicked] as CFArray)
        }
    }
}

/// The folder a window shows, from one item in it; nil outside iCloud Drive. The
/// top level mixes CloudDocs with apps' folders ("<app>/Documents").
public func rcCloudFolder(ofItem path: String, home: String) -> String? {
    let root = home + "/Library/Mobile Documents/"
    guard path.hasPrefix(root) else { return nil }
    let drive = root + "com~apple~CloudDocs"
    if path == drive { return nil }
    return rcIsCloudAppFolder(path, home: home) ? drive : (path as NSString).deletingLastPathComponent
}

private let systemWide: AXUIElement = {
    let e = AXUIElementCreateSystemWide()
    AXUIElementSetMessagingTimeout(e, 0.1)
    return e
}()

private func value(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
}
private func element(_ el: AXUIElement, _ name: String) -> AXUIElement? {
    guard let v = value(el, name), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
    return (v as! AXUIElement)
}
private func children(_ el: AXUIElement, _ name: String = kAXChildrenAttribute) -> [AXUIElement] {
    value(el, name) as? [AXUIElement] ?? []
}
private func role(_ el: AXUIElement) -> String { value(el, kAXRoleAttribute) as? String ?? "" }

/// The file an element stands for: its own URL, or one just below it (a row's name).
private func fileURL(_ el: AXUIElement, depth: Int = 3) -> URL? {
    // Finder gives file reference URLs (/.file/id=…).
    if let u = value(el, kAXURLAttribute) as? URL { return (u as NSURL).filePathURL }
    guard depth > 0 else { return nil }
    for c in children(el).prefix(3) { if let u = fileURL(c, depth: depth - 1) { return u } }
    return nil
}

/// Called on the event tap's thread for right-clicks in Finder, so it gives up quickly.
public func finderSpot(at p: CGPoint, finder: pid_t, home: String) -> FinderSpot? {
    var hit: AXUIElement?, pid: pid_t = 0
    guard AXUIElementCopyElementAtPosition(systemWide, Float(p.x), Float(p.y), &hit) == .success, let hit,
          AXUIElementGetPid(hit, &pid) == .success, pid == finder else { return nil }
    var chain = [hit]
    while chain.count < 12, role(chain.last!) != kAXWindowRole, let up = element(chain.last!, kAXParentAttribute) { chain.append(up) }
    let roles = chain.map(role)
    // Files live in a scroll area: not the toolbar, the path bar or the Desktop.
    // Column headers, scroll bars and a name being edited have their own menus.
    guard roles.last == kAXWindowRole, let scroll = roles.firstIndex(of: kAXScrollAreaRole),
          !roles[...scroll].contains(where: { [kAXButtonRole, kAXScrollBarRole, kAXValueIndicatorRole].contains($0) }),
          !(roles[0] == kAXTextFieldRole && value(hit, kAXFocusedAttribute) as? Bool == true)
    else { return nil }
    let inside = chain[..<scroll]
    guard let view = inside.last(where: { [kAXListRole, kAXOutlineRole, kAXTableRole].contains(role($0)) }) else { return nil }

    // The clicked item: the lowest element with a file, and the row or group to select.
    if let i = inside.firstIndex(where: { value($0, kAXURLAttribute) != nil || role($0) == kAXRowRole }) {
        guard let url = fileURL(inside[i]), let folder = rcCloudFolder(ofItem: url.path, home: home) else { return nil }
        let chosen = (children(view, kAXSelectedChildrenAttribute) + children(view, kAXSelectedRowsAttribute)).compactMap { fileURL($0) }
        let item = inside.first { role($0) == kAXRowRole } ?? inside[i]
        return FinderSpot(folder: URL(fileURLWithPath: folder, isDirectory: true),
                          selected: chosen.contains(url) ? chosen : [url], clicked: item, view: view)
    }
    // Empty space: the folder of any item in this view, else the end of the path bar.
    // shortcut: an empty folder with the path bar hidden gets Finder's menu; ask Finder by
    // Apple event (one more permission) if people miss it there.
    let list = inside.first { [kAXListRole, kAXOutlineRole, kAXTableRole].contains(role($0)) } ?? view
    var folder: String?
    if let first = fileURL(list) {
        folder = rcCloudFolder(ofItem: first.path, home: home)
    } else if let bar = chain[scroll...].lazy.flatMap({ children($0) }).first(where: { role($0) == kAXListRole && fileURL($0) != nil }),
              let last = children(bar).last.flatMap({ fileURL($0) }), last.hasDirectoryPath,
              (last.path + "/").hasPrefix(home + "/Library/Mobile Documents/com~") || (last.path + "/").hasPrefix(home + "/Library/Mobile Documents/iCloud~") {
        folder = last.path
    }
    return folder.map { FinderSpot(folder: URL(fileURLWithPath: $0, isDirectory: true), selected: [], clicked: nil, view: view) }
}
