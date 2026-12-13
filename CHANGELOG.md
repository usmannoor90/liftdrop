# Changelog

All notable changes. Each version's section becomes its GitHub release notes
(see [RELEASING.md](RELEASING.md)). Versions follow [semver](https://semver.org).

## [2.0.0] - 2026-12-13

The Python LaunchAgent becomes **Tapwise**, a native macOS menu-bar app.

### Added
- Native Swift/AppKit menu-bar app (no Dock icon, no Python), universal
  (Apple silicon + Intel), about 13 MB of memory while in the menu bar,
  macOS 13 or later.
- Tapwise window: setup checklist that updates live, animated demo of each
  gesture next to its switch, a "Try It" chess board that shows what Tapwise
  understood, and diagnostics (the old `--check`) with a Copy button.
- Menu-bar menu with status and last gesture, one-click fixes for missing
  permission or conflicting macOS settings, and quick switches.
- Per-feature switches, remembered across restarts: tap to click, double/triple tap,
  tap-tap-drag, two-finger tap = right click, Finder keys (Return opens,
  Delete goes back), raise double-click speed to 0.5 s.
- Pause/Resume, Start at Login (macOS Login Items), "Open Accessibility
  Settings" when permission is missing, status line in the menu.
- Relaunches itself in the cases where the Python agent relied on launchd
  restarting it (clicks dropped by macOS, event tap can't be recreated,
  stale Accessibility answer).
- Refuses to run alongside the old Python agent (shared lock file), so two
  engines never double a click.
- GitHub release workflow and `scripts/build-app.sh` (ad-hoc signed zip).
- App icon and logo, project website (GitHub Pages) and an FAQ.
- Repository renamed to `tapwise` (old links redirect).

### Unchanged
- Gesture engine ported line by line from `instant_release.py` v1.22.0: every
  tuning constant, the press guard, stale-touch watchdog, reattach after wake
  or on a dead handle, dropped-click self-check, Magic Mouse skip.
- All 33 gesture scenarios and the event-tap tests, now Swift tests
  (`swift test`).

## [1.22.0] - Python agent

Last version of `instant_release.py` (LaunchAgent). See the git history for
1.x changes.
