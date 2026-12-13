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
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch nav.value ?? .general {
                    case .general: GeneralPage(goTo: { nav.value = $0 })
                    case .gestures: GesturesPage()
                    case .finder: FinderPage()
                    case .tryIt: TryItPage()
                    case .about: AboutPage()
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 760, minHeight: 560)
    }
}

// MARK: Building blocks

struct PageTitle: View {
    let title: String, subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.largeTitle.bold())
            Text(subtitle).foregroundStyle(.secondary)
        }
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08)))
    }
}

/// A feature with its live demo, explanation and on/off switch.
struct FeatureCard<Demo: View>: View {
    let toggle: Toggle_
    @ViewBuilder let demo: Demo
    @AppStorage private var on: Bool

    init(_ toggle: Toggle_, @ViewBuilder demo: () -> Demo) {
        self.toggle = toggle
        self.demo = demo()
        _on = AppStorage(wrappedValue: true, toggle.key)
    }

    var body: some View {
        Card {
            HStack(alignment: .center, spacing: 18) {
                demo.opacity(on ? 1 : 0.4)
                VStack(alignment: .leading, spacing: 6) {
                    Label(toggle.title, systemImage: toggle.symbol).font(.headline)
                    Text(toggle.detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: Binding(get: { on }, set: { Prefs.set(toggle, $0) }))
                    .toggleStyle(.switch).labelsHidden()
            }
        }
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
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
            PageTitle(title: "Tapwise", subtitle: "Instant, Windows-style tapping for your Mac trackpad.")
        }

        Card {
            HStack(spacing: 12) {
                Circle().fill(Color(nsColor: m.status.color)).frame(width: 14, height: 14)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.status.title).font(.title3.bold())
                    Text(m.status.detail).foregroundStyle(.secondary)
                }
                Spacer()
                Button(m.paused ? "Resume" : "Pause") {
                    Engine.shared.paused.toggle()
                    m.paused = Engine.shared.paused
                }
            }
        }

        Text("Setup").font(.title2.bold()).padding(.top, 4)
        Card {
            VStack(alignment: .leading, spacing: 14) {
                step(1, m.granted, "Allow Accessibility access",
                     "Tapwise needs it to send clicks. Switch Tapwise on in the list.", "Open Settings") {
                    SetupCheck.open(SetupCheck.accessibilityPane)
                }
                Divider()
                step(2, m.tapToClickOff, "Turn off macOS \u{201C}Tap to click\u{201D}",
                     "Otherwise every tap clicks twice. Trackpad \u{203A} Point & Click.", "Open Trackpad") {
                    SetupCheck.open(SetupCheck.trackpadPane)
                }
                Divider()
                step(3, m.draggingOff, "Turn off \u{201C}Use trackpad for dragging\u{201D}",
                     "It delays every tap. Accessibility \u{203A} Pointer Control \u{203A} Trackpad Options.", "Open Pointer Control") {
                    SetupCheck.open(SetupCheck.pointerControlPane)
                }
                Divider()
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: m.login ? "checkmark.circle.fill" : "4.circle")
                        .font(.title2).foregroundStyle(m.login ? Color.green : Color.secondary).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Start Tapwise at login").fontWeight(.medium)
                        Text("Recommended, so tapping works right after you sign in.").font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(get: { m.login }, set: { Prefs.setStartAtLogin($0); m.login = Prefs.startAtLogin }))
                        .toggleStyle(.switch).labelsHidden()
                }
            }
        }
        Text(m.granted && m.tapToClickOff && m.draggingOff
             ? "All set. Head to Try It to test your taps."
             : "These checks update live; no restart needed.")
            .foregroundStyle(m.granted && m.tapToClickOff && m.draggingOff ? Color.green : Color.secondary)
        HStack {
            Button("See the gestures") { goTo(.gestures) }
            Button("Try it") { goTo(.tryIt) }.keyboardShortcut(.defaultAction)
        }
        .onReceive(refresh) { _ in m.refresh() }
    }

    private func step(_ n: Int, _ ok: Bool, _ title: String, _ detail: String, _ button: String,
                      action: @escaping () -> Void) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: ok ? "checkmark.circle.fill" : "\(n).circle")
                .font(.title2).foregroundStyle(ok ? Color.green : Color.orange).frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if ok { Text("Done").foregroundStyle(.green) } else { Button(button, action: action) }
        }
    }
}

// MARK: Gestures

struct GesturesPage: View {
    var body: some View {
        PageTitle(title: "Gestures", subtitle: "Watch each gesture, then switch off anything you don't want.")
        FeatureCard(Prefs.gestures[0]) { GestureDemo(kind: .tap) }
        FeatureCard(Prefs.gestures[1]) { GestureDemo(kind: .doubleTap) }
        FeatureCard(Prefs.gestures[2]) {
            VStack(spacing: 8) {
                GestureDemo(kind: .tapDrag)
                GestureDemo(kind: .safeMove)
            }
        }
        FeatureCard(Prefs.gestures[3]) { GestureDemo(kind: .rightClick) }
        Card {
            Label("Pressing the trackpad down, scrolling, pinching and swiping stay exactly as macOS does them.",
                  systemImage: "info.circle").foregroundStyle(.secondary)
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
        PageTitle(title: "Finder & System", subtitle: "Small Windows habits that make a Mac feel familiar.")
        FeatureCard(Prefs.system[0]) {
            VStack(alignment: .leading, spacing: 10) {
                keyRow("\u{23CE}", "Return", "opens")
                keyRow("\u{232B}", "Delete", "goes back")
            }
            .frame(width: 180)
        }
        FeatureCard(Prefs.system[1]) {
            VStack(spacing: 4) {
                Image(systemName: "timer").font(.system(size: 34)).foregroundStyle(Color.accentColor)
                Text("0.5 s").font(.title3.bold())
                Text("Windows default").font(.caption).foregroundStyle(.secondary)
            }
            .frame(width: 180)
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
        PageTitle(title: "Try It", subtitle: "Use your trackpad on the board. Tapwise shows what it understood.")
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Tap anywhere \u{2022} double-tap \u{2022} two-finger tap \u{2022} tap-tap-drag the knight \u{2022} tap the knight, wait, then move the cursor: it must stay put.")
                    .font(.callout).foregroundStyle(.secondary)
                Playground { symbol, text, fromTap in
                    counter.value += 1
                    log.value.insert((counter.value, symbol, text, fromTap), at: 0)
                    if log.value.count > 6 { log.value.removeLast() }
                }
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        Card {
            VStack(alignment: .leading, spacing: 8) {
                Text("What Tapwise saw").font(.headline)
                if log.value.isEmpty {
                    Text("Nothing yet. Give the board a tap.").foregroundStyle(.secondary)
                }
                ForEach(log.value, id: \.id) { e in
                    HStack {
                        Image(systemName: e.symbol).frame(width: 22).foregroundStyle(Color.accentColor)
                        Text(e.text)
                        Spacer()
                        Text(e.fromTap ? "tap" : "press").font(.caption)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(e.fromTap ? Color.green.opacity(0.2) : Color.gray.opacity(0.2)))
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
    var body: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            VStack(alignment: .leading, spacing: 4) {
                Text("Tapwise").font(.largeTitle.bold())
                Text("Version \(version)").foregroundStyle(.secondary)
                Text("Free and open source (MIT license).").foregroundStyle(.secondary)
            }
        }
        Card {
            Text("Tapwise makes your Mac trackpad tap like a Windows Precision Touchpad: instant clicks, double-taps that open folders, tap-tap-drag that drops the moment you lift, and two-finger right-click. Every timing was tuned on real touches so tapping a chess piece and moving the cursor never drags it.")
                .fixedSize(horizontal: false, vertical: true)
        }
        DiagnosticsCard()
        HStack {
            Button("GitHub Page") { NSWorkspace.shared.open(URL(string: repoURL)!) }
            Button("Check for Updates") { NSWorkspace.shared.open(URL(string: "\(repoURL)/releases/latest")!) }
            Button("Report a Problem") { NSWorkspace.shared.open(URL(string: "\(repoURL)/issues/new")!) }
        }
    }
}

/// The Python script's `--check`, in the window: permission, devices, settings.
struct DiagnosticsCard: View {
    @StateObject private var rows = Box(Engine.shared.diagnostics())

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Diagnostics").font(.headline)
                    Spacer()
                    Button("Refresh") { rows.value = Engine.shared.diagnostics() }
                    Button("Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(rows.value.map { "\($0.0): \($0.1)" }.joined(separator: "\n"), forType: .string)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                    ForEach(rows.value.indices, id: \.self) { i in
                        GridRow {
                            Text(rows.value[i].0).foregroundStyle(.secondary)
                            Text(rows.value[i].1).textSelection(.enabled)
                        }
                    }
                }
                .font(.system(.callout, design: .monospaced))
            }
        }
    }
}
