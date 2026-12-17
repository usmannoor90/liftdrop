# Settings window redesign

## Why
The LiftDrop window works but isn't easy to find your way around. A first-time
user should understand LiftDrop and get it working without help; a regular user
should change anything in a couple of clicks. Everyone, including VoiceOver,
keyboard-only, Larger Text and Reduce Motion users, should be able to use all of it.

## Goals
- Three pages instead of six, grouped by what they change.
- Setup problems shown wherever you are, each with one button that fixes it.
- Full accessibility: spoken labels and hints, keyboard navigation, Reduce Motion,
  Larger Text, Increase Contrast.
- Native macOS look (grouped forms like System Settings), nothing custom to learn.

## Non-goals
- No new features or settings; nothing removed. Every switch that exists today
  stays, just moved.
- The menu-bar menu and the Finder extension are unchanged, except that menu
  items open the new page names.

## Anti-goals
- A prettier window that VoiceOver or keyboard users can't operate.
- Hiding a setting so well that someone who used it before can't find it.

## Approaches
1. **Regroup the existing SwiftUI window (picked).** Keep NavigationSplitView and
   the existing rows and demos; move them into three pages; add the setup banner
   and accessibility work. Smallest change, keeps what works.
2. Rebuild as a SwiftUI `Settings` scene with a toolbar of tabs. Apple's classic
   preferences look, but it's a bigger rewrite and fits a menu-bar app that also
   has onboarding and a playground less well.
3. A first-run onboarding wizard plus a separate settings window. Most guided,
   but two windows to keep in sync; the setup banner covers the same need.

## Design
**Sidebar: three pages** (window title follows the page; the last page you
viewed reopens next time).
- **Trackpad:** tap to click, double-tap, tap-drag, safe move, right-click, each a
  row with switch, one-line description and demo; the Try It pad at the bottom.
- **Finder:** Finder keys, cut and paste (with the pill option), and the
  right-click menu builder, all together.
- **LiftDrop:** permission status, Start at Login, updates, version and links
  (today's General and About).

**Setup banner** at the top of every page while something blocks LiftDrop (the
Accessibility permission, macOS tap to click, "Use trackpad for dragging"). Each
line has one button that fixes it or opens the right System Settings pane. The
banner disappears when nothing is wrong.

**Accessibility**
- Every switch has a spoken label and a hint, from the description under it.
- Each feature row is one VoiceOver group: name, state, description, then demo.
- Demos show a still picture when Reduce Motion is on, and are hidden from
  VoiceOver (the description says the same thing).
- Everything is reachable with Tab, and lists work with arrow keys.
- Text uses system styles so Larger Text grows it; no fixed heights that clip.
- Colors come from the system, so Increase Contrast and dark mode work.

**From Apple's guidelines:** ⌘, opens the window; a short description sits under
every switch; changes apply at once, with no Save button.

## Left to the builder
Exact row layout, spacing and wording of descriptions; how the setup banner
looks, within the native style.

## Done means
- Every setting reachable before is reachable after (checked page by page).
- VoiceOver can operate every switch; the window works with keyboard only.
- Demos are still with Reduce Motion on.
- `swift test` passes; README screenshots updated.
