import Testing
@testable import TapwiseCore

struct SettingsLogicTests {
    @Test func storedPageMapsOldAndNewNames() {
        #expect(SettingsPage(stored: "Finder") == .finder)
        #expect(SettingsPage(stored: "LiftDrop") == .liftDrop)
        #expect(SettingsPage(stored: "Gestures") == .trackpad)
        #expect(SettingsPage(stored: "Try It") == .trackpad)
        #expect(SettingsPage(stored: "General") == .liftDrop)
        #expect(SettingsPage(stored: "About") == .liftDrop)
        #expect(SettingsPage(stored: "Right-Click") == .finder)
        #expect(SettingsPage(stored: "Finder & System") == .finder)
        #expect(SettingsPage(stored: nil) == .trackpad)
        #expect(SettingsPage(stored: "garbage") == .trackpad)
    }

    @Test func setupIssuesListOnlyWhatsWrongInOrder() {
        #expect(setupIssues(granted: true, macTapToClickOn: false, macDraggingOn: false).isEmpty)
        #expect(setupIssues(granted: false, macTapToClickOn: true, macDraggingOn: true) == [.accessibility, .macTapToClick, .macDragging])
        #expect(setupIssues(granted: true, macTapToClickOn: false, macDraggingOn: true) == [.macDragging])
    }
}
