import Foundation

/// The LiftDrop window's pages, one job each. The raw value is the sidebar title.
public enum SettingsPage: String, CaseIterable {
    case getStarted = "Get Started"
    case tapping = "Tapping", dragging = "Dragging", rightClick = "Right-Click", tryIt = "Try It"
    case keys = "Keys", cutPaste = "Cut & Paste", rightClickMenu = "Right-Click Menu"
    case general = "General", about = "About & Help"

    /// The page saved last time, with the 2.0–2.7 page names mapped to their nearest page.
    /// Nothing saved: Get Started until setup is done, then Tapping.
    public init(stored: String?, setupDone: Bool) {
        if let stored, let page = SettingsPage(rawValue: stored) { self = page; return }
        switch stored {
        case "Trackpad", "Gestures": self = .tapping
        case "Finder", "Finder & System": self = .rightClickMenu
        case "LiftDrop": self = .general
        case "About": self = .about
        default: self = setupDone ? .tapping : .getStarted
        }
    }
}

/// The sidebar's headings, in order. Get Started sits on top with no heading.
public enum SettingsGroup: String, CaseIterable {
    case start = "", trackpad = "Trackpad", finder = "Finder", liftDrop = "LiftDrop"

    public var pages: [SettingsPage] {
        switch self {
        case .start: return [.getStarted]
        case .trackpad: return [.tapping, .dragging, .rightClick, .tryIt]
        case .finder: return [.keys, .cutPaste, .rightClickMenu]
        case .liftDrop: return [.general, .about]
        }
    }
}

/// Something in macOS that stops LiftDrop working well, in the order to fix it.
public enum SetupIssue: CaseIterable { case accessibility, macTapToClick, macDragging }

public func setupIssues(granted: Bool, macTapToClickOn: Bool, macDraggingOn: Bool) -> [SetupIssue] {
    SetupIssue.allCases.filter {
        switch $0 {
        case .accessibility: return !granted
        case .macTapToClick: return macTapToClickOn
        case .macDragging: return macDraggingOn
        }
    }
}
