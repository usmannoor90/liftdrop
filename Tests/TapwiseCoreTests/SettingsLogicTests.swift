import Testing
@testable import TapwiseCore

struct SettingsLogicTests {
    @Test func storedPageMapsEveryKnownName() {
        for p in SettingsPage.allCases { #expect(SettingsPage(stored: p.rawValue, setupDone: true) == p) }
        #expect(SettingsPage(stored: "Trackpad", setupDone: true) == .tapping)
        #expect(SettingsPage(stored: "Gestures", setupDone: true) == .tapping)
        #expect(SettingsPage(stored: "Finder", setupDone: true) == .rightClickMenu)
        #expect(SettingsPage(stored: "Finder & System", setupDone: true) == .rightClickMenu)
        #expect(SettingsPage(stored: "LiftDrop", setupDone: true) == .general)
        #expect(SettingsPage(stored: "About", setupDone: true) == .about)
        #expect(SettingsPage(stored: "Get Started", setupDone: true) == .general, "2.4-2.8: merged into General")
        #expect(SettingsPage(stored: nil, setupDone: false) == .general)
        #expect(SettingsPage(stored: "garbage", setupDone: false) == .general)
        #expect(SettingsPage(stored: nil, setupDone: true) == .tapping)
    }

    @Test func generalIsFirst() {
        #expect(SettingsGroup.allCases.first?.pages == [.general])
    }

    @Test func groupsCoverEveryPageOnce() {
        #expect(SettingsGroup.allCases.flatMap(\.pages) == SettingsPage.allCases)
    }

    @Test func setupIssuesListOnlyWhatsWrongInOrder() {
        #expect(setupIssues(granted: true, macTapToClickOn: false, macDraggingOn: false).isEmpty)
        #expect(setupIssues(granted: false, macTapToClickOn: true, macDraggingOn: true) == [.accessibility, .macTapToClick, .macDragging])
        #expect(setupIssues(granted: true, macTapToClickOn: false, macDraggingOn: true) == [.macDragging])
    }
}
