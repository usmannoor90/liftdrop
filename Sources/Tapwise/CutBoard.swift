import AppKit
import Carbon.HIToolbox
import QuickLookThumbnailing
import SwiftUI
import TapwiseCore

/// What is cut, from ⌘X or the right-click menu's Cut. The files sit on the
/// clipboard (as with Copy), so ⌘V in Finder becomes its own Move Item Here, and
/// right-click Paste Here moves them too. Cut files get a scissors badge in Finder
/// and a pill at the top of the screen says what is waiting.
final class CutBoard: ObservableObject {
    static let shared = CutBoard()
    @Published private(set) var items: [URL] = []
    private var clipboardCount = 0
    private var watch: Timer?
    private let pill = CutPill()

    func start() {
        finderCutHandler = { [weak self] action in
            switch action {
            case .cut:
                // ⌘C just reached Finder: give it a moment to put the files on the clipboard.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self?.takeFromClipboard() }
            case .paste:
                // Finder is moving them now (with its own progress and Undo).
                self?.pasted()
            }
        }
        updateCopyKey()
        DistributedNotificationCenter.default().addObserver(
            forName: .init(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main
        ) { [weak self] _ in self?.updateCopyKey() }
        post()
    }

    /// Right-click Cut: put the files on the clipboard so ⌘V moves them as well.
    func cut(_ urls: [URL]) {
        guard !urls.isEmpty else { return clear() }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(urls as [NSURL])
        set(urls)
    }

    /// Hands the cut items over for right-click Paste Here, and forgets them.
    func takeForPaste() -> [URL] {
        let all = items
        clear()
        return all
    }

    /// After ⌘V: Finder moves the files. Say so once they have left, or just
    /// fade out if Finder is still busy (a big copy, or asking about a name clash).
    private func pasted() {
        let moving = items
        items = []
        cutPending = false
        watch?.invalidate()
        post()
        var tries = 0
        watch = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] t in
            tries += 1
            if !moving.contains(where: { FileManager.default.fileExists(atPath: $0.path) }) {
                t.invalidate(); self?.pill.moved(moving.count)
            } else if tries > 20 {
                t.invalidate(); self?.pill.hide()
            }
        }
    }

    /// Right-click Paste Here finished.
    func movedByPasteHere(_ count: Int) { if count > 0 { pill.moved(count) } }

    func clear() {
        guard !items.isEmpty || cutPending else { return }
        set([])
    }

    private func takeFromClipboard() {
        let urls = NSPasteboard.general.readObjects(forClasses: [NSURL.self],
                                                    options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        set(urls)
    }

    private func set(_ urls: [URL]) {
        items = urls
        cutPending = !urls.isEmpty
        clipboardCount = NSPasteboard.general.changeCount
        post()
        watch?.invalidate()
        if urls.isEmpty {
            pill.hide()
        } else {
            if features.cutPill { pill.show(urls) }
            // Copying something else, or the files moving away, ends the cut.
            watch = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                guard let self else { return }
                if NSPasteboard.general.changeCount != self.clipboardCount
                    || !self.items.contains(where: { FileManager.default.fileExists(atPath: $0.path) }) {
                    self.clear()
                }
            }
        }
    }

    /// Tells the Finder extension, for its badges and "Paste N Items Here".
    private func post() {
        DistributedNotificationCenter.default().postNotificationName(
            .init(RCNames.cutChanged), object: rcCutMessage(items), userInfo: nil, deliverImmediately: true)
    }

    /// ⌘X sends ⌘C to Finder: find where C is on the current keyboard layout.
    private func updateCopyKey() {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return }
        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
        data.withUnsafeBytes { buf in
            guard let layout = buf.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return }
            for code in 0..<UInt16(128) {
                var dead: UInt32 = 0, length = 0
                var chars = [UniChar](repeating: 0, count: 4)
                UCKeyTranslate(layout, code, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                               OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &length, &chars)
                if length == 1, chars[0] == UniChar(("c" as Character).asciiValue!) {
                    copyKeycode = Int64(code)
                    return
                }
            }
        }
    }
}

/// The pill at the top of the screen, hanging from the notch on Macs that have
/// one. It shows only while Finder is in front, with previews of the cut files.
final class CutPill {
    private let model = PillModel()
    private var panel: NSPanel?
    private var hideLater: DispatchWorkItem?

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.update() }
    }

    func show(_ urls: [URL]) {
        hideLater?.cancel()
        model.moved = nil
        model.urls = urls
        model.previews = urls.prefix(3).map { NSWorkspace.shared.icon(forFile: $0.path) }
        for (i, url) in urls.prefix(3).enumerated() {  // real previews for photos, PDFs and the like
            let req = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 64, height: 64),
                                                   scale: NSScreen.main?.backingScaleFactor ?? 2, representationTypes: .thumbnail)
            QLThumbnailGenerator.shared.generateBestRepresentation(for: req) { [weak self] rep, _ in
                guard let image = rep?.nsImage else { return }
                DispatchQueue.main.async {
                    guard let self, self.model.urls.first == urls.first, i < self.model.previews.count else { return }
                    self.model.previews[i] = image
                }
            }
        }
        update()
    }

    /// The paste finished: a green check, then the pill tucks away.
    func moved(_ count: Int) {
        model.moved = count
        if model.previews.isEmpty { model.previews = [NSWorkspace.shared.icon(for: .item)] }
        present(true)
        let w = DispatchWorkItem { [weak self] in self?.hide() }
        hideLater = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: w)
    }

    func hide() {
        hideLater?.cancel()
        model.urls = []
        model.moved = nil
        present(false)
    }

    private func update() {
        let finder = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder"
        present(model.moved != nil || (finder && !model.urls.isEmpty))
    }

    /// Slides down out of the top of the screen, and back up.
    private func present(_ visible: Bool) {
        guard let screen = NSScreen.main else { return }
        let notch = screen.safeAreaInsets.top
        let size = NSSize(width: 380, height: notch + 64)
        let top = notch > 0 ? screen.frame.maxY : screen.visibleFrame.maxY - 6
        let shown = NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height)
        let tucked = shown.offsetBy(dx: 0, dy: size.height * 0.6)
        let p = panel ?? makePanel(shown)
        panel = p
        if visible {
            if !p.isVisible { p.setFrame(tucked, display: false); p.alphaValue = 0; p.orderFrontRegardless() }
            model.flat = notch > 0
            NSAnimationContext.runAnimationGroup { c in
                c.duration = 0.28
                c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1.1)  // a little spring
                p.animator().setFrame(shown, display: true)
                p.animator().alphaValue = 1
            }
        } else if p.isVisible {
            NSAnimationContext.runAnimationGroup({ c in
                c.duration = 0.2
                p.animator().setFrame(tucked, display: true)
                p.animator().alphaValue = 0
            }) { p.orderOut(nil) }
        }
    }

    private func makePanel(_ frame: NSRect) -> NSPanel {
        let p = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        p.hidesOnDeactivate = false
        p.contentView = NSHostingView(rootView: CutPillView(model: model))
        return p
    }
}

final class PillModel: ObservableObject {
    @Published var urls: [URL] = []
    @Published var previews: [NSImage] = []
    @Published var moved: Int?
    @Published var flat = true  // the top edge meets the notch
}

struct CutPillView: View {
    @ObservedObject var model: PillModel

    var body: some View {
        let notch = NSScreen.main?.safeAreaInsets.top ?? 0
        HStack(spacing: 12) {
            stack
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
            }
            Spacer(minLength: 4)
            if model.moved == nil {
                Button { CutBoard.shared.clear() } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 17)).foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(.plain).help("Cancel the cut").accessibilityLabel("Cancel the cut")
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, notch)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: model.flat ? 0 : 24, bottomLeadingRadius: 24,
                                   bottomTrailingRadius: 24, topTrailingRadius: model.flat ? 0 : 24)
                .fill(.black))
        .animation(.spring(duration: 0.3), value: model.moved)
    }

    /// Up to three previews, fanned like a small pile of cards; a green check once moved.
    private var stack: some View {
        ZStack {
            ForEach(Array(model.previews.enumerated().reversed()), id: \.offset) { i, image in
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit)
                    .frame(width: 34, height: 34)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .rotationEffect(.degrees(Double(i) * 8 - 4))
                    .offset(x: CGFloat(i) * 7, y: CGFloat(-i) * 2)
            }
            .opacity(model.moved == nil ? 1 : 0.35)
            if model.moved != nil {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white, .green).transition(.scale.combined(with: .opacity))
            } else {
                Image(systemName: "scissors.circle.fill").font(.system(size: 15))
                    .foregroundStyle(.white, .orange).offset(x: 16, y: 13)
            }
        }
        .frame(width: 48, height: 44)
    }

    private var title: String {
        if let n = model.moved { return n == 1 ? "Moved 1 item" : "Moved \(n) items" }
        return model.urls.count == 1 ? "Cut \u{201C}\(model.urls[0].lastPathComponent)\u{201D}" : "Cut \(model.urls.count) items"
    }

    private var subtitle: String {
        model.moved != nil ? "Press \u{2318}Z in Finder to undo"
            : "Press \u{2318}V in any folder to move \(model.urls.count == 1 ? "it" : "them") there"
    }
}
