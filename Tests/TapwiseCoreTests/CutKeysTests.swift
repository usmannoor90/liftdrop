import CoreGraphics
import Testing
@testable import TapwiseCore

/// ⌘X / ⌘V in Finder: ⌘X becomes Copy and starts a cut; ⌘V after a cut becomes
/// ⌥⌘V (Finder's own Move Item Here). Only in a file view, never while typing.
struct CutKeysTests {
    private func r(_ letter: String, _ key: Int64, _ flags: CGEventFlags = .maskCommand,
                   fileView: Bool = true, pending: Bool = false, copyKey: Int64 = 8) -> CutRemap? {
        FinderKeys.cutPaste(letter: letter, keycode: key, flags: flags, fileView: fileView, cutPending: pending, copyKey: copyKey)
    }

    @Test func commandXCopiesAndStartsACut() {
        #expect(r("x", 7) == CutRemap(key: 8, flags: .maskCommand, action: .cut))
    }

    @Test func commandVMovesOnlyAfterACut() {
        #expect(r("v", 9, pending: true) == CutRemap(key: 9, flags: [.maskCommand, .maskAlternate], action: .paste))
        #expect(r("v", 9, pending: false) == nil, "a plain copy-paste stays a copy")
    }

    @Test func leftAloneWhileTypingOrWithOtherModifiers() {
        #expect(r("x", 7, fileView: false) == nil, "renaming or searching: normal text cut")
        #expect(r("v", 9, fileView: false, pending: true) == nil)
        #expect(r("x", 7, [.maskCommand, .maskShift]) == nil)
        #expect(r("v", 9, [.maskCommand, .maskAlternate], pending: true) == nil, "⌥⌘V is already a move")
        #expect(r("x", 7, []) == nil)
        #expect(r("c", 8) == nil)
    }

    @Test func followsTheKeyboardLayout() {
        // Dvorak: the X key is keycode 11 and C is keycode 34.
        #expect(r("x", 11, copyKey: 34) == CutRemap(key: 34, flags: .maskCommand, action: .cut))
        // No letter reported: fall back to the ANSI X and V positions.
        #expect(r("", 7)?.action == .cut)
        #expect(r("", 9, pending: true)?.action == .paste)
    }
}

struct CutEscTests {
    @Test func escCancelsACutInTheFileView() {
        #expect(FinderKeys.cancelsCut(keycode: 53, flags: [], fileView: true, cutPending: true))
        #expect(!FinderKeys.cancelsCut(keycode: 53, flags: [], fileView: true, cutPending: false), "nothing cut")
        #expect(!FinderKeys.cancelsCut(keycode: 53, flags: [], fileView: false, cutPending: true), "renaming: Esc ends the rename")
        #expect(!FinderKeys.cancelsCut(keycode: 53, flags: .maskCommand, fileView: true, cutPending: true))
        #expect(!FinderKeys.cancelsCut(keycode: 7, flags: [], fileView: true, cutPending: true))
    }
}
