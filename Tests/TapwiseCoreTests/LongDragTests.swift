import CoreGraphics
import Testing
@testable import TapwiseCore

extension Engine_ {
    /// Holding a key keeps a tap-tap-drag going while the finger is off the trackpad.
    @Suite struct LongDragTests {
        /// Tap, then drag and lift with the key held.
        private func carry(_ f: Fake, _ g: Gestures) {
            f.frames(g, 1, 0.08); f.gap(0.1)
            f.dragKey = true
            f.frames(g, 1, 0.4, move: (80, 0), travel: 0.2)
        }

        @Test func liftKeepsDraggingUntilTheKeyIsReleased() {
            let f = Fake(), g = f.install()
            carry(f, g)
            f.gap(0.5); f.fireTimers()
            #expect(f.ev == TAP + ["Ldown1", "drag"], "still held with no finger down")
            f.frames(g, 1, 0.4, move: (80, 0), travel: 0.2)
            f.gap(0.5); f.fireTimers()
            #expect(f.ev == TAP + ["Ldown1", "drag"], "second stroke is the same drag")
            f.dragKey = false
            f.fireTimers()
            #expect(f.ev == TAP + DRAG)
            f.fireTimers()
            #expect(f.ev == TAP + DRAG, "released once")
            #expect(!g.isDragging && !anyDragActive())
        }
        @Test func keyReleasedMidStrokeDropsOnLift() {
            #expect(run { f, g in
                carry(f, g); f.gap(0.3)
                f.dragKey = false
                f.frames(g, 1, 0.4, move: (80, 0), travel: 0.2); f.fireTimers()
            } == TAP + DRAG)
        }
        @Test func heldKeyCannotHoldTheButtonForever() {
            let f = Fake(), g = f.install()
            carry(f, g)
            f.gap(KEEP_DRAG_MAX_SECONDS - 1); f.fireTimers()
            #expect(g.isDragging)
            f.gap(2); f.fireTimers()
            #expect(f.ev == TAP + DRAG && !g.isDragging)
        }
        @Test func secondFingerDrops() {
            #expect(run { f, g in carry(f, g); f.gap(0.3); f.frames(g, 2, 0.4, travel: 0.2); f.fireTimers() } == TAP + DRAG)
        }
        @Test func pauseOrSleepDrops() {
            #expect(run { f, g in carry(f, g); g.reset(); f.fireTimers() } == TAP + DRAG)
        }
        @Test func watchdogLeavesACarriedDragAlone() {
            let f = Fake(), g = f.install()
            carry(f, g)
            stateLock.lock(); gestures = [UnsafeMutableRawPointer(bitPattern: 1)!: g]; stateLock.unlock()
            reattachRequested = false
            f.gap(STALE_TOUCH_SECONDS + 1)
            endStaleTouches()
            #expect(g.isDragging && !reattachRequested)
            g.reset()
            stateLock.lock(); gestures = [:]; stateLock.unlock()
        }
        @Test func mouseUseDoesNotReattachDuringACarriedDrag() {
            let f = Fake(), g = f.install()
            carry(f, g)
            stateLock.lock(); gestures = [UnsafeMutableRawPointer(bitPattern: 1)!: g]; stateLock.unlock()
            reattachRequested = false
            lastFrameAny = f.T
            env.secondsSincePointerInput = { 0.1 }  // a mouse scrolls or moves the cursor
            f.gap(NO_FRAMES_REATTACH_SECONDS + 1)
            #expect(needsReattach(f.T, 0) == nil, "no finger down is normal here; reattaching would drop the item")
            g.reset()
            #expect(needsReattach(f.T, 0) != nil, "checked again once the drag is over")
            stateLock.lock(); gestures = [:]; stateLock.unlock()
        }
        @Test func keyAloneNeverDrags() {
            #expect(run { f, g in f.dragKey = true; f.frames(g, 1, 0.08); f.fireTimers() } == TAP)
            #expect(run { f, g in f.dragKey = true; f.frames(g, 1, 0.4, move: (80, 0), travel: 0.2) } == [])
        }
    }

    @Suite struct ChoiceTests {
        @Test func defaultsAreTheMeasuredValuesAndListed() {
            for c in Choice.all { #expect(c.options.contains { $0.value == c.standard }, "\(c.key)") }
            let d = Features()
            #expect(d.dragWindow == DRAG_ARM_WINDOW && d.doubleTapGap == DOUBLE_TAP_MAX_GAP && d.typingGuard == TYPING_COOLDOWN)
            #expect(CGEventFlags(rawValue: UInt64(d.keepDragKey)) == .maskSecondaryFn)
        }
        @Test func ourEventsCarryEveryKeepDraggingKey() {
            // macOS takes the modifier state from the last event, ours included: a key
            // missing from our drags reads as released and the item drops (seen with fn).
            for o in Choice.keepDragKey.options { #expect(POSTED_FLAGS.contains(CGEventFlags(rawValue: UInt64(o.value))), "\(o.label)") }
        }
        @Test func unknownStoredValueFallsBack() {
            for c in Choice.all {
                #expect(c.valid(-5) == c.standard && c.valid(nil) == c.standard)
                for o in c.options { #expect(c.valid(o.value) == o.value) }
            }
        }
        @Test func relaxedDragTimingAcceptsALaterTouch() {
            let late = { (f: Fake, g: Gestures) in
                f.frames(g, 1, 0.08); f.gap(0.17); f.frames(g, 1, 0.4, move: (80, 0), travel: 0.2)
            }
            #expect(run(late) == TAP)
            #expect(run { f, g in features.dragWindow = 0.20; late(f, g) } == TAP + DRAG)
        }
        @Test func slowDoubleTapAndTypingGuard() {
            let two = { (f: Fake, g: Gestures) in f.frames(g, 1, 0.08); f.gap(0.33); f.frames(g, 1, 0.08) }
            #expect(run(two) == TAP + TAP)
            #expect(run { f, g in features.doubleTapGap = 0.48; two(f, g) } == DOUBLE)
            #expect(run { f, g in features.typingGuard = 0; f.key = 0.01; f.frames(g, 1, 0.08) } == TAP)
        }
    }
}
