# Changelog

All notable changes. Each version's section becomes its GitHub release notes
(see [RELEASING.md](RELEASING.md)). Versions follow [semver](https://semver.org).

## [2.0.0] - 2026-12-13

The Python LaunchAgent becomes **Tapwise**, a native macOS menu-bar app.

### Added
- Native Swift/AppKit menu-bar app (no Dock icon, no Python), universal
  (Apple silicon + Intel), about 0.8 MB, macOS 13 or later.
- Menu toggles, remembered across restarts: tap to click, double/triple tap,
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
- App icon and logo.

### Unchanged
- Gesture engine ported line by line from `instant_release.py` v1.22.0: every
  tuning constant, the press guard, stale-touch watchdog, reattach after wake
  or on a dead handle, dropped-click self-check, Magic Mouse skip.
- All 33 gesture scenarios and the event-tap tests, now Swift tests
  (`swift test`).

## [1.22.0] - Python agent

Last version of `instant_release.py` (LaunchAgent). See the git history for
1.x changes.
