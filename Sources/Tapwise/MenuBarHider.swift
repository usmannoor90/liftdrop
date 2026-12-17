import AppKit
import TapwiseCore

/// The ‹ divider: icons ⌘-dragged to its left are hidden; a click shows them for a while.
final class MenuBarHider: NSObject {
    static let shared = MenuBarHider()
    static let key = "hideIcons"

    private var item: NSStatusItem?
    private var state = IconHider()

    static var on: Bool { UserDefaults.standard.bool(forKey: key) }

    /// Turns the divider on or off. `reveal` starts with icons showing, so the user can arrange them.
    func apply(reveal: Bool = false) {
        guard Self.on else {
            if let item { NSStatusBar.system.removeStatusItem(item) }  // every icon comes back
            item = nil
            return
        }
        guard item == nil else { return }
        let it = NSStatusBar.system.statusItem(withLength: IconHider.shown)
        it.autosaveName = "LiftDropDivider"  // keeps the user's ⌘-dragged spot
        it.button?.target = self
        it.button?.action = #selector(clicked)
        it.button?.toolTip = "LiftDrop: click to show or hide menu bar icons"
        it.button?.imagePosition = .imageOnly
        it.button?.alignment = .right
        (it.button?.cell as? NSButtonCell)?.imageScaling = .scaleNone
        item = it
        state = IconHider()
        if reveal { _ = state.reveal() }
        // Wait a beat: the item has no position until the bar lays it out.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.layout() }
    }

    @objc private func clicked() {
        if state.hidden {
            let t = state.reveal()
            DispatchQueue.main.asyncAfter(deadline: .now() + IconHider.rehideAfter) { [weak self] in
                if self?.state.rehide(token: t) == true { self?.layout() }
            }
        } else {
            state.hide()
        }
        layout()
    }

    private func layout() {
        guard let item, let button = item.button else { return }
        let image = NSImage(systemSymbolName: state.hidden ? "chevron.compact.left" : "chevron.compact.right",
                            accessibilityDescription: state.hidden ? "Show menu bar icons" : "Hide menu bar icons")
        image?.isTemplate = true
        button.image = image
        guard state.hidden, let window = button.window, let screen = window.screen ?? NSScreen.main else {
            item.length = IconHider.shown
            return
        }
        // Right after launch the bar hasn't placed the item yet: its window is 0 pt tall. Try again shortly.
        guard window.frame.height > 0 else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.layout() }
            return
        }
        // Status items sit right of the notch; without one, start from the screen's left edge.
        let leftLimit = screen.auxiliaryTopRightArea?.minX ?? screen.frame.minX
        fit(IconHider.hiddenLength(dividerMaxX: window.frame.maxX, leftLimit: leftLimit), tries: 6)
    }

    /// macOS 27 parks an item that doesn't fit off screen, which would leave the user no divider to click.
    /// So check after layout, and shrink until it stays on screen, or give up showing everything.
    private func fit(_ length: Double, tries: Int) {
        guard let item else { return }
        item.length = length
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, self.state.hidden, let window = item.button?.window else { return }
            let onScreen = NSScreen.screens.contains { $0.frame.intersects(window.frame) }
            if onScreen { return }
            if tries > 0 { self.fit(length * 0.75, tries: tries - 1) } else { item.length = IconHider.shown }
        }
    }
}
