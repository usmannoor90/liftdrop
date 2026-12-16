<p align="center"><img src="docs/logo.png" width="128" alt="LiftDrop app icon: a trackpad with a tap ripple"></p>

<h1 align="center">LiftDrop</h1>

<p align="center"><b>LiftDrop is a free macOS app that fixes the MacBook trackpad drag delay.</b> Instant tap to click, and tap-and-drag that lets go the moment you lift your finger, like a Windows Precision Touchpad.<br>Free, open source, a tiny native menu-bar app for macOS.</p>

<p align="center"><i>Formerly Tapwise.</i></p>

<p align="center"><a href="https://github.com/usmannoor90/liftdrop/releases/latest/download/LiftDrop.zip"><b>Download LiftDrop for Mac</b></a> &nbsp;·&nbsp; macOS 13 or later &nbsp;·&nbsp; Apple silicon and Intel</p>

- **Taps click instantly.** macOS no longer waits to see if a second tap is coming.
- **Tap-and-drag lets go the moment you lift your finger.** No more waiting for macOS to drop a window, file or slider after you've already let go.
- **Tapping something and then moving the cursor never drags it** (safe for chess, tabs and icons).
- **Two-finger tap right-clicks.** It doesn't misfire at the end of a scroll.
- **A better Finder right-click menu** (optional): New File of any type, Cut and Paste, Copy Path, and Open in VS Code, Terminal or any app. [See what you get](#right-click-menu-in-finder).

<p align="center"><a href="#install">Install</a> · <a href="#gestures">Gestures</a> · <a href="#cut-and-paste-in-finder">Cut and paste</a> · <a href="#right-click-menu-in-finder">Right-click menu</a> · <a href="#troubleshooting">Troubleshooting</a> · <a href="#faq">FAQ</a> · <a href="DEVELOPERS.md">For developers</a></p>

Native Swift app: about 4 MB, about 13 MB of memory, no Dock icon, nothing sent over the network.

<p align="center"><img src="docs/tapwise-demo.gif" width="640" alt="LiftDrop's Try It board: taps, a double-click, triple-clicks and a tap-tap-drag of a chess knight that drops the moment the finger lifts, each logged as a tap"></p>

## Why LiftDrop?

With **Tap to click** and **Use trackpad for dragging** turned on, the macOS trackpad has two delays that people coming from Windows notice at once:

1. **The drag doesn't let go.** After you tap-and-drag a window, file, slider or chess piece and lift your finger, macOS keeps holding it for a moment (up to about a second, longer with drag lock) in case you want to continue the drag. You have to wait, or tap again, before it drops.
2. **Taps feel late.** macOS holds back each tap briefly to see whether it's the start of a double-tap or a drag.

Turning on three-finger drag or drag lock changes the gesture but not the wait. LiftDrop replaces macOS's tap handling with Windows Precision Touchpad behaviour: a tap is a click the instant your finger lifts, and a tap-tap-drag drops the instant your finger leaves the glass. Every timing was tuned on real recorded touches.

## Install

With [Homebrew](https://brew.sh):

```bash
brew tap usmannoor90/tap
brew trust --cask usmannoor90/tap/liftdrop
brew install --cask liftdrop
```

(Homebrew 7 asks you to trust casks from taps outside its official list.) Then continue at step 2. Or by hand:

1. **Download** [LiftDrop.zip](https://github.com/usmannoor90/liftdrop/releases/latest/download/LiftDrop.zip) from the [latest release](https://github.com/usmannoor90/liftdrop/releases/latest), unzip it and drag **LiftDrop.app** into **Applications**.
2. **Open it the first time.** LiftDrop is free and not signed with a paid Apple certificate, so macOS warns the first time:
   - macOS 13 / 14: right-click **LiftDrop.app** → **Open** → **Open**.
   - macOS 15 or later: open it once, click **Done** on the warning, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to LiftDrop.
   - Or in Terminal: `xattr -dr com.apple.quarantine /Applications/LiftDrop.app`
3. **Allow Accessibility** (once). LiftDrop asks on first launch. In **System Settings → Privacy & Security → Accessibility**, turn **LiftDrop** on. LiftDrop picks it up by itself within a few seconds.
4. **Turn off the macOS tap features**, which would fight with LiftDrop:

   | Setting | Where | Set to |
   |---|---|---|
   | Tap to click | System Settings → Trackpad → Point & Click | **Off** |
   | Use trackpad for dragging | System Settings → Accessibility → Pointer Control → Trackpad Options | **Off** |

   You can still press the trackpad down to physically click.
5. The LiftDrop window opens on first launch with this checklist; each step ticks itself off. Switch on **Start at Login** there (or in the menu-bar menu).

Now tap something. It clicks instantly.

### Updating

**Coming from Tapwise?** Download LiftDrop and open it. It keeps your settings and the Accessibility permission, quits Tapwise and moves Tapwise.app to the Trash. With Homebrew: `brew uninstall --cask tapwise && brew install --cask usmannoor90/tap/liftdrop`.

Open LiftDrop → About → **Check for Updates**, then **Update and Restart** (from 2.3.0). Or `brew upgrade --cask liftdrop`, or download the new zip and replace the app in Applications. Since 2.0.2 every release is signed with the same certificate, so macOS keeps the Accessibility permission. Coming from 2.0.0 or 2.0.1, allow it once more: in **Privacy & Security → Accessibility**, select LiftDrop, remove it with **−**, then open LiftDrop again and allow it.

## The LiftDrop window

Open it from the menu bar (**Open LiftDrop…**) or by opening the app again from Applications.

<p align="center"><img src="docs/media/settings-general.png" width="400" alt="General page: LiftDrop is on, and a setup checklist with every step done"> <img src="docs/media/settings-gestures.png" width="400" alt="Gestures page: an animated demo and an on/off switch for each gesture"><br>
<img src="docs/media/settings-rightclick.png" width="400" alt="Right-Click page: a sample Finder window and your menu, with items you can reorder, pin or remove"> <img src="docs/media/settings-about.png" width="400" alt="About page: version, Check for Updates, and Diagnostics"></p>

| Page | What's there |
|---|---|
| **General** | Live status (on, paused, needs permission…), a setup checklist that ticks itself off as you fix each step, Start at Login, Pause/Resume |
| **Gestures** | An animated demo of every gesture next to a plain explanation and an on/off switch: tap to click, double/triple tap, tap-tap-drag (and the "tap, pause, move = no drag" rule), two-finger right-click |
| **Finder & System** | Finder keys (Return opens, Delete goes back) and the double-click speed fix |
| **Right-Click** | Your Finder right-click menu: click a folder, a file or empty space in a sample Finder window, then add, remove, reorder and pin items |
| **Try It** | A small chess board: tap, double-tap, right-click, tap-tap-drag the knight. LiftDrop lists what it understood and whether it came from a tap or a physical press |
| **About** | Version, links, and **Diagnostics** (permission, press guard, click path check, trackpads found, double-click speed) with a Copy button for bug reports |

The menu-bar icon shows a warning triangle when something needs your attention. Its menu has the status and last gesture, one-click fixes for anything missing, quick switches for every feature, Pause, Start at Login and Quit. Every switch is remembered.

## Gestures

| You do | You get |
|---|---|
| One-finger quick tap | Left click, instantly |
| Two / three quick taps in the same spot | Double-click (selects a word) / triple-click (selects a line or paragraph) |
| Hold ⌘ / ⇧ / ⌥ / ⌃ while tapping | Same as ⌘-click, ⇧-click, and so on (for example, ⌘-tap opens a link in a new tab) |
| Tap, then put your finger back down **right away** (within 0.14 s, a quick tap-tap rhythm) and slide | Drag. Lifting your finger drops it immediately |
| Press the trackpad down and move | Drag, handled by macOS, also released instantly |
| Tap, then touch again a little later (0.17 s or more) and move | Just moves the cursor. Nothing is dragged, so tapping a chess piece or a tab and then moving the cursor is always safe |
| Two-finger quick tap | Right-click |
| Two-finger scroll, pinch, swipes | Unchanged, handled by macOS |
| Pressing the trackpad down (a physical click) | Unchanged, handled by macOS. LiftDrop never adds a second click |
| Pressing the trackpad while a tap-drag is already in progress | Ignored. The drag continues until you lift your finger |

### Safeguards

- **Physical clicks are left alone.** If the trackpad is pressed during a touch, LiftDrop does nothing, so a click never counts twice (a checkbox won't toggle on and back off).
- **Palm guard:** taps within 0.3 s of a key press are ignored, so resting your palm while typing doesn't move the text cursor.
- **Scroll guard:** for 0.35 s after a two-finger gesture, one-finger taps are ignored, so lifting your fingers unevenly after a scroll doesn't click.
- **Phantom contacts ignored:** the trackpad sometimes reports a second contact for a frame or two as a finger lands. A touch only counts as two-finger after 3 frames (24 ms), so a tap never turns into a right-click.
- **Magic Mouse is skipped.** Only trackpads are used.
- **No stuck button:** a drag interrupted by sleep, quitting or a second finger always releases the button. If the trackpad stops reporting mid-touch, the touch is ended and the button released after 1 s.
- **Press guard:** a real press during a tap-drag is intercepted, so it can't end or restart the drag.
- **Load-proof timing:** gestures are timed with the trackpad's own hardware timestamps at user-interactive priority, so a busy Mac can't turn a quick tap into an ignored long press.
- **Never slows your keyboard or clicks:** the event tap does no waiting and takes no locks; Finder checks run on a background thread. If macOS reports the tap as too slow twice within two minutes, LiftDrop turns the Finder keys off, and if it happens again it pauses the press guard for 10 minutes.
- **Self-healing:** after wake, or when the cursor moves but the trackpad sends no data, LiftDrop reconnects to the trackpad. If macOS silently drops the clicks LiftDrop posts, can't recreate its event tap, or keeps a stale "no Accessibility" answer, LiftDrop relaunches itself.
- **Double-click speed:** a tap clicks when your finger lifts, so the two clicks of a double-tap arrive 0.15–0.25 s apart. Finder ignores double-clicks slower than the system **Double-click speed**, so at the fastest setting double-tapping a folder rarely opens it. LiftDrop raises that setting to 0.5 s (the Windows default) if it is faster. Apps that were already open, including Finder, use the new value after they restart (`killall Finder`). Untick the menu item to leave the setting alone; change it back in System Settings → Accessibility → Pointer Control → Double-click speed.

## Finder keys, Windows style

In Finder, **Return opens** the selected folder or file (⌘↓) and **Delete / Backspace goes back** (⌘[), like Windows Explorer. Only when Finder is frontmost, no modifier key is held, and keyboard focus is on a Finder file view (not Spotlight, Raycast or another panel over Finder), so renaming (Return confirms), the search box, dialogs and ⌘Delete (Move to Trash) behave as normal. Untick it in the menu to turn it off.

## Cut and paste in Finder

Finder can't cut files on its own. With LiftDrop:

<p align="center"><img src="docs/media/cut-paste.gif" width="640" alt="Recorded in Finder: three photos are cut with ⌘X and the pill shows a card for each; × takes Mac Purple out; in the Photos folder ⌘V moves the other two and the pill says Moved 2 items"></p>

1. Select files and press **⌘X** (or right-click → **Cut**). They get a scissors badge, and a black pill drops from the notch showing each cut file.
2. Open the folder you want them in and press **⌘V** (or right-click → **Paste Here**). Finder moves them, shows its own progress, and **⌘Z** undoes it. The pill turns into a green check.

<p align="center"><img src="docs/media/pill-cut.png" width="460" alt="The cut pill under the notch: 3 items cut, each photo on its own card with an ×, and the hint ⌘V to move here · esc to cancel"><br>
<img src="docs/media/pill-many.png" width="460" alt="With 13 items cut the pill shows four cards and a +9 button that opens the full list"> <img src="docs/media/pill-moved.png" width="460" alt="After pasting, the pill shows a green check: Moved 3 items, ⌘Z in Finder to undo"></p>

- **×** on a file in the pill leaves just that file where it is. With more than four files, click **+N** to see them all.
- **Esc** in Finder, or copying something else, cancels the cut. Nothing moves until you paste.
- While you rename a file or search, ⌘X and ⌘V cut and paste text as usual.
- Switch the keys or the pill off in the LiftDrop window → **Right-Click** → **Cut and Paste**.

<p align="center"><img src="docs/media/settings-cut.png" width="460" alt="The Cut and Paste settings: switches for the ⌘X/⌘V keys and for the pill"></p>

## Right-click menu in Finder

Optional, and off until you turn it on. LiftDrop adds handy items to the menu you get when you right-click in a Finder window, on your Mac's disk and on external drives:

<p align="center"><img src="docs/media/right-click.gif" width="640" alt="Recorded in Finder: right-click on empty space, New File, Markdown makes untitled.md; then the right-click menu on a photo with Copy Path, Copy Name, Cut and Open in"></p>

| Item | What it does |
|---|---|
| **New File ▸** | Makes a new file where you right-clicked: text, Rich Text, Markdown, HTML, CSS, JavaScript, Python, Swift or shell. Add any other type you use (yaml, json, csv…) |
| **New Folder** | Makes an "untitled folder" |
| **Cut** / **Paste Here** | Cut files, then right-click another folder (or empty space) and choose Paste Here to move them. Or use **⌘X** and **⌘V**: Finder does the move, so ⌘Z undoes it. Cut files get a scissors badge, and a pill at the top of the screen shows each cut file (× takes one out; Esc cancels the cut) |
| **Copy Path** | Copies the full path. Hold ⌥ for a Windows-style path. On empty space it copies the folder's path |
| **Copy Name** | Copies the names of the selected items |
| **Show Hidden Files** | Shows or hides hidden files like `.gitignore`, the same as ⌘⇧. but easy to find. Reads **Hide Hidden Files** while they're showing |
| **Open in ⟨app⟩** | Opens a folder or files in VS Code, Terminal, iTerm or any app you add |
| **Open in ▸ Choose App…** | Opens with any app on the spot, and can keep that app in the menu for next time |

**Smart about apps.** Each app shows only on items it can open: VS Code on code files and folders, Preview on images, terminals on folders. Pin up to 3 apps to the main menu; the rest wait under **Open in ▸**, so the menu stays short.

**Safe.** Nothing ever replaces a file: a new or moved item whose name is taken gets "untitled 2", "x 2.txt"… like Finder. LiftDrop opens only apps you chose.

### Set it up

1. LiftDrop must be in your **Applications** folder.
2. Open the LiftDrop window, go to **Right-Click** and switch it on. This also turns LiftDrop on in System Settings → General → Login Items & Extensions → Finder.
3. The page shows a small Finder window. Click the folder, the file or empty space to see the menu you get there. Remove an item with ×, move it with the arrows, pin apps, and use **Add an app…** in the Open in group. Click an item for its options, like file types or New File's kinds.

Changes show on your next right-click. It works in Finder windows, not on the Desktop. iCloud Drive, Dropbox and network folders may not show it yet.

## Troubleshooting

**Taps do nothing.** The menu says "needs Accessibility permission": allow LiftDrop in Privacy & Security → Accessibility. After an update, remove LiftDrop there with **−** and allow it again.

**Every tap is a double-click, or text gets selected by accident.** macOS **Tap to click** is still on. Turn it off.

**Double-tapping a folder rarely opens it.** Restart Finder once (`killall Finder`) so it picks up the raised double-click speed.

**A tap right after typing doesn't click.** That's the palm guard. Wait a moment after typing.

**Tap-drag only starts sometimes.** The second touch has to land within 0.14 s of the tap, a quick tap-*tap* rhythm. Later than that, the touch is treated as moving the cursor. To drag without the rhythm, press the trackpad down and drag.

**Taps feel slow again.** **Use trackpad for dragging** is on. Turn it off.

**Logs.** LiftDrop logs to the system log:

```sh
/usr/bin/log stream --predicate 'subsystem == "io.github.usmannoor90.Tapwise"' --level debug
```

## FAQ

**How do I stop my MacBook trackpad from still dragging after I lift my finger?**
That is the macOS drag release delay of "Use trackpad for dragging". Install LiftDrop, turn that macOS option off, and tap-tap-drag with LiftDrop instead: the item drops the instant you lift.

**How do I get rid of the tap-to-click delay on a Mac?**
Turn off macOS "Tap to click" and let LiftDrop handle taps. A tap clicks as soon as your finger lifts, with no wait for a possible double-tap.

**Can a Mac trackpad work like a Windows Precision Touchpad?**
Yes for tapping: instant tap to click, double-tap, tap-and-drag released on lift, and two-finger tap to right-click, plus Windows-style Return/Delete keys in Finder. Scrolling, pinch and swipes stay as macOS does them.

**Is it an alternative to drag lock or three-finger drag?**
Yes. You drag with the familiar Windows tap-tap-drag, and nothing stays locked after you lift. Pressing the trackpad down and dragging still works as before.

**Does it work with a Magic Trackpad?**
Yes. Built-in trackpads and Magic Trackpads are both supported, each with its own gesture state. A Magic Mouse is ignored.

**Is it safe and free?**
Free and open source (MIT). It needs Accessibility permission to send clicks, sends nothing over the network and has no analytics. You can read every line here.

**Will a macOS update break it?**
It reads touches through Apple's private MultitouchSupport framework, which a future macOS could change. LiftDrop runs on macOS 13 or later and is tested on macOS 27.

## For developers

How LiftDrop is built, the gesture timings, the Finder extension, tests and releases are in **[DEVELOPERS.md](DEVELOPERS.md)**.

## Feedback

Tried it? [Tell us what worked and what didn't](https://github.com/usmannoor90/liftdrop/issues/new). Include your macOS version and, for bugs, the Diagnostics from About → Copy.

## License

[MIT](LICENSE)
