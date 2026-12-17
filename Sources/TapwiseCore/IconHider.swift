/// Menu bar hider: a divider that widens to push the icons on its left out of the bar.
/// Click shows them; they hide again after `rehideAfter` seconds.
public struct IconHider {
    /// Width of the divider while icons show.
    public static let shown: Double = 14
    public static let rehideAfter: Double = 10

    public private(set) var hidden = true
    /// Bumped on every reveal, so a timer from an earlier reveal can't hide a later one early.
    public private(set) var token = 0

    public init() {}

    public mutating func reveal() -> Int {
        hidden = false
        token += 1
        return token
    }

    public mutating func hide() { hidden = true }

    /// The re-hide timer fired. Hides only if no newer reveal happened since.
    public mutating func rehide(token t: Int) -> Bool {
        guard t == token, !hidden else { return false }
        hidden = true
        return true
    }

    /// Hidden width: fill from the left limit to the divider's right edge, so the divider's chevron
    /// stays in place. On macOS 27 an item wider than the room left is parked off screen instead.
    public static func hiddenLength(dividerMaxX: Double, leftLimit: Double) -> Double {
        max(shown, dividerMaxX - leftLimit)
    }
}
