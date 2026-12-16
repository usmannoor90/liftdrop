# LiftDrop for developers

How LiftDrop is put together, how to build and test it, and how releases ship. For using the app, see the [README](README.md).

LiftDrop was called Tapwise before 2.2.0. The code folders and targets (`Tapwise`, `TapwiseCore`, `TapwiseFinder`), the app id `io.github.usmannoor90.Tapwise`, the settings folder and the signing certificate keep that name on purpose: macOS ties the Accessibility permission and the Finder extension to them.

## Layout

| Path | What it is |
|---|---|
| `Sources/TapwiseCore/` | Everything that can be tested without a Mac UI. `Gestures.swift`: the touch state machine and its timing constants. `Engine.swift`: wires touches to clicks. `PressGuard.swift`: the event tap (press guard, Finder keys, ⌘X/⌘V and Esc rules). `RightClick.swift`: right-click menu settings, file actions, safety checks and messages to the extension. `Update.swift`: picks a newer release |
| `Sources/Tapwise/` | The menu-bar app. `main.swift`: app start, menu, moving an old Tapwise.app aside. `MainWindow.swift`: the settings window. `RightClickPage.swift`: the right-click editor and Cut and Paste section. `RightClickActions.swift`: runs what the Finder extension asks for. `CutBoard.swift`: what's cut, the clipboard, the notch pill. `Updater.swift`: in-app updates. `Prefs.swift`: switches |
| `Sources/TapwiseFinder/` | The sandboxed Finder Sync extension (`TapwiseFinder.appex`): builds the right-click menu and draws the scissors badges. It asks the app to do the work |
| `Tests/TapwiseCoreTests/` | Swift Testing suites for gestures, the event tap, right-click rules, cut keys and updates |
| `App/` | `Info.plist` files for the app and the extension |
| `scripts/` | `build-app.sh` builds and signs `dist/LiftDrop.app` and `LiftDrop.zip`; `make-icon.swift` / `make-icns.sh` draw the logo |
| `docs/` | The website (GitHub Pages from `main:/docs`), logo and demo media |

## How the pieces talk

```
trackpad frames ──▶ MultitouchSupport ──▶ TapwiseCore gesture machine ──▶ CGEventPost (clicks, drags)
keyboard / clicks ─▶ event tap (PressGuard) ─▶ press guard, Return/Delete in Finder, ⌘X→⌘C, ⌘V→⌥⌘V, Esc
Finder right-click ─▶ TapwiseFinder.appex ──(distributed notification, JSON)──▶ LiftDrop app ──▶ file actions
LiftDrop app ──(cutChanged: count + paths)──▶ extension: scissors badges, "Paste N Items"
```

- The extension is sandboxed, so it never touches files itself. It sends a request; the app checks it (Finder must be frontmost, no system or `~/Library` paths, terminals get folders only, never write inside packages) before acting.
- Cut and paste lets Finder do the move. ⌘X becomes ⌘C (the C key of the current keyboard layout) and LiftDrop reads the files from the clipboard. ⌘V becomes ⌥⌘V, Finder's own **Move Item Here**, so progress, name clashes and Undo are Finder's.
- Only one copy of the extension answers Finder (a `flock` in its container), because macOS sometimes runs two after an update.
- In-app updates fetch `releases/latest` from GitHub. The download must be an HTTPS zip from github.com and carry LiftDrop's bundle id, a newer version, and a signature matching the running app's own designated requirement. Only then does it replace the app.

## Build and test

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/usmannoor90/liftdrop.git
cd liftdrop
swift test                 # gesture and event-tap tests; nothing is posted to the system
scripts/build-app.sh       # -> dist/LiftDrop.app and dist/LiftDrop.zip (ad-hoc signed)
```

Releases are built by GitHub Actions when a `v*` tag is pushed; see [RELEASING.md](RELEASING.md) and [CHANGELOG.md](CHANGELOG.md).

## Tuning

The timing and distance values are constants at the top of [Sources/TapwiseCore/Gestures.swift](Sources/TapwiseCore/Gestures.swift), each measured on real touches:

| Constant | Default | Meaning |
|---|---|---|
| `TAP_MAX_DURATION` | 0.30 s | Longest touch that still counts as a tap |
| `TAP_MAX_FINGER_TRAVEL` | 0.08 | How far a finger may slide during a tap (fraction of the pad). The cursor must not move either, which is the stricter test |
| `DOUBLE_TAP_MAX_GAP` | 0.38 s | Longest gap between the two taps of a double-click |
| `DRAG_ARM_WINDOW` | 0.14 s | How soon after a tap the finger must come back down to start a drag. Measured: quick tap-tap-drags land within 0.06–0.11 s, cursor moves after a click land after 0.17 s |
| `MULTITOUCH_COOLDOWN` | 0.35 s | Taps are ignored this long after a scroll or other two-finger gesture |
| `TYPING_COOLDOWN` | 0.30 s | Taps are ignored this long after a key press (palm guard) |
| `DOUBLE_TAP_MAX_FINGER_TRAVEL` | 0.10 | How far the finger may slide during the second tap of a double-tap |
| `MULTI_MIN_FRAMES` | 3 | Frames (8 ms each) with two contacts before a touch counts as two-finger |
| `RIGHT_TAP_MAX_DURATION` | 0.25 s | Longest two-finger touch that still right-clicks |
| `RIGHT_TAP_MAX_CENTROID_TRAVEL` | 0.03 | How far the midpoint between the two fingers may move during a two-finger tap |

## How it works

- **Raw touch data:** `MultitouchSupport.framework` (private) calls back on every trackpad frame with each finger's position on the glass.
- **Gesture state machine:** each touch is tracked from first contact until all fingers lift and classified by finger count, duration and how far the fingers and cursor moved: tap, double-tap, drag, right-click, or "not ours".
- **Synthetic clicks:** `CGEventPost` sends mouse down, up and drag events, with the click count set for double-clicks and held modifier keys copied on.
- **Event tap:** one tap sees real clicks (press guard), Finder keys, and LiftDrop's own clicks (to prove macOS still accepts them).

## Limitations

- `MultitouchSupport` is a private Apple framework. A future macOS update could break it.
- LiftDrop handles only taps, drags and right-click. Scrolling, pinch and swipes stay with macOS.
- Tested on a MacBook Pro built-in trackpad with macOS 27.

## Debugging

```sh
/usr/bin/log stream --predicate 'subsystem == "io.github.usmannoor90.Tapwise"' --level debug
pluginkit -mAvvv -i io.github.usmannoor90.Tapwise.FinderExtension   # is the Finder extension registered, and where from?
killall TapwiseFinder                                                # Finder starts a fresh copy on the next right-click
```

About → **Diagnostics** → **Copy** in the app gives the permission, event tap, click path and trackpad state for bug reports.

## Releasing

Follow [RELEASING.md](RELEASING.md): run `swift test`, add a `CHANGELOG.md` line, update the README for anything users see, bump `App/Info.plist`, tag `vX.Y.Z`. The Release workflow builds and signs `LiftDrop.zip`, publishes it with the CHANGELOG section as notes, and the Homebrew tap picks it up.
