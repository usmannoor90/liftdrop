import AppKit
import TapwiseCore

/// Apps the user draws in (Freeform, Figma, Preview…). A drawing tool acts on a
/// click at once, so in these apps a tap holds its release for a moment and a
/// tap-tap-drag reaches the tool as one press and drag. Every other app keeps
/// instant taps. Screenshot and selection tools need no entry: TouchSnap spots them.
enum DrawApps {
    static let key = "drawApps"
    static var ids: [String] { UserDefaults.standard.stringArray(forKey: key) ?? [] }

    static func start() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { _ in update() }
        update()
    }

    /// The engine reads one yes/no per tap: is a listed app in front?
    static func update() {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        features.drawingAppInFront = ids.contains(front)
    }

    static func add(_ url: URL) {
        guard let id = Bundle(url: url)?.bundleIdentifier, !ids.contains(id) else { return }
        UserDefaults.standard.set(ids + [id], forKey: key)
        update()
    }

    static func remove(_ id: String) {
        UserDefaults.standard.set(ids.filter { $0 != id }, forKey: key)
        update()
    }

    static func name(_ id: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return id }
        return (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
    }

    static func icon(_ id: String) -> NSImage {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
            return NSWorkspace.shared.icon(for: .application)
        }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}
