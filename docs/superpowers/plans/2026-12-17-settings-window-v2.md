# Settings Window v2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ten one-job pages under grouped sidebar headings, a shared page template with "How to use it" tips, a Get Started checklist, and a website and README that follow the same groups.

**Architecture:** Page list, grouping and old-name mapping live in `TapwiseCore` (tested). The SwiftUI views split the existing page bodies into one view per page, wrapped in one `PageScaffold`. No setting is added or removed.

**Tech Stack:** Swift 6 / SwiftUI on macOS 13+, Swift Testing, static HTML for `docs/`.

**Spec:** `docs/superpowers/specs/2026-12-17-settings-window-v2-design.md`

## Global Constraints
- macOS 13 floor; no `@State` (use `Box<T>` + `@StateObject`); native `Form` with `.formStyle(.grouped)`.
- Every existing setting appears on exactly one page; none is added or removed.
- Tips are 2–3 short numbered steps.
- `swift test` passes; CHANGELOG `[Unreleased]` and README updated.

## Review Focus
- An upgrading user whose saved page is "Trackpad" / "Finder" / "LiftDrop" (2.7.0) or an older name: they land on the nearest new page (tested in Task 1).
- A first launch with setup unfinished opens Get Started; with setup done it opens Tapping (tested in Task 1 via `SettingsPage.initial`).
- Setup breaks later (permission removed): the sidebar badge shows the count on every page, without a restart (checked by hand in Task 3).
- Larger Text: the header and tips wrap, nothing is clipped (checked by hand in Task 4).
- VoiceOver reads the tips as one group and the badge as "N setup steps left" (Task 4).

---

### Task 1: Page model

**Files:** Modify `Sources/TapwiseCore/SettingsLogic.swift`, `Tests/TapwiseCoreTests/SettingsLogicTests.swift`

**Interfaces — Produces:**
- `enum SettingsPage: String, CaseIterable { getStarted, tapping, dragging, rightClick, tryIt, keys, cutPaste, rightClickMenu, general, about }`. Raw values are the sidebar titles: "Get Started", "Tapping", "Dragging", "Right-Click", "Try It", "Keys", "Cut & Paste", "Right-Click Menu", "General", "About & Help".
- `enum SettingsGroup: String, CaseIterable { start = "", trackpad = "Trackpad", finder = "Finder", liftDrop = "LiftDrop" }`, with `var pages: [SettingsPage]`.
- `SettingsPage.init(stored: String?, setupDone: Bool)`.

- [ ] **Step 1: Replace the page test** with `storedPageMapsEveryKnownName`:
  - every raw value maps to itself;
  - "Trackpad", "Gestures" → `.tapping`;
  - "Finder", "Right-Click" (old meaning), "Finder & System" → `.rightClickMenu`;
  - "LiftDrop" → `.general`;
  - "About" → `.about`;
  - nil or "garbage" with `setupDone: false` → `.getStarted`;
  - nil with `setupDone: true` → `.tapping`.

  Also add `groupsCoverEveryPageOnce`: `SettingsGroup.allCases.flatMap(\.pages)` equals `SettingsPage.allCases`.
- [ ] **Step 2: Run `swift test`.** Expected: compile failure, because there's no `.tapping` yet.
- [ ] **Step 3: Implement.** "Right-Click" was 2.6's menu-builder page, so it maps to `.rightClickMenu`, and the new Right-Click page's raw value "Right-Click" must win in that one case. **Ruling:** old values are checked first only for names that aren't current raw values. A stored "Right-Click" therefore opens the new gesture page, which is acceptable: both pages are one click apart.
- [ ] **Step 4: Run `swift test`.** Expected: all tests pass.
- [ ] **Step 5: Commit** "Settings v2: page model".

### Task 2: Page template and the ten pages

**Files:** Modify `Sources/Tapwise/MainWindow.swift`, `Sources/Tapwise/RightClickPage.swift`, `Sources/Tapwise/main.swift`

**Interfaces — Consumes:** Task 1. **Produces:** `PageScaffold<Content: View>(page: SettingsPage, summary: String, tips: [String], @ViewBuilder content:)`, and one view per page.

- [ ] **Step 1: `PageScaffold`.** A `Form`:
  - first, a header `Section` with the page symbol (large), the title (`.title2.bold()`) and the summary (`.secondary`), combined for VoiceOver;
  - then `content`;
  - then, if `tips` isn't empty, a "How to use it" `Section` with numbered `Text` rows, `.accessibilityElement(children: .combine)`.
- [ ] **Step 2: Split the bodies.**
  - Tapping: gestures[0], [1], system[1] rows.
  - Dragging: gestures[2] (tapDrag and safeMove demos).
  - Right-Click: gestures[3].
  - Try It: the Playground and log sections, with no tips.
  - Keys: system[0] with `FinderKeysDemo`.
  - Cut & Paste: `CutSection`.
  - Right-Click Menu: `RightClickPage`'s builder sections, minus the keys and cut sections.
  - General: status/Pause, login, Updates.
  - About & Help: about text, links, Diagnostics.

  Make `FinderKeysDemo` and `CutSection` internal.
- [ ] **Step 3: `RootView`.**
  - The sidebar `List` iterates over `SettingsGroup.allCases`, with a `Section(group.rawValue)` for each, skipping the header when it's empty.
  - `symbol` per page.
  - The detail `switch` covers all 10 pages.
  - The default page is `SettingsPage(stored:setupDone:)`.
  - "Try Your Gestures…" opens `.tryIt`; "About LiftDrop" opens `.about`.
- [ ] **Step 4: `swift build`, `swift test`.** Expected: both pass. Then grep `Prefs\.(gestures|system|cut)\[` across `Sources/Tapwise`: each index appears exactly once.
- [ ] **Step 5: Commit** "Settings v2: ten pages in one template".

### Task 3: Get Started, and the badge instead of the banner

**Files:** Modify `Sources/Tapwise/MainWindow.swift`, `Sources/Tapwise/RightClickPage.swift`

- [ ] **Step 1: `GetStartedPage`.**
  - A numbered checklist of all 3 `SetupIssue`s, each showing ✓ when done or the fix button when not; the text is reused from `SetupBanner.row`.
  - When none are left: "You're all set", with a button that opens Try It.
  - Polls every second, using the static timer pattern from 2.7.0.
- [ ] **Step 2: Sidebar badge.**
  - The Get Started row has `.badge(count)` when count > 0, with `.accessibilityLabel("Get Started, \(count) setup steps left")`.
  - The count is kept in a `Box<Int>` on `RootView`, refreshed by the same static timer.
- [ ] **Step 3: Delete `SetupBanner`** and its uses.
- [ ] **Step 4: Build, install the signed app, and check by hand.** Turn on macOS Tap to click: the badge shows 1 within about 1 second on any page. Turn it off: the badge goes away.
- [ ] **Step 5: Commit** "Settings v2: Get Started checklist and sidebar badge".

### Task 4: Tips and accessibility pass

- [ ] **Step 1: Write the tips** for each page (2–3 steps, plain words).
- [ ] **Step 2: Check with the installed build:**
  - Tab and arrow keys reach the sidebar and every control;
  - the window wraps text at the largest Dynamic Type the system offers;
  - nothing appears only on hover.
- [ ] **Step 3: Commit** "Settings v2: how-to tips".

### Task 5: README, website, CHANGELOG, screenshots

- [ ] **Step 1: Take screenshots** of Get Started, Tapping, Cut & Paste, Right-Click Menu and General. Save them to `docs/media/settings-*.png` (1280 px wide) and delete the old trackpad/finder/liftdrop ones.
- [ ] **Step 2: README "Settings" section:** the grouped list of pages and the new screenshots.
- [ ] **Step 3: `docs/index.html`.** Regroup the sections:
  - Trackpad (with the playground);
  - Finder (keys, cut and paste, right-click menu, using the existing recordings);
  - Get Started (install plus the 3 steps as a numbered list);
  - the window (new screenshots).

  Each feature gets a demo, one line and "how to use it". Keep the hero, FAQ and final call to action.
- [ ] **Step 4: CHANGELOG `[Unreleased]` → `### Changed`** lines for the window and the website.
- [ ] **Step 5: `git grep -n "Right-Click page\|Finder page\|LiftDrop page\|Trackpad page"`** in README, `docs/index.html` and `Sources`. Fix the remaining mentions, then commit.
