import AppKit
import SwiftUI
import TapwiseCore

// No @State in this file: the Command Line Tools lack SwiftUI's macro plugin,
// so view state lives in small ObservableObjects instead.
final class Box<T>: ObservableObject {
    @Published var value: T
    init(_ value: T) { self.value = value }
}

enum Page: String, CaseIterable, Identifiable {
    case general = "General", gestures = "Gestures", finder = "Finder & System", tryIt = "Try It", about = "About"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .gestures: return "hand.tap"
        case .finder: return "folder"
        case .tryIt: return "sparkles"
        case .about: return "info.circle"
        }
    }
}

struct RootView: View {
    @StateObject private var nav: Box<Page?>
    init(page: Page) { _nav = StateObject(wrappedValue: Box(page)) }

    var body: some View {
        NavigationSplitView {
            List(Page.allCases, selection: $nav.value) { p in
                Label(p.rawValue, systemImage: p.symbol).tag(p)
            }
            .navigationSplitViewColumnWidth(180)
        } detail: {
            // Native grouped forms (like System Settings): the system draws the
            // sections, so they follow light/dark, accent color and Liquid Glass.
            Group {
                switch nav.value ?? .general {
                case .general: GeneralPage(goTo: { nav.value = $0 })
                case .gestures: GesturesPage()
                case .finder: FinderPage()
                case .tryIt: TryItPage()
                case .about: AboutPage()
                }
            }
            .formStyle(.grouped)
            .navigationTitle((nav.value ?? .general).rawValue)
        }
        .frame(minWidth: 760, minHeight: 560)
    }
}

/// A feature row: its live demo, explanation and on/off switch.
struct FeatureRow<Demo: View>: View {
    let toggle: Toggle_
    @ViewBuilder let demo: Demo
    @AppStorage private var on: Bool

    init(_ toggle: Toggle_, @ViewBuilder demo: () -> Demo) {
        self.toggle = toggle
        self.demo = demo()
        _on = AppStorage(wrappedValue: true, toggle.key)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            demo.opacity(on ? 1 : 0.4)
            Toggle(isOn: Binding(get: { on }, set: { Prefs.set(toggle, $0) })) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(toggle.title, systemImage: toggle.symbol).font(.headline)
                    Text(toggle.detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .toggleStyle(.switch)
        }
        .padding(.vertical, 4)
    }
}

// MARK: General

struct GeneralPage: View {
    let goTo: (Page) -> Void
    final class Model: ObservableObject {
        @Published var status = StatusInfo.current
        @Published var granted = SetupCheck.accessibilityGranted
        @Published var tapToClickOff = !SetupCheck.macTapToClickOn
        @Published var draggingOff = !SetupCheck.macDraggingOn
        @Published var login = Prefs.startAtLogin
        @Published var paused = Engine.shared.paused
        var allSet: Bool { granted && tapToClickOff && draggingOff }
        func refresh() {
            status = StatusInfo.current
            granted = SetupCheck.accessibilityGranted
            tapToClickOff = !SetupCheck.macTapToClickOn
            draggingOff = !SetupCheck.macDraggingOn
            login = Prefs.startAtLogin
            paused = Engine.shared.paused
        }
    }
    @StateObject private var m = Model()
    private let refresh = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tapwise").font(.title2.bold())
                        Text("Instant, Windows-style tapping for your Mac trackpad.").foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 10) {
                    Circle().fill(Color(nsColor: m.status.color)).frame(width: 12, height: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(m.status.title).font(.headline)
                        Text(m.status.detail).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(m.paused ? "Resume" : "Pause") {
                        Engine.shared.paused.toggle()
                        m.paused = Engine.shared.paused
                    }
                }
            }

            Section {
                step(1, m.granted, "Allow Accessibility access",
                     "Tapwise needs it to send clicks. Already switched on? That entry is from an older copy: remove it with \u{2212}, then add Tapwise again.", "Open Settings") {
                    SetupCheck.open(SetupCheck.accessibilityPane)
                }
                step(2, m.tapToClickOff, "Turn off macOS \u{201C}Tap to click\u{201D}",
                     "Otherwise every tap clicks twice. Trackpad \u{203A} Point & Click.", "Open Trackpad") {
                    SetupCheck.open(SetupCheck.trackpadPane)
                }
                step(3, m.draggingOff, "Turn off \u{201C}Use trackpad for dragging\u{201D}",
                     "It delays every tap. Accessibility \u{203A} Pointer Control \u{203A} Trackpad Options.", "Open Pointer Control") {
                    SetupCheck.open(SetupCheck.pointerControlPane)
                }
                Toggle(isOn: Binding(get: { m.login }, set: { Prefs.setStartAtLogin($0); m.login = Prefs.startAtLogin })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Start Tapwise at login")
                        Text("Recommended, so tapping works right after you sign in.").font(.callout).foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
            } header: {
                Text("Setup")
            } footer: {
                Text(m.allSet ? "All set. Head to Try It to test your taps." : "These checks update live; no restart needed.")
                    .foregroundStyle(m.allSet ? Color.green : Color.secondary)
            }

            Section {
                HStack {
                    Button("See the Gestures") { goTo(.gestures) }
                    Button("Try It") { goTo(.tryIt) }.keyboardShortcut(.defaultAction)
                }
            }
        }
        .onReceive(refresh) { _ in m.refresh() }
    }

    private func step(_ n: Int, _ ok: Bool, _ title: String, _ detail: String, _ button: String,
                      action: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: ok ? "checkmark.circle.fill" : "\(n).circle")
                .font(.title3).foregroundStyle(ok ? Color.green : Color.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if ok { Text("Done").foregroundStyle(.secondary) } else { Button(button, action: action) }
        }
    }
}

// MARK: Gestures

struct GesturesPage: View {
    var body: some View {
        Form {
            Section {
                FeatureRow(Prefs.gestures[0]) { GestureDemo(kind: .tap) }
                FeatureRow(Prefs.gestures[1]) { GestureDemo(kind: .doubleTap) }
                FeatureRow(Prefs.gestures[2]) {
                    VStack(spacing: 8) {
                        GestureDemo(kind: .tapDrag)
                        GestureDemo(kind: .safeMove)
                    }
                }
                FeatureRow(Prefs.gestures[3]) { GestureDemo(kind: .rightClick) }
            } header: {
                Text("Watch each gesture, then switch off anything you don't want.")
            } footer: {
                Text("Pressing the trackpad down, scrolling, pinching and swiping stay exactly as macOS does them.")
            }
        }
    }
}

/// A looping animation of fingers on a trackpad. Runs only while visible.
struct GestureDemo: View {
    enum Kind { case tap, doubleTap, tapDrag, safeMove, rightClick }
    let kind: Kind

    private struct Touch { let start, end: Double; let fingers: Int; let x0, x1: Double }
    private struct Script {
        let cycle: Double, touches: [Touch], effect: (at: Double, text: String), caption: String
        var item: Double? = nil  // x of the draggable item, if any
        var dragTouch: Int? = nil  // the touch that carries the item
    }

    private var script: Script {
        switch kind {
        case .tap:
            return Script(cycle: 2.2, touches: [Touch(start: 0.6, end: 0.72, fingers: 1, x0: 0.5, x1: 0.5)],
                          effect: (0.72, "Click"), caption: "Tap")
        case .doubleTap:
            return Script(cycle: 2.6, touches: [Touch(start: 0.5, end: 0.6, fingers: 1, x0: 0.5, x1: 0.5),
                                                Touch(start: 0.75, end: 0.85, fingers: 1, x0: 0.5, x1: 0.5)],
                          effect: (0.85, "Double-click"), caption: "Tap, tap")
        case .tapDrag:
            return Script(cycle: 3.4, touches: [Touch(start: 0.4, end: 0.5, fingers: 1, x0: 0.28, x1: 0.28),
                                                Touch(start: 0.6, end: 2.3, fingers: 1, x0: 0.28, x1: 0.72)],
                          effect: (2.3, "Dropped instantly"), caption: "Tap, then touch at once and slide",
                          item: 0.28, dragTouch: 1)
        case .safeMove:
            return Script(cycle: 3.4, touches: [Touch(start: 0.4, end: 0.5, fingers: 1, x0: 0.28, x1: 0.28),
                                                Touch(start: 1.1, end: 2.5, fingers: 1, x0: 0.28, x1: 0.72)],
                          effect: (1.4, "Cursor moves, nothing dragged"), caption: "Tap, pause, then move",
                          item: 0.28)
        case .rightClick:
            return Script(cycle: 2.2, touches: [Touch(start: 0.6, end: 0.72, fingers: 2, x0: 0.5, x1: 0.5)],
                          effect: (0.72, "Right-click menu"), caption: "Two-finger tap")
        }
    }

    var body: some View {
        let s = script
        VStack(spacing: 4) {
            TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: s.cycle)
                Canvas { g, size in draw(s, t, g, size) }
            }
            .frame(width: 180, height: 104)
            Text(s.caption).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func progress(_ touch: Touch, _ t: Double) -> Double {
        // Fingers rest briefly before sliding, like a real drag.
        min(max((t - touch.start - 0.15) / max(touch.end - touch.start - 0.3, 0.01), 0), 1)
    }

    private func draw(_ s: Script, _ t: Double, _ g: GraphicsContext, _ size: CGSize) {
        let pad = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
        let padPath = Path(roundedRect: pad, cornerRadius: 12)
        g.fill(padPath, with: .color(.gray.opacity(0.12)))
        g.stroke(padPath, with: .color(.gray.opacity(0.35)), lineWidth: 1)
        let y = size.height * 0.64

        if let home = s.item {
            var x = home
            if let i = s.dragTouch {
                let d = s.touches[i]
                x = t < d.start ? d.x0 : t < d.end ? d.x0 + (d.x1 - d.x0) * progress(d, t) : d.x1
            }
            let rect = CGRect(x: size.width * x - 14, y: size.height * 0.2, width: 28, height: 22)
            g.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(.accentColor.opacity(0.85)))
            g.draw(Text("\u{265E}").font(.system(size: 15)).foregroundColor(.white), at: CGPoint(x: rect.midX, y: rect.midY))
        }

        for touch in s.touches {
            let spread = touch.fingers == 2 ? [-14.0, 14.0] : [0.0]
            if t >= touch.start && t < touch.end {
                let x = size.width * (touch.x0 + (touch.x1 - touch.x0) * progress(touch, t))
                for dx in spread {
                    let r = CGRect(x: x + dx - 10, y: y - 10, width: 20, height: 20)
                    g.fill(Path(ellipseIn: r), with: .color(.accentColor.opacity(0.9)))
                    g.stroke(Path(ellipseIn: r), with: .color(.white), lineWidth: 2)
                }
            } else if t >= touch.end && t < touch.end + 0.45 && touch.end - touch.start < 0.3 {
                let p = (t - touch.end) / 0.45
                let x = size.width * touch.x1
                for dx in spread {
                    let rad = 10 + 22 * p
                    let r = CGRect(x: x + dx - rad, y: y - rad, width: 2 * rad, height: 2 * rad)
                    g.stroke(Path(ellipseIn: r), with: .color(.accentColor.opacity(1 - p)), lineWidth: 2)
                }
            }
        }

        if t >= s.effect.at && t < s.effect.at + 0.9 {
            let a = 1 - max(0, (t - s.effect.at - 0.6) / 0.3)
            g.draw(Text(s.effect.text).font(.caption.bold()).foregroundColor(.primary.opacity(a)),
                   at: CGPoint(x: size.width / 2, y: 14))
        }
    }
}

// MARK: Finder & System

struct FinderPage: View {
    var body: some View {
        Form {
            Section {
                FeatureRow(Prefs.system[0]) {
                    VStack(alignment: .leading, spacing: 10) {
                        keyRow("\u{23CE}", "Return", "opens")
                        keyRow("\u{232B}", "Delete", "goes back")
                    }
                    .frame(width: 180)
                }
                FeatureRow(Prefs.system[1]) {
                    VStack(spacing: 4) {
                        Image(systemName: "timer").font(.system(size: 34)).foregroundStyle(Color.accentColor)
                        Text("0.5 s").font(.title3.bold())
                        Text("Windows default").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(width: 180)
                }
            } header: {
                Text("Small Windows habits that make a Mac feel familiar.")
            }

            Section {
                Toggle(isOn: Binding(get: { search.value }, set: { setSearch($0) })) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Tapwise search bar in Finder", systemImage: "magnifyingglass").font(.headline)
                        Text("Hides Finder's own search field and puts Tapwise's search bar in its place, at the top right of every Finder window. It searches the folder the window shows, by file name.")
                            .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .toggleStyle(.switch)
                VStack(alignment: .leading, spacing: 6) {
                    step("1", "Turn the switch on. Finder restarts once; your windows come back.")
                    step("2", "Click the bar, or press \u{2318}F in Finder, and type part of a file name.")
                    step("3", "\u{2191}\u{2193} pick a result, \u{23CE} shows it in Finder, double-click opens it, Esc closes.")
                    step("4", "The first search may ask to let Tapwise control Finder: allow it, so the bar knows which folder you're in.")
                }
                .font(.callout)
            } header: {
                Text("Search")
            } footer: {
                Text("Spotlight (\u{2318}Space) is not changed. Turning this off puts Finder's search field back where it was.")
            }
        }
    }

    @StateObject private var search = Box(features.finderSearch)

    private func setSearch(_ on: Bool) {
        let alert = NSAlert()
        alert.messageText = on ? "Replace Finder's search field?" : "Bring back Finder's search field?"
        alert.informativeText = "Finder restarts to apply this. Its open windows come back; anything being copied in Finder is interrupted."
        alert.addButton(withTitle: "Restart Finder")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Prefs.setFinderSearch(on)
        search.value = on
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(n).bold().foregroundStyle(Color.accentColor)
            Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func keyRow(_ glyph: String, _ name: String, _ action: String) -> some View {
        HStack(spacing: 8) {
            Text("\(glyph) \(name)")
                .font(.system(.body, design: .rounded).bold())
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.15)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray.opacity(0.4)))
            Text(action).foregroundStyle(.secondary)
        }
    }
}

// MARK: Try It

struct TryItPage: View {
    @StateObject private var log = Box<[(id: Int, symbol: String, text: String, fromTap: Bool)]>([])
    @StateObject private var counter = Box(0)

    var body: some View {
        Form {
            Section {
                Text("Tap anywhere \u{2022} double-tap \u{2022} two-finger tap \u{2022} tap-tap-drag the knight \u{2022} tap the knight, wait, then move the cursor: it must stay put.")
                    .foregroundStyle(.secondary)
                Playground { symbol, text, fromTap in
                    counter.value += 1
                    log.value.insert((counter.value, symbol, text, fromTap), at: 0)
                    if log.value.count > 6 { log.value.removeLast() }
                }
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } header: {
                Text("Use your trackpad on the board. Tapwise shows what it understood.")
            }
            Section("What Tapwise saw") {
                if log.value.isEmpty {
                    Text("Nothing yet. Give the board a tap.").foregroundStyle(.secondary)
                }
                ForEach(log.value, id: \.id) { e in
                    LabeledContent {
                        Text(e.fromTap ? "tap" : "physical press").foregroundStyle(e.fromTap ? Color.green : Color.secondary)
                    } label: {
                        Label(e.text, systemImage: e.symbol)
                    }
                }
            }
        }
    }
}

/// A small chess board that reports clicks, double-clicks, right-clicks and
/// drags, and whether they came from a Tapwise tap or a physical press.
struct Playground: NSViewRepresentable {
    let report: (String, String, Bool) -> Void
    func makeNSView(context: Context) -> PlaygroundView { PlaygroundView(report: report) }
    func updateNSView(_ view: PlaygroundView, context: Context) { view.report = report }
}

final class PlaygroundView: NSView {
    var report: (String, String, Bool) -> Void
    private var knight = CGPoint(x: 66, y: 110)  // centre of a square
    private var grab: CGPoint?
    private var moved = false
    private let square = 44.0

    init(report: @escaping (String, String, Bool) -> Void) {
        self.report = report
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        for col in 0..<Int(bounds.width / square) + 1 {
            for row in 0..<Int(bounds.height / square) + 1 {
                ((col + row) % 2 == 0 ? NSColor(srgbRed: 0.93, green: 0.85, blue: 0.71, alpha: 1)
                    : NSColor(srgbRed: 0.71, green: 0.53, blue: 0.39, alpha: 1)).setFill()
                NSRect(x: Double(col) * square, y: Double(row) * square, width: square, height: square).fill()
            }
        }
        let text = NSAttributedString(string: "\u{265E}", attributes: [.font: NSFont.systemFont(ofSize: 40),
                                                                   .foregroundColor: NSColor.black])
        let size = text.size()
        text.draw(at: CGPoint(x: knight.x - size.width / 2, y: knight.y - size.height / 2))
    }

    private func fromTap(_ e: NSEvent) -> Bool { e.cgEvent.map(Engine.isTapwiseEvent) ?? false }

    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil)
        let names = [1: ("cursorarrow.click", "Click"), 2: ("cursorarrow.click.2", "Double-click"),
                     3: ("text.alignleft", "Triple-click")]
        let n = names[min(e.clickCount, 3)] ?? names[1]!
        report(n.0, n.1, fromTap(e))
        grab = hypot(p.x - knight.x, p.y - knight.y) < 26 ? CGPoint(x: p.x - knight.x, y: p.y - knight.y) : nil
        moved = false
    }

    override func mouseDragged(with e: NSEvent) {
        guard let grab else { return }
        let p = convert(e.locationInWindow, from: nil)
        if !moved { report("hand.draw", "Dragging the knight", fromTap(e)) }
        moved = true
        knight = CGPoint(x: min(max(p.x - grab.x, 20), bounds.width - 20), y: min(max(p.y - grab.y, 20), bounds.height - 20))
        needsDisplay = true
    }

    override func mouseUp(with e: NSEvent) {
        if moved {
            // Snap to the square, like a real move.
            knight = CGPoint(x: (floor(knight.x / square) + 0.5) * square, y: (floor(knight.y / square) + 0.5) * square)
            needsDisplay = true
            report("checkmark.circle", "Dropped the moment you lifted", fromTap(e))
        }
        grab = nil
        moved = false
    }

    override func rightMouseDown(with e: NSEvent) {
        report("contextualmenu.and.cursorarrow", "Right-click", fromTap(e))
        let menu = NSMenu()
        menu.addItem(withTitle: "Right-click works", action: nil, keyEquivalent: "")
        NSMenu.popUpContextMenu(menu, with: e, for: self)
    }
}

// MARK: About

struct AboutPage: View {
    @StateObject private var rows = Box(Engine.shared.diagnostics())

    var body: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        Form {
            Section {
                HStack(spacing: 16) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tapwise").font(.title.bold())
                        Text("Version \(version) \u{00B7} free and open source (MIT)").foregroundStyle(.secondary)
                    }
                }
                Text("Tapwise makes your Mac trackpad tap like a Windows Precision Touchpad: instant clicks, double-taps that open folders, tap-tap-drag that drops the moment you lift, and two-finger right-click. Every timing was tuned on real touches, so tapping a chess piece and moving the cursor never drags it.")
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("GitHub Page") { NSWorkspace.shared.open(URL(string: repoURL)!) }
                    Button("Check for Updates") { NSWorkspace.shared.open(URL(string: "\(repoURL)/releases/latest")!) }
                    Button("Report a Problem") { NSWorkspace.shared.open(URL(string: "\(repoURL)/issues/new")!) }
                }
            }
            // Permission, devices and settings at a glance, for bug reports.
            Section {
                ForEach(rows.value.indices, id: \.self) { i in
                    LabeledContent(rows.value[i].0) { Text(rows.value[i].1).textSelection(.enabled) }
                }
                HStack {
                    Button("Refresh") { rows.value = Engine.shared.diagnostics() }
                    Button("Copy Diagnostics") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(rows.value.map { "\($0.0): \($0.1)" }.joined(separator: "\n"), forType: .string)
                    }
                }
            } header: {
                Text("Diagnostics")
            }
        }
    }
}
