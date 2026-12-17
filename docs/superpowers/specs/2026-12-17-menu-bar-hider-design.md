# Menu bar hider: design (short)

## Why
The user's menu bar is crowded. macOS 27 can already switch icons off for good (System Settings ›
Menu Bar) and reorder them (⌘-drag). What it can't do is **quick reveal**: keep icons hidden most
of the time and show them on one click. That is the only part LiftDrop adds.

## Goals
- A divider in the menu bar. Icons the user ⌘-drags to its left are hidden.
- Click the divider: hidden icons show; they hide again after 10 s or on the next click.
- One switch, "Hide menu bar icons", off by default, on the General page (main has no LiftDrop
  page yet; `settings-redesign` can move it there).

## Non-goals
Reordering from LiftDrop (faked ⌘-drags, breaks every macOS release, macOS already does it), custom
spacing, an icon list, rules for when to show, a hotkey.

## Anti-goals
Hiding LiftDrop's own icon or the divider so the user can't get the icons back. If the feature can't
hide cleanly, it must leave the bar as it was.

## Approaches
1. **Spacer item (picked).** The divider is an `NSStatusItem` that widens to push the icons on its left
   out of the bar. It's the Hidden Bar and Ice technique, and the smallest.
2. Moving other apps' items (Bartender/Ice "hidden section" with ⌘-drag events): fragile; it was rejected
   along with reordering.
3. Covering the bar with our own window: needs Screen Recording to draw lookalike icons. Too heavy.

## Spike finding (macOS 27.3)
A 2000 px status item is not laid out at all: macOS parks it off screen (y = −33) and pushes nothing.
A 500 px one is placed normally. So the hidden width can't be a fixed huge number (Hidden Bar uses
10 000). It must be **just wide enough**: from the divider's left edge to the left end of the
status-item area, clamped so the divider (and its chevron) stays on screen. This calculation is the
testable logic.

## Design
- `TapwiseCore/IconHider.swift`, pure logic:
  - `hiddenLength(dividerMaxX:leftLimit:)` returns the width that fills from `leftLimit` to the divider's
    right edge. Its minimum is the shown width, so a bad frame never shrinks it.
  - a reveal token, so a stale 10 s timer from an earlier reveal can't hide early.
- App (`Sources/Tapwise`): `MenuBarHider` owns the divider item (with `autosaveName`, so its ⌘-dragged
  position survives restarts). Its chevron is right-aligned, so it stays visible when wide. A click
  toggles it. Created and removed by the switch's pref.
- `leftLimit` is the right edge of the app menus (or the notch on notched Macs). The builder measures
  it on the user's Mac. If the item still gets parked off screen, they fall back to a smaller width and
  note it with a `shortcut:` comment.

## Left to the builder
Exact shown width and chevron symbol; how to measure `leftLimit` on 27.3.

## Outcome (2026-12-17): stopped, doesn't work on macOS 27.3
- Changing a status item's `length` after creation updates only our own window frame. The bar keeps
  drawing it narrow, and icons to its left stay visible. Too wide at creation, it's parked off screen.
- macOS 27 has its own overflow button («, "Show/Hide Menu Bar Items") for icons that don't fit.
- A Windows-style popup isn't possible either: while the « is collapsed, the overflowed icons aren't
  in the Accessibility tree (`AXExtrasMenuBar`), so they can't be listed or pressed.
- The control-other-apps permission moved from Accessibility to Privacy & Security › System & App
  Protection Override in 27.3.
The app code (`MenuBarHider.swift`, the General page switch) is kept for reference; it's off by default.
