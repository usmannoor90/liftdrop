# Settings Window Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Regroup LiftDrop's six-page window into three pages (Trackpad, Finder, LiftDrop) with a setup banner on every page and full accessibility.

**Architecture:** Keep `NavigationSplitView`, `FeatureRow`, `GestureDemo`, `RightClickPage` and `Playground`; move their sections into three page views. The two pieces of logic (which page to reopen, which setup problems to show) go in `TapwiseCore` so they're unit-tested; the views stay in `Sources/Tapwise`.

**Tech Stack:** Swift 5.9, SwiftUI (macOS 13+), Swift Testing. No new dependencies.

**Spec:** docs/superpowers/specs/2026-12-17-settings-window-design.md

## Global Constraints

- No `@State` anywhere: the Command Line Tools lack SwiftUI's macro plugin (MainWindow.swift:5). Use `Box` / `ObservableObject`, `@StateObject`, `@AppStorage`, `@Environment`.
- No new features or settings, none removed: all 8 toggles in `Prefs.gestures` + `Prefs.system`, Start at Login, Pause/Resume, the three setup checks, updates, diagnostics and the whole right-click builder stay reachable.
- macOS 13 floor: no APIs newer than macOS 13 without `if #available`.
- Native look: `Form` with `.formStyle(.grouped)`, system colors and text styles only; no fixed text heights.
- Changes apply at once (no Save button).
- Page names exactly: "Trackpad", "Finder", "LiftDrop".

## Review Focus

1. Someone who used "Raise double-click speed" (in today's Finder & System page) must find it: it moves to Trackpad, next to the double-tap row.
2. Cut and paste toggles (`finderCut`, `cutPill`) live today inside `RightClickPage`'s `CutSection`; they must appear once, on Finder, not twice.
3. A stored last page from the old six-page build ("Gestures", "Try It", "About", "Right-Click"…) must reopen the matching new page, not crash or open blank. (Test in Task 1.)
4. The setup banner must disappear when all three checks pass, and must not show Start at Login (that's a preference, not a problem). (Test in Task 1.)
5. With Reduce Motion on, `GestureDemo` must draw one still frame, and the Try It `Playground` must still work.

---

### Task 1: Page and setup-problem logic in TapwiseCore

**Files:**
- Create: `Sources/TapwiseCore/SettingsLogic.swift`
- Test: `Tests/TapwiseCoreTests/SettingsLogicTests.swift`

**Interfaces:**
- Produces: `public enum SettingsPage: String, CaseIterable { case trackpad = "Trackpad", finder = "Finder", liftDrop = "LiftDrop" }` with `public init(stored: String?)`;
  `public enum SetupIssue: CaseIterable { case accessibility, macTapToClick, macDragging }`;
  `public func setupIssues(granted: Bool, macTapToClickOn: Bool, macDraggingOn: Bool) -> [SetupIssue]`.

- [ ] **Step 1: Write the failing tests**

```swift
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
```

- [ ] **Step 2: Run, expect FAIL** — `swift test --filter SettingsLogicTests` → "cannot find 'SettingsPage' in scope".
- [ ] **Step 3: Implement** the three declarations above in `SettingsLogic.swift`. A fresh install (nil) opens Trackpad, where people try the gestures first.
- [ ] **Step 4: Run, expect PASS** — `swift test` → all pass (127).
- [ ] **Step 5: Commit** — `git add Sources/TapwiseCore/SettingsLogic.swift Tests/TapwiseCoreTests/SettingsLogicTests.swift && git commit -m "Settings: page and setup-problem logic"`

### Task 2: Three pages

**Files:**
- Modify: `Sources/Tapwise/MainWindow.swift` (replace `Page`, `RootView`, `GeneralPage`, `GesturesPage`, `FinderPage`, `TryItPage`, `AboutPage` with three pages), `Sources/Tapwise/RightClickPage.swift` (move `CutSection` out of `RightClickPage.body`, make it non-private), `Sources/Tapwise/main.swift` (`open(_:)` callers)

**Interfaces:**
- Consumes: `SettingsPage`, `SettingsPage(stored:)` from Task 1.
- Produces: `struct TrackpadPage: View`, `struct FinderSettingsPage: View`, `struct LiftDropPage: View`; `RootView(page: SettingsPage?)` (nil = last viewed); UserDefaults key `"settingsPage"` holding `SettingsPage.rawValue`.

- [ ] **Step 1:** Delete `enum Page`; `RootView` lists `SettingsPage.allCases` with symbols `hand.tap` (Trackpad), `folder` (Finder), `gearshape` (LiftDrop); title = page name; on selection change write `"settingsPage"`.
- [ ] **Step 2: Trackpad** = one `Form`: Section of the 4 `Prefs.gestures` `FeatureRow`s with today's demos, then `Prefs.system[1]` (raise double-click speed) with its timer demo; then the Try It sections (pad + "What LiftDrop saw" log) from `TryItPage`; footer "Pressing the trackpad down, scrolling, pinching and swiping stay exactly as macOS does them."
- [ ] **Step 3: Finder** = `Prefs.system[0]` (Finder keys) row, `CutSection()` (holds `finderCut`, `cutPill`), then the `RightClickPage` sections. `RightClickPage.body` no longer contains `CutSection` (Review Focus 2).
- [ ] **Step 4: LiftDrop** = status + Pause/Resume, Start at Login, Updates (`UpdateRow`), About text and links, Diagnostics (from today's `GeneralPage` and `AboutPage`). The three numbered setup steps are removed from here: Task 3's banner shows them.
- [ ] **Step 5: main.swift:** "Open LiftDrop…" → `open(nil)` with key equivalent `","`; "Try Your Gestures…" → `.trackpad`; "About LiftDrop" → `.liftDrop`; first launch and Dock reopen → `open(nil)`.
- [ ] **Step 6: Verify** — `swift build` OK; `swift test` all pass; `scripts/build-app.sh`, open `dist/LiftDrop.app`, click each page; tick off every item in Global Constraints' "stay reachable" list.
- [ ] **Step 7: Commit** — `git commit -am "Settings: three pages"`

### Task 3: Setup banner on every page

**Files:**
- Modify: `Sources/Tapwise/MainWindow.swift`

**Interfaces:**
- Consumes: `SetupIssue`, `setupIssues(granted:macTapToClickOn:macDraggingOn:)` from Task 1; `SetupCheck.accessibilityGranted`, `.macTapToClickOn`, `.macDraggingOn`, `.open(_:)` and the three pane constants (Prefs.swift).
- Produces: `struct SetupBanner: View` placed as the first `Section` of all three pages.

- [ ] **Step 1:** `SetupBanner` refreshes once a second (like today's `GeneralPage.Model`), renders nothing when `setupIssues(...)` is empty, else one row per issue with today's titles, explanations and buttons ("Open Settings", "Open Trackpad", "Open Pointer Control"), orange `exclamationmark.triangle.fill` icon.
- [ ] **Step 2: Verify** — build the app; turn macOS Tap to click on in System Settings: the banner shows that one row on every page within ~1 s; turn it off: the banner goes.
- [ ] **Step 3: Commit** — `git commit -am "Settings: setup banner on every page"`

### Task 4: Accessibility

**Files:**
- Modify: `Sources/Tapwise/MainWindow.swift`, `Sources/Tapwise/RightClickPage.swift`

- [ ] **Step 1: FeatureRow** — the Toggle gets `.accessibilityLabel(toggle.title)` and `.accessibilityHint(toggle.detail)`; the demo gets `.accessibilityHidden(true)`; the row `.accessibilityElement(children: .contain)`.
- [ ] **Step 2: GestureDemo** — `@Environment(\.accessibilityReduceMotion)`: when on, draw one frame at `t = s.effect.at` (shows the result) instead of the `TimelineView` loop.
- [ ] **Step 3: SetupBanner rows, status row, keyRow** — each row `.accessibilityElement(children: .combine)` so VoiceOver reads title and explanation together; buttons keep their own labels.
- [ ] **Step 4: RightClickPage** — every icon-only button gets an `.accessibilityLabel` (grep `Image(systemName:` inside `Button`); the reorder/drag list works with arrow keys and has "Move up"/"Move down" accessibility actions if it doesn't already.
- [ ] **Step 5: Verify by hand** on the built app: VoiceOver (⌘F5) reaches and toggles every switch on all three pages; Tab moves through every control; Reduce Motion (System Settings › Accessibility › Display) stops the demos; Larger Text (Accessibility › Display › Text size) doesn't clip text.
- [ ] **Step 6: Commit** — `git commit -am "Settings: VoiceOver, keyboard and Reduce Motion"`

### Task 5: Docs and release notes

**Files:**
- Modify: `README.md`, `CHANGELOG.md`, `docs/media/settings-*.png` (replace the five with `settings-trackpad.png`, `settings-finder.png`, `settings-liftdrop.png`)

- [ ] **Step 1:** Screenshot the three pages from the built app (window only); update README image references and any text naming the old pages (`grep -n "settings-\|General\|Gestures page\|Try It\|Finder & System" README.md DEVELOPERS.md docs/index.html`), including the website's screenshot references.
- [ ] **Step 2:** CHANGELOG `[Unreleased]` → `### Changed`: "The LiftDrop window has three pages (Trackpad, Finder, LiftDrop) instead of six, shows setup problems at the top of every page, and works with VoiceOver, the keyboard and Reduce Motion."
- [ ] **Step 3: Verify** — `swift test` passes; README images load on the branch's GitHub page.
- [ ] **Step 4: Commit** — `git commit -am "README and CHANGELOG for the new settings window"`
