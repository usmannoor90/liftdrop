# Menu Bar Hider Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A divider status item that hides the menu-bar icons to its left and shows them again on click (quick reveal), behind one off-by-default switch.

**Architecture:** Pure sizing and timer logic in `TapwiseCore/IconHider.swift`, tested. A small `MenuBarHider` class in the app owns the divider `NSStatusItem`, and `AppDelegate` creates or removes it from the pref.

**Tech Stack:** Swift 5.9 SwiftPM, AppKit `NSStatusItem`, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-17-menu-bar-hider-design.md`

## Global Constraints
- macOS 13+. No `@State` (no macro plugin): use `ObservableObject`/`@StateObject` as `GeneralPage` does.
- Pref key `hideIcons`, default **off**.
- Settings-window edit stays small (one toggle on `GeneralPage`), because `settings-redesign` is reworking that window.
- Shown divider width 14 pt; re-hide after 10 s.

## Review Focus
- The divider is parked off screen after widening (seen on 27.3 at 2000 pt): it must fall back to the shown width, so the user can always click it. Pinned by `hiddenLengthNeverExceedsRoom` and checked in the app on the next run loop.
- A stale 10 s timer from an earlier reveal: it must not hide early after a re-reveal. Pinned by `staleRehideIgnored`.
- The divider ⌘-dragged right of everything: widening must not push the divider itself off. Hidden width is measured from the divider's own right edge, so the chevron stays on screen.
- Turning the switch off while icons are hidden: the item is removed, and every icon comes back.
- A display change (external monitor): it's re-measured on every hide.

---

### Task 1: IconHider logic

**Files:** Create `Sources/TapwiseCore/IconHider.swift`; Test `Tests/TapwiseCoreTests/IconHiderTests.swift`

**Produces:** `public struct IconHider { public static let shown: Double = 14; public static let rehideAfter: Double = 10; public private(set) var hidden: Bool; public private(set) var token: Int; public mutating func reveal() -> Int; public mutating func hide(); public mutating func rehide(token: Int) -> Bool; public static func hiddenLength(dividerMaxX: Double, leftLimit: Double) -> Double }`

- [ ] Tests: `revealThenToggleHides`, `staleRehideIgnored` (reveal → t1, hide, reveal → t2; `rehide(token: t1)` is false and stays shown; `rehide(token: t2)` is true and hidden), `hiddenLengthFillsToLeftLimit` (maxX 1200, limit 700 → 500), `hiddenLengthNeverExceedsRoom` (limit ≥ maxX → `shown`).
- [ ] Run `swift test --filter IconHider` and see it fail. Implement. Run it and see it pass. Commit.

### Task 2: Divider in the app, the switch, and the docs

**Files:** Create `Sources/Tapwise/MenuBarHider.swift`; Modify `Sources/Tapwise/main.swift`, `Sources/Tapwise/MainWindow.swift` (GeneralPage toggle), `Sources/Tapwise/Prefs.swift` (`hideIcons` getter/setter), `README.md`, `CHANGELOG.md`.

**Consumes:** `IconHider`.

- [ ] `MenuBarHider`: `statusItem(withLength: IconHider.shown)`, `autosaveName = "LiftDropDivider"`, chevron `chevron.compact.left`/`right` drawn right-aligned, click toggles, timer calls `rehide(token:)`. On hide, `leftLimit` = `screen.auxiliaryTopRightArea?.minX` on notched screens, else `screen.frame.minX`. After setting the width, check on the next run loop: if `button.window.frame.minY` is off the screen, set the width back to `shown`.
- [ ] `AppDelegate`: create it after `statusItem` exists (so it sits to the left of LiftDrop's icon) when `Prefs.hideIcons`; `Prefs.setHideIcons` creates or removes it.
- [ ] GeneralPage: a toggle "Hide menu bar icons", with the detail line "⌘-drag icons left of the ‹ divider to hide them. Click it to show them for 10 seconds."
- [ ] README section, CHANGELOG `[Unreleased]` → Added. Then `swift build`, `swift test`, and commit.

### Task 3: Check on the user's Mac, then the PR
- [ ] Signed build (`scripts/build-app.sh` with the P12 env), run it, turn the switch on, ⌘-drag two icons left, and confirm they hide, reveal and re-hide. Then switch frontmost to an app with long menus and confirm the divider stays clickable.
- [ ] Push `menubar-hider` and open the PR (no Claude lines). Don't merge it.
