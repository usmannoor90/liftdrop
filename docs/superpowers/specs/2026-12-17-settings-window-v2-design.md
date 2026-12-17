# LiftDrop settings window v2, and the website to match

## Why
The three-page window (2.7.0) puts several jobs on each page. The Finder page holds the Return/Delete keys, cut and paste and the whole right-click menu builder in one long scroll. The user wants each job in its own place, each page to explain itself, a clear path for someone new, and the same structure on the website. This follows Apple's HIG for settings and sidebars: peer categories under headings, the title names the page, and the layout stays stable. It also follows UX guidance: essentials first, help at the moment it's needed, nothing only on hover.

## Goals
- One job per page, grouped under three sidebar headings.
- The same layout on every page, so people learn it once.
- A guided Get Started checklist for new users.
- VoiceOver, keyboard and Larger Text work on every page.
- The website uses the same groups and the same "what it does, how to use it" pattern.

## Non-goals
- No new features or settings. Every existing setting moves; none is added or removed.
- No change to how gestures, the Finder extension or cut and paste work.

## Anti-goals
- A setting that becomes hard to find, or appears on two pages.
- Help text that turns into walls of text. Tips are 2–3 short steps.

## Approaches considered
1. **Grouped sidebar with one job per page (chosen).** Ten small pages under Get Started / Trackpad / Finder / LiftDrop headings. This is the Mac pattern (System Settings) and separates concerns most clearly. It costs more pages to click through, which the headings offset.
2. **Keep three pages, add collapsible sections.** Fewer pages, but it hides things in folds, which the research warns against, and the pages stay long.
3. **A first-run wizard plus the three pages.** It fixes onboarding only and leaves the mixed pages as they are.

## The window
Sidebar (`NavigationSplitView`, list sections with headers):

| Heading | Page | Holds (existing code) |
|---|---|---|
| — | **Get Started** (badge: steps left) | the 3 setup steps (`setupIssues`), each with its own button; shown first until done, then a ✓ "You're all set" line plus a link to Try It |
| Trackpad | **Tapping** | `Prefs.gestures[0]` tap, `[1]` double/triple tap, `Prefs.system[1]` double-click speed |
| | **Dragging** | `Prefs.gestures[2]` tap-tap-drag (tapDrag and safeMove demos) |
| | **Right-Click** | `Prefs.gestures[3]` two-finger tap |
| | **Try It** | the Playground board and its "What LiftDrop saw" log |
| Finder | **Keys** | `Prefs.system[0]` Return opens / Delete goes back |
| | **Cut & Paste** | `CutSection` (`Prefs.cut[0]`, `[1]`, what's cut now) |
| | **Right-Click Menu** | the menu builder from `RightClickPage` (extension switch, sample window, your menu, apps, reset) |
| LiftDrop | **General** | status and Pause, Start at Login, Updates |
| | **About & Help** | about text, GitHub / Report a Problem, Diagnostics |

**Page template** (one shared view, used by every page except Get Started and Try It, which keep their own body under the same header):
1. A header: the page's symbol, its name as a title, and one sentence on what it does for you.
2. The page's switches (existing `FeatureRow`s with their live demos).
3. A "How to use it" box: 2–3 numbered short steps, read by VoiceOver as one group.

**Behavior**
- The title follows the page (as now). The window reopens on the last page; a first launch opens Get Started if setup isn't done, else Tapping.
- Old saved page names map to the nearest new page (Trackpad→Tapping, Finder→Right-Click Menu, LiftDrop→General).
- The orange banner on every page goes away. Its place is the Get Started badge, so a lost permission still shows in the sidebar on every page.
- Menu: "Try Your Gestures…" opens Try It, "About LiftDrop" opens About & Help.

**Accessibility:** keep 2.7.0's labels, hints and Reduce Motion stills. Add: the badge has a spoken label ("2 setup steps left"), the tips box is one VoiceOver group, the sidebar and every control are reachable with Tab/arrow keys, and nothing appears only on hover. Text uses system styles so Larger Text reflows.

## The website
Same three groups and pattern, in this order:
1. Hero (unchanged).
2. **Trackpad**: Tapping, Dragging and Right-Click, each a demo + one line + "how to use it" in 2–3 steps. The existing playground stays as "Try it".
3. **Finder**: Keys, Cut & Paste, Right-Click Menu, the same pattern, using the existing recordings and menu builder.
4. **Get Started**: install plus the 3 setup steps as a numbered checklist (replaces "Up and running in a minute").
5. **The window**: new screenshots of the grouped sidebar (replaces "Every switch in one window").
6. FAQ and the final call to action (unchanged).

README follows the same groups in its "Settings" section, with new screenshots.

## Left to the builder
Exact tip wording, page symbols, the spacing in the template, and which screenshots to take.

## Constraints
macOS 13 floor; no `@State` (use `Box`/`@StateObject`); native `Form(.grouped)` sections; `swift test` passes; CHANGELOG and README updated.
