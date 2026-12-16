import AppKit
import Carbon.HIToolbox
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self?.clear() }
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

/// The pill at the top of the screen, hanging from the notch on Macs that have one.
final class CutPill {
    private var panel: NSPanel?

    func show(_ urls: [URL]) {
        guard let screen = NSScreen.main else { return }
        let notch = screen.safeAreaInsets.top
        let size = NSSize(width: 360, height: notch + 56)
        let top = notch > 0 ? screen.frame.maxY : screen.visibleFrame.maxY - 6
        let frame = NSRect(x: screen.frame.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height)
        let p = panel ?? {
            let p = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.level = .statusBar
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
            p.hidesOnDeactivate = false
            return p
        }()
        p.contentView = NSHostingView(rootView: CutPillView(urls: urls, notch: notch, flat: notch > 0))
        p.setFrame(frame, display: true)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.18; p.animator().alphaValue = 1 }
        panel = p
    }

    func hide() {
        guard let p = panel else { return }
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.15; p.animator().alphaValue = 0 }) { p.orderOut(nil) }
    }
}

private struct CutPillView: View {
    let urls: [URL]
    let notch: CGFloat
    let flat: Bool  // the top edge meets the notch

    var body: some View {
        let what = urls.count == 1 ? "\u{201C}\(urls[0].lastPathComponent)\u{201D}" : "\(urls.count) items"
        HStack(spacing: 10) {
            Image(systemName: "scissors").font(.system(size: 15, weight: .semibold)).foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text("Cut \(what)").font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                Text("Press \u{2318}V in a folder, or right-click \u{2192} Paste Here").font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 4)
            Button { CutBoard.shared.clear() } label: {
                Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(.white.opacity(0.6))
            }
            .buttonStyle(.plain).help("Cancel the cut").accessibilityLabel("Cancel the cut")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, notch)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: flat ? 0 : 22, bottomLeadingRadius: 22,
                                   bottomTrailingRadius: 22, topTrailingRadius: flat ? 0 : 22)
                .fill(.black))
    }
}
