import Testing
@testable import TapwiseCore

struct IconHiderTests {
    @Test func revealThenToggleHides() {
        var h = IconHider()
        #expect(h.hidden)
        _ = h.reveal()
        #expect(!h.hidden)
        h.hide()
        #expect(h.hidden)
    }

    @Test func staleRehideIgnored() {
        var h = IconHider()
        let t1 = h.reveal()
        h.hide()
        let t2 = h.reveal()
        let stale = h.rehide(token: t1)
        #expect(!stale, "the first reveal's timer must not hide the second reveal early")
        #expect(!h.hidden)
        let fresh = h.rehide(token: t2)
        #expect(fresh)
        #expect(h.hidden)
    }

    @Test func hiddenLengthFillsToLeftLimit() {
        #expect(IconHider.hiddenLength(dividerMaxX: 1200, leftLimit: 700) == 500)
    }

    @Test func hiddenLengthNeverExceedsRoom() {
        #expect(IconHider.hiddenLength(dividerMaxX: 700, leftLimit: 700) == IconHider.shown)
        #expect(IconHider.hiddenLength(dividerMaxX: 600, leftLimit: 700) == IconHider.shown)
    }
}
