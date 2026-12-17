<p align="center"><img src="docs/logo.png" width="112" alt="LiftDrop app icon: a trackpad with a tap ripple"></p>

<h1 align="center">LiftDrop</h1>

<p align="center"><b>Your Mac trackpad, without the wait.</b><br>
Taps click the instant you lift. Drags drop the moment you let go.<br>
And Finder gets the right-click menu it always needed.</p>

<p align="center"><a href="https://github.com/usmannoor90/liftdrop/releases/latest/download/LiftDrop.zip"><b>Download for Mac</b></a> · free and open source · macOS 13 or later · <a href="https://usmannoor90.github.io/liftdrop/">Website</a></p>

<p align="center"><img src="docs/tapwise-demo.gif" width="640" alt="LiftDrop's Try It board: taps, a double-click, triple-clicks and a tap-tap-drag of a chess knight that drops the moment the finger lifts"></p>

## What it does

- **Taps click instantly.** macOS no longer waits to see if a second tap is coming.
- **Drags drop when you lift.** No more file, window or slider still stuck to the cursor.
- **Two-finger tap right-clicks**, without misfiring after a scroll.
- **Cut and paste files in Finder** with ⌘X and ⌘V.
- **A better Finder right-click menu:** New File, Copy Path, Open in VS Code or Terminal, and more.

It's a tiny native menu-bar app (about 4 MB). No Dock icon, nothing sent over the network. Formerly called Tapwise.

## Install

**1. Get the app.** [Download LiftDrop.zip](https://github.com/usmannoor90/liftdrop/releases/latest/download/LiftDrop.zip), unzip it and drag **LiftDrop** into **Applications**. Or with [Homebrew](https://brew.sh):

```bash
brew tap usmannoor90/tap && brew trust --cask usmannoor90/tap/liftdrop && brew install --cask liftdrop
```

**2. Open it.** The first time, macOS warns you because LiftDrop isn't paid-signed by Apple. Go to **System Settings → Privacy & Security** and click **Open Anyway**.

**3. Follow the checklist.** LiftDrop's window opens and walks you through it, ticking each step off:
- allow LiftDrop in **Accessibility** (on macOS 27.3 and later it's called **System & App Protection Override**)
- turn **off** macOS **Tap to click**
- turn **off** macOS **Use trackpad for dragging**

Now tap something. It clicks instantly.

<details>
<summary><b>More install help</b></summary>

- **macOS 13 or 14:** right-click LiftDrop.app → **Open** → **Open** instead of Open Anyway.
- **Or in Terminal:** `xattr -dr com.apple.quarantine /Applications/LiftDrop.app`
- **Where the two macOS settings are:** Tap to click is in System Settings → Trackpad → Point & Click. Use trackpad for dragging is in System Settings → Accessibility → Pointer Control → Trackpad Options. Pressing the trackpad down still clicks as normal.
- **Start at Login:** switch it on in the LiftDrop window or the menu-bar menu.
</details>

<details>
<summary><b>Updating, and coming from Tapwise</b></summary>

- **Update:** LiftDrop → About → **Check for Updates** → **Update and Restart**. Or `brew upgrade --cask liftdrop`.
- **Accessibility stays allowed** across updates since 2.0.2. Coming from 2.0.0 or 2.0.1, remove LiftDrop in Privacy & Security → Accessibility (System & App Protection Override on macOS 27.3 and later) with **−** and allow it again.
- **From Tapwise:** just open LiftDrop. It keeps your settings and permission, quits Tapwise and moves it to the Trash. With Homebrew: `brew uninstall --cask tapwise && brew install --cask usmannoor90/tap/liftdrop`.
</details>

## Tapping

| You do | You get |
|---|---|
| Tap | Click, instantly |
| Tap twice or three times | Double-click or triple-click |
| Tap, then quickly touch again and slide | Drag. It drops the moment you lift |
| Tap with two fingers | Right-click |
| Hold ⌘, ⇧, ⌥ or ⌃ while tapping | ⌘-click, ⇧-click and so on |

Scrolling, pinch, swipes and pressing the trackpad down stay exactly as macOS does them. Tapping something and then moving the cursor never drags it, so chess pieces, tabs and icons are safe.

## Cut and paste in Finder

<p align="center"><img src="docs/media/cut-paste.gif" width="640" alt="Recorded in Finder: three photos cut with ⌘X, the pill shows a card for each, × takes one out, and ⌘V in Photos moves the other two"></p>

1. Select files and press **⌘X**. A pill drops from the notch with a card for each file.
2. Open another folder and press **⌘V**. Finder moves them, and **⌘Z** undoes it.

- **×** on a card leaves that file where it is. **Esc** cancels the whole cut.
- With more than four files, click **+N** to see them all.
- While renaming or searching, ⌘X and ⌘V work on text as usual.

## Right-click menu in Finder

<p align="center"><img src="docs/media/right-click.gif" width="640" alt="Recorded in Finder: right-click on empty space, New File, Markdown makes untitled.md; then the right-click menu on a photo"></p>

Optional. Switch it on in the LiftDrop window → **Right-Click**. You get:

- **New File ▸** text, Markdown, HTML, Python, Swift… or any type you add
- **New Folder**
- **Cut** and **Paste Here**
- **Copy Path** (hold ⌥ for a Windows path) and **Copy Name**
- **Show Hidden Files**
- **Open in** VS Code, Terminal, iTerm or any app, plus **Choose App…**

Each app shows only on what it can open. You choose what appears on folders, files and empty space, and the order. Nothing ever replaces an existing file. Works in Finder windows on your Mac and external drives, not on the Desktop.

## Finder keys

**Return opens** the selected file or folder and **Delete goes back**, like Windows Explorer. Renaming, search and ⌘Delete work as normal.

## The LiftDrop window

Open it from the menu-bar icon → **Open LiftDrop…**

<p align="center"><img src="docs/media/settings-trackpad.png" width="400" alt="Trackpad page: an animated demo and switch for each gesture"> <img src="docs/media/settings-finder.png" width="400" alt="Finder page: Finder keys, cut and paste, and your right-click menu"><br>
<img src="docs/media/settings-liftdrop.png" width="400" alt="LiftDrop page: status, Start at Login, updates and Diagnostics"></p>

- **Trackpad:** a live demo and on/off switch for each gesture, double-click speed, and a chess board to try your taps
- **Finder:** Return and Delete keys, cut and paste, and the right-click menu you build
- **LiftDrop:** status, Start at Login, updates, and Diagnostics for bug reports

Anything macOS needs from you (a permission, or a setting that fights LiftDrop) shows at the top of every page, with a button that fixes it. The window works with VoiceOver and the keyboard, and the demos hold still when Reduce Motion is on.

## Troubleshooting

<details><summary><b>Taps do nothing</b></summary>

Allow LiftDrop in System Settings → Privacy & Security → Accessibility. On macOS 27.3 and later that list is called **System & App Protection Override**: the one now named Accessibility is only for screen readers and the like, and LiftDrop can't be added there. If it's already on, remove it with **−** and allow it again.
</details>

<details><summary><b>Every tap is a double-click, or taps feel slow</b></summary>

macOS **Tap to click** or **Use trackpad for dragging** is still on. Turn both off.
</details>

<details><summary><b>Double-tapping a folder rarely opens it</b></summary>

Restart Finder once so it picks up the new double-click speed: `killall Finder`
</details>

<details><summary><b>A tap right after typing doesn't click</b></summary>

That's the palm guard. Taps within 0.3 s of a key press are ignored.
</details>

<details><summary><b>Tap-drag only starts sometimes</b></summary>

Touch again quickly after the tap (within 0.14 s), a tap-*tap* rhythm. Or press the trackpad down and drag.
</details>

<details><summary><b>The right-click items don't show</b></summary>

LiftDrop must be in Applications. Check System Settings → General → Login Items & Extensions → Finder. It works in Finder windows, not on the Desktop.
</details>

<details><summary><b>Return, Delete or ⌘X stopped working in Finder</b></summary>

If macOS says LiftDrop's key handling is slowing your typing (a very busy Mac), LiftDrop turns Finder keys and cut and paste off so typing never lags. The menu-bar menu then says "Finder keys are paused". Quit and reopen LiftDrop to turn them back on.
</details>

<details><summary><b>LiftDrop doesn't start at login (you had Tapwise before)</b></summary>

If you turned on Start at Login before the rename to LiftDrop (2.2.0), macOS may still try to open the old `/Applications/Tapwise.app` at login. Open LiftDrop, go to the **LiftDrop** page and switch **Start LiftDrop at login** off, then on again. That points it at LiftDrop.

If that shows "Couldn't change Start at Login", point the old name at LiftDrop once, in Terminal:

```bash
ln -s /Applications/LiftDrop.app /Applications/Tapwise.app
```
</details>

## FAQ

<details><summary><b>How do I stop my MacBook trackpad from still dragging after I lift my finger?</b></summary>

That's the drag delay of macOS "Use trackpad for dragging". Turn it off and tap-tap-drag with LiftDrop: the item drops the instant you lift.
</details>

<details><summary><b>How do I get rid of the tap-to-click delay on a Mac?</b></summary>

Turn off macOS "Tap to click" and let LiftDrop handle taps. A tap clicks as soon as your finger lifts.
</details>

<details><summary><b>Can a Mac trackpad work like a Windows Precision Touchpad?</b></summary>

Yes for tapping, dragging, two-finger right-click and Finder's Return and Delete keys. Scrolling and swipes stay as macOS does them.
</details>

<details><summary><b>Is it an alternative to drag lock or three-finger drag?</b></summary>

Yes. You drag with tap-tap-drag, and nothing stays locked after you lift.
</details>

<details><summary><b>Does it work with a Magic Trackpad?</b></summary>

Yes, built-in trackpads and Magic Trackpads. A Magic Mouse is ignored.
</details>

<details><summary><b>Is it safe and free?</b></summary>

Free and open source (MIT). It needs Accessibility (System & App Protection Override on macOS 27.3) to send clicks, sends nothing over the network and has no analytics.
</details>

<details><summary><b>Will a macOS update break it?</b></summary>

It reads touches through Apple's private MultitouchSupport framework, which a future macOS could change. It runs on macOS 13 or later and is tested on macOS 27.
</details>

## For developers

How it's built, the gesture timings and safeguards, the Finder extension, tests and releases: **[DEVELOPERS.md](DEVELOPERS.md)**.

## Feedback

[Tell us what worked and what didn't](https://github.com/usmannoor90/liftdrop/issues/new). For bugs, include your macOS version and About → Diagnostics → Copy.

## License

[MIT](LICENSE)
