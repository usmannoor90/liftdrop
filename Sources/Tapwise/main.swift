import AppKit
import ApplicationServices
import ServiceManagement
import TapwiseCore

// Child-process trust check used by the engine (see trustedInFreshProcess).
if CommandLine.arguments.contains("--ax-trusted") { exit(AXIsProcessTrusted() ? 0 : 1) }

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let defaults = UserDefaults.standard
    private let engine = Engine.shared

    // (UserDefaults key, menu title, Features key path)
    private let toggles: [(String, String, WritableKeyPath<Features, Bool>)] = [
        ("tapToClick", "Tap to click", \.tapToClick),
        ("multiTap", "Double and triple tap", \.multiTap),
        ("tapDrag", "Tap, tap and drag", \.tapDrag),
        ("rightClick", "Two-finger tap = right click", \.rightClick),
        ("finderKeys", "Finder: Return opens, Delete goes back", \.finderKeys),
        ("raiseDoubleClick", "Raise double-click speed to 0.5 s", \.raiseDoubleClick),
    ]

    func applicationDidFinishLaunching(_ note: Notification) {
        defaults.register(defaults: Dictionary(uniqueKeysWithValues: toggles.map { ($0.0, true) }))
        for (key, _, path) in toggles { features[keyPath: path] = defaults.bool(forKey: key) }
        statusItem.button?.image = NSImage(systemSymbolName: "hand.tap", accessibilityDescription: "Tapwise")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        engine.start()
    }

    func applicationWillTerminate(_ note: Notification) { engine.shutdown() }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        menu.addItem(withTitle: "Tapwise \(version): \(statusText)", action: nil, keyEquivalent: "")
        if !AXIsProcessTrusted() {
            menu.addItem(item("Open Accessibility Settings…", #selector(openAccessibility)))
        }
        menu.addItem(.separator())
        for (i, t) in toggles.enumerated() {
            let it = item(t.1, #selector(toggleFeature(_:)))
            it.tag = i
            it.state = defaults.bool(forKey: t.0) ? .on : .off
            menu.addItem(it)
        }
        menu.addItem(.separator())
        menu.addItem(item(engine.paused ? "Resume" : "Pause", #selector(togglePause)))
        let login = item("Start at Login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(item("Quit Tapwise", #selector(quit), key: "q"))
    }

    private var statusText: String {
        switch engine.status {
        case .starting: return "starting…"
        case .running: return "on"
        case .paused: return "paused"
        case .needsAccessibility: return "needs Accessibility permission"
        case .otherCopyRunning: return "off: another copy or the old Python agent is running"
        case .noTrackpad: return "no trackpad found"
        }
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: key)
        it.target = self
        return it
    }

    @objc private func toggleFeature(_ sender: NSMenuItem) {
        let (key, _, path) = toggles[sender.tag]
        let on = !defaults.bool(forKey: key)
        defaults.set(on, forKey: key)
        features[keyPath: path] = on
        if path == \Features.finderKeys { engine.restartPressGuard() }
        if path == \Features.raiseDoubleClick && on { engine.raiseDoubleClickNow() }
    }

    @objc private func togglePause() { engine.paused.toggle() }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Start at Login"
            alert.informativeText = "\(error.localizedDescription)\n\nMove Tapwise to the Applications folder and try again, or add it under System Settings › General › Login Items."
            alert.runModal()
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    @objc private func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func quit() { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
