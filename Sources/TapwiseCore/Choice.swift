import CoreGraphics

/// A setting with a few named values, shown as a pop-up menu. The standard value
/// is whatever Features starts with.
public struct Choice {
    public let key: String, title: String, detail: String, symbol: String
    public let options: [(label: String, value: Double)]
    let path: WritableKeyPath<Features, Double>

    public var standard: Double { Features()[keyPath: path] }
    var current: Double { features[keyPath: path] }
    /// The stored value if it's one we offer, else the standard one.
    public func valid(_ stored: Double?) -> Double {
        options.contains { $0.value == stored } ? stored! : standard
    }
    public func apply(_ stored: Double?) { features[keyPath: path] = valid(stored) }

    public static let doubleTap = Choice(
        key: "doubleTapGap", title: "Double-tap speed",
        detail: "How long TouchSnap waits for the next tap. Choose Slow if your double-taps often count as two single taps.",
        symbol: "timer",
        options: [("Fast", 0.28), ("Normal", DOUBLE_TAP_MAX_GAP), ("Slow", 0.48)], path: \.doubleTapGap)
    public static let typing = Choice(
        key: "typingGuard", title: "Ignore taps while typing",
        detail: "Taps this soon after a key press don\u{2019}t click, so a palm can\u{2019}t move the text cursor. Turn it off if you tap right after typing, as in games.",
        symbol: "keyboard",
        options: [("Off", 0), ("Normal (0.3 s)", TYPING_COOLDOWN), ("Long (0.6 s)", 0.6)], path: \.typingGuard)
    public static let dragTiming = Choice(
        key: "dragWindow", title: "Time to start a drag",
        detail: "How soon after the tap your finger must be back down. Choose a longer time if drags only start sometimes. With a longer time, moving the cursor right after a tap can drag by accident.",
        symbol: "stopwatch",
        options: [("Normal", DRAG_ARM_WINDOW), ("Relaxed", 0.20), ("Very relaxed", 0.25)], path: \.dragWindow)
    public static let keepDragKey = Choice(
        key: "keepDragKey", title: "Keep dragging while you hold",
        detail: "For long drags: hold this key and lift, and the item stays with the cursor. Put your finger back down to carry on, and let go of the key to drop. Apps see the key too: \u{2325} makes Finder copy.",
        symbol: "arrow.left.and.right",
        options: [("Off", 0), ("fn (\u{1F310})", flag(.maskSecondaryFn)), ("\u{21E7} Shift", flag(.maskShift)),
                  ("\u{2325} Option", flag(.maskAlternate)), ("\u{2318} Command", flag(.maskCommand))], path: \.keepDragKey)
    public static let all = [doubleTap, typing, dragTiming, keepDragKey]

    private static func flag(_ f: CGEventFlags) -> Double { Double(f.rawValue) }
}
