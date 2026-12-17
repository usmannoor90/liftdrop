import AppKit
import ApplicationServices
import SwiftUI
import TapwiseCore

// Child-process trust check used by the engine (see trustedInFreshProcess).
if CommandLine.arguments.contains("--ax-trusted") { exit(AXIsProcessTrusted() ? 0 : 1) }

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let engine = Engine.shared
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ note: Notification) {
        Self.retireOldCopy()
        Prefs.load()
        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        updateIcon()
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.updateIcon() }
        engine.start()
        RightClickActions.shared.start()
        CutBoard.shared.start()
        // First launch, or something still needs doing: open Get Started.
        if !UserDefaults.standard.bool(forKey: "welcomed") || !SetupCheck.allGood {
            UserDefaults.standard.set(true, forKey: "welcomed")
            open(SetupCheck.allGood ? nil : .getStarted)
        }
    }

    /// 2.2.0 renamed Tapwise to LiftDrop. An old Tapwise.app (same app id) would still
    /// launch at login and keep its Finder extension registered, so quit it and move
    /// it to the Trash (recoverable). Settings and permissions belong to the app id and stay.
    private static func retireOldCopy() {
        let me = Bundle.main.bundleURL.standardizedFileURL
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
        where app.bundleURL?.standardizedFileURL != me && app.bundleURL?.lastPathComponent == "Tapwise.app" {
            app.terminate()
        }
        for dir in ["/Applications", NSHomeDirectory() + "/Applications"] {
            let old = URL(fileURLWithPath: dir).appendingPathComponent("Tapwise.app")
            // A shortcut to this app (the README's Start at Login fix) is not an old copy.
            // Paths, not URLs: the app's own URL ends in "/", so the URLs never compare equal.
            guard old.resolvingSymlinksInPath().path != me.resolvingSymlinksInPath().path,
                  Bundle(url: old)?.bundleIdentifier == Bundle.main.bundleIdentifier else { continue }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/pluginkit")
            p.arguments = ["-r", old.appendingPathComponent("Contents/PlugIns/TapwiseFinder.appex").path]
            try? p.run(); p.waitUntilExit()
            NSWorkspace.shared.recycle([old]) { _, _ in }
        }
    }

    // Opening the app again from Finder or Launchpad shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        open(nil)
        return false
    }

    func applicationWillTerminate(_ note: Notification) { engine.shutdown() }

    private func updateIcon() {
        let symbol = engine.paused ? "hand.raised.slash" : StatusInfo.needsAttention ? "exclamationmark.triangle" : "hand.tap"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "LiftDrop")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = "LiftDrop: \(StatusInfo.current.title)"
    }

    // MARK: Window

    private func open(_ page: SettingsPage?) {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: RootView(page: page)))
            w.identifier = SettingsPage.windowID
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.setContentSize(NSSize(width: 820, height: 640))
            w.isReleasedWhenClosed = false
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) {
                [weak self] _ in
                self?.window = nil  // frees the SwiftUI views and their animations
                NSApp.setActivationPolicy(.accessory)  // back to menu-bar only
            }
            w.center()
            window = w
        } else {
            window?.contentViewController = NSHostingController(rootView: RootView(page: page))
        }
        window?.title = (page ?? .last).rawValue  // the page's name, as Apple's guidelines ask
        NSApp.setActivationPolicy(.regular)  // Dock icon and Cmd-Tab while the window is open
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        actions.removeAll()
        let header = NSMenuItem()
        header.view = headerView(StatusInfo.current)
        menu.addItem(header)

        var fixes: [NSMenuItem] = []
        if !SetupCheck.accessibilityGranted {
            fixes.append(item("Allow LiftDrop in \(SetupCheck.permissionName)\u{2026}", "Required to send clicks", "lock.shield") {
                SetupCheck.open(SetupCheck.accessibilityPane)
            })
        }
        if SetupCheck.macTapToClickOn {
            fixes.append(item("Turn Off macOS Tap to Click\u{2026}", "Otherwise every tap clicks twice", "exclamationmark.triangle") {
                SetupCheck.open(SetupCheck.trackpadPane)
            })
        }
        if SetupCheck.macDraggingOn {
            fixes.append(item("Turn Off \u{201C}Use Trackpad for Dragging\u{201D}\u{2026}", "It delays every tap", "exclamationmark.triangle") {
                SetupCheck.open(SetupCheck.pointerControlPane)
            })
        }
        if !fixes.isEmpty {
            menu.addItem(.separator())
            menu.addItem(sectionHeader("Needs Your Attention"))
            fixes.forEach(menu.addItem)
        }

        menu.addItem(.separator())
        let openItem = item("Open LiftDrop\u{2026}", nil, "macwindow") { [weak self] in self?.open(nil) }
        openItem.keyEquivalent = ","
        menu.addItem(openItem)
        menu.addItem(item("Try Your Gestures\u{2026}", nil, "sparkles") { [weak self] in self?.open(.tryIt) })

        menu.addItem(.separator())
        menu.addItem(sectionHeader("Quick Switches"))
        for t in Prefs.all where t.key != "cutPill" {
            let it = item(t.title, nil, t.symbol) { Prefs.set(t, !UserDefaults.standard.bool(forKey: t.key)) }
            it.state = UserDefaults.standard.bool(forKey: t.key) ? .on : .off
            it.isEnabled = !engine.paused
            menu.addItem(it)
        }

        menu.addItem(.separator())
        menu.addItem(item(engine.paused ? "Resume LiftDrop" : "Pause LiftDrop", nil,
                          engine.paused ? "play.circle" : "pause.circle") { [weak self] in
            self?.engine.paused.toggle()
            self?.updateIcon()
        })
        let login = item("Start at Login", nil, "power") { Prefs.setStartAtLogin(!Prefs.startAtLogin) }
        login.state = Prefs.startAtLogin ? .on : .off
        menu.addItem(login)
        menu.addItem(item("About LiftDrop", nil, "info.circle") { [weak self] in self?.open(.about) })
        menu.addItem(.separator())
        let quit = item("Quit LiftDrop", nil, nil) { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    /// Status block at the top: colored dot, headline, one line of detail.
    private func headerView(_ s: StatusInfo) -> NSView {
        let dot = NSView()
        dot.wantsLayer = true
        dot.layer?.backgroundColor = s.color.cgColor
        dot.layer?.cornerRadius = 5
        dot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([dot.widthAnchor.constraint(equalToConstant: 10),
                                     dot.heightAnchor.constraint(equalToConstant: 10)])
        let title = NSTextField(labelWithString: s.title)
        title.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        let detail = NSTextField(labelWithString: s.detail)
        detail.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        detail.textColor = .secondaryLabelColor
        let text = NSStackView(views: [title, detail])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 2
        let row = NSStackView(views: [dot, text])
        row.alignment = .centerY
        row.spacing = 8
        row.edgeInsets = NSEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        row.frame.size = NSSize(width: max(row.fittingSize.width, 300), height: row.fittingSize.height)
        return row
    }

    private func sectionHeader(_ title: String) -> NSMenuItem {
        if #available(macOS 14, *) { return .sectionHeader(title: title) }
        let it = NSMenuItem(title: title.uppercased(), action: nil, keyEquivalent: "")
        it.isEnabled = false
        return it
    }

    private var actions: [() -> Void] = []

    private func item(_ title: String, _ detail: String?, _ symbol: String?, _ action: @escaping () -> Void) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: #selector(run(_:)), keyEquivalent: "")
        it.target = self
        it.tag = actions.count
        actions.append(action)
        if let symbol { it.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        if let detail {
            if #available(macOS 14.4, *) { it.subtitle = detail } else { it.toolTip = detail }
        }
        return it
    }

    @objc private func run(_ sender: NSMenuItem) { actions[sender.tag]() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
