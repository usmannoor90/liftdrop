import CoreGraphics
import Testing
@testable import TapwiseCore

/// The cut pill stays out of full-screen apps: a full-screen window is exactly the size of the display.
struct FullScreenTests {
    let display = CGRect(x: 0, y: 0, width: 1512, height: 982)

    @Test func aWindowAsBigAsTheDisplayIsFullScreen() {
        #expect(isFullScreen([(layer: 0, pid: 7, bounds: display)], pid: 7, display: display))
    }

    @Test func zoomedWindowsOtherAppsAndOverlaysAreNot() {
        let zoomed = CGRect(x: 0, y: 33, width: 1512, height: 949)  // below the menu bar
        #expect(!isFullScreen([(layer: 0, pid: 7, bounds: zoomed)], pid: 7, display: display))
        #expect(!isFullScreen([(layer: 0, pid: 8, bounds: display)], pid: 7, display: display), "another app's window")
        #expect(!isFullScreen([(layer: 25, pid: 7, bounds: display)], pid: 7, display: display), "an overlay above windows")
    }
}
