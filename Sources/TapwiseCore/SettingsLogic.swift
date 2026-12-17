import Foundation

/// The LiftDrop window's pages.
public enum SettingsPage: String, CaseIterable {
    case trackpad = "Trackpad", finder = "Finder", liftDrop = "LiftDrop"

    /// The page saved last time. Unknown names (and the old page names, in case) map to a page.
    /// Nothing saved yet: Trackpad, where people try the gestures first.
    public init(stored: String?) {
        switch stored {
        case "Finder", "Finder & System", "Right-Click": self = .finder
        case "LiftDrop", "General", "About": self = .liftDrop
        default: self = .trackpad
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
