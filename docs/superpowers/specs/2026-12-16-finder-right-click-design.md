# Tapwise right-click menu in Finder — design

Date: 2026-12-16 · Status: draft for approval

## Intent

Tapwise users get QuickRight-style actions **inside Finder's own right-click
menu**: native, the way Finder's own items look and behave, not a separate
Tapwise menu or a Services submenu. Every action can be switched on or off
from Tapwise's settings, and one main switch turns the whole thing on or off.
The goal is that a user who has QuickRight can turn it off and lose nothing
they use.

## Goals

- All QuickRight actions (list below) in Finder's right-click menu, on files,
  folders and empty space in a window.
- A new **Right-Click** page in Tapwise settings: a main switch, a switch per
  action, the order of the items, and the lists the actions need (templates,
  favourites, Copy To / Move To folders, terminal and editor apps).
- Works with the current build: SwiftPM, no Xcode project, no paid Apple
  developer account. (Proved by the spike: an ad-hoc signed, sandboxed Finder
  Sync extension loads, shows its items, and hands work to an unsandboxed app.)

## Non-goals

- Running the user's own shell scripts from the menu (QuickRight doesn't either).
- Translations: English only, like the rest of Tapwise.
- QuickRight's paid tip jar, menu icon "styles" beyond icons on/off.

## Anti-goals (failure even if it works)

- **Losing or overwriting a file.** No action ever replaces an existing file:
  name clashes get " 2", " 3"… like Finder. A failed move leaves the original
  where it was.
- **Any app or web page making Tapwise touch files.** Tapwise only acts on
  requests that come from its own extension, and only on what the user has
  selected in Finder (see Security).
- Slowing Finder down or making right-click lag.
- Breaking the existing Tapwise features or the Finder search bar work.

## The actions (QuickRight parity)

Checked against the menu text inside the QuickRight 2.3 installed on the
user's Mac (its Finder extension's English strings), not only its store page.
The settings page also gets **Enable all / Disable all** and **Reset order**.

Grouped as they appear in the menu. Each is one switch on the settings page.
"Default" is the switch's starting state.

| Group | Action | Default | Done by |
|---|---|---|---|
| New | New File ▸ Text, Rich Text, Markdown, Word, Excel, PowerPoint, Pages, Numbers, Keynote, WPS Writer / Spreadsheet / Presentation, HTML, Python, Swift, Shell, + user templates | on | Tapwise |
| New | New Folder (inside the right-clicked folder) | on | Tapwise |
| Edit | Cut / Paste (move) | on | Tapwise |
| Edit | Copy To ▸ / Move To ▸ (user's folders + last 5 used) | on | Tapwise |
| Edit | Duplicate | off | Tapwise |
| Edit | Dissolve Folder (contents up one level, then folder to Trash) | off | Tapwise |
| Edit | Delete Permanently (skips Trash, always asks first) | off | Tapwise |
| Copy | Copy Path (⌥: Windows-style path); empty space = current folder | on | extension |
| Copy | Copy Name | on | extension |
| Open | Open in ⟨any app the user adds⟩ (step 1, see Menu layout) | – | Tapwise |
| Open | Favourites ▸ user's folders | on | Tapwise |
| View | Hide / Show selected items; empty space = show/hide hidden files (all Finder windows, as ⌘⇧. does) | on | Tapwise |
| View | File Info (size, dates, permissions, MD5 / SHA-1 / SHA-256) | on | Tapwise |
| Archive | Compress to ZIP / Extract ZIP | on | Tapwise |
| Image | Convert to ▸ PNG, JPEG, HEIC, TIFF, BMP, GIF | on | Tapwise |
| Image | Compress Image | on | Tapwise |
| Image | Pick Colour from Screen (copies hex) | off | Tapwise |
| Icon | Extract Icon (PNG / ICNS) / Set Custom Icon… / Remove Custom Icon | off | Tapwise |
| Icon | Folder colour ▸ Red, Orange, Yellow, Green, Mint, Teal, Blue, Indigo, Purple, Pink, Brown, Gray | off | Tapwise |
| Image | Extract Colours (main colours of an image, click one to copy hex) | off | Tapwise |
| Open | Open Containing Folder in ▸ terminal / editor (on a file); Open Project in ▸ editor (on a folder) | on | Tapwise |
| Dev | Clear Xcode DerivedData (moves `~/Library/Developer/Xcode/DerivedData` contents to Trash, asks first) | off | Tapwise |

Actions that make a new item select it in Finder afterwards. Image and archive
actions write new files next to the originals, never in place.

**Cut / Paste works like Windows** (my call): Cut puts the files on the normal
clipboard with a Tapwise "cut" marker. Paste moves them if the marker is still
there; if anything else was copied since, the cut is cancelled. Paste after a
normal ⌘C copies, like Finder's Paste. Finder's own ⌥⌘V keeps working.

## How it works

```
Finder ──right-click──► TapwiseFinder.appex   (sandboxed, inside Tapwise.app)
                          builds the menu from the switches
                          does Copy Path / Copy Name itself
                          everything else ──request──► Tapwise.app (not sandboxed)
                                                        checks it, does the file work
```

Apple's sandbox stops the extension from changing files, so it only builds the
menu and passes each click to Tapwise, which already runs in the background.

### Pieces (all new files except where marked)

- `Sources/TapwiseFinder/` — the extension: an `FIFinderSync` subclass. Watches
  `/` **plus every mounted volume** (`mountedVolumeURLs`, skipping hidden
  ones), and re-lists them on `NSWorkspace.didMount` / `didUnmount`: `/` alone
  covers only the startup disk (seen in the spike; an exFAT USB drive got no
  menu until it was listed).
- **Speed:** `menu(for:)` builds the menu only from settings already in memory:
  no file reads, no waiting on Tapwise, no disk checks. The spike showed Finder
  keeps the extension running and asks it on every right-click; the only slow
  menu is the first one after the extension (re)starts.
- `Sources/TapwiseCore/RightClick.swift` — the action list, its defaults and
  order, the unique-name rule, Windows-path formatting. Pure logic, unit-tested.
- `Sources/Tapwise/RightClickActions.swift` — receives requests, checks them,
  does the work.
- `Sources/Tapwise/RightClickPage.swift` — the settings page.
- `App/FinderExtension-Info.plist`, `App/FinderExtension.entitlements`
  (app-sandbox only), `App/Templates/` (blank docx, xlsx, pptx, pages files).
- Edited: `Package.swift` (new target), `scripts/build-app.sh` (bundle and
  sign the extension), `MainWindow.swift` (one new `Page` case and its
  switch line), `main.swift` (start the request listener), README, CHANGELOG.

### Talking between the extension and Tapwise

**Requests (extension → Tapwise): distributed notifications**
(`DistributedNotificationCenter`), not a URL scheme. A URL scheme can be opened
by any web page; notifications only come from programs already running on the
Mac. A sandboxed process can't use `userInfo`, so the payload is the
notification's `object` string: a small JSON object with the action, the target
folder, the clicked items (from `selectedItemURLs()`, which is correct even when
the right-clicked item isn't selected) and the chosen option. Destinations
(Move To / Copy To folders, favourites, templates, apps) are sent as an **id
into Tapwise's own settings**, never as a path, so a request can't name a
destination Tapwise doesn't already know. At most 1,000 items per request;
more shows "too many items".

If Tapwise isn't running, the extension launches it and holds the request until
Tapwise posts "ready" (gives up after 5 s and beeps). Tapwise also posts "ready"
on every launch.

**Settings (Tapwise → extension): a JSON file** at
`~/Library/Application Support/Tapwise/right-click.json`, readable by the
extension through the `com.apple.security.temporary-exception.files.home-relative-path.read-only`
entitlement (allowed outside the App Store). Tapwise posts "settings changed"
so the extension reloads it. A file means the menu is right even before Tapwise
is running. Not Tapwise writing into the extension's container: that triggers
macOS's "access data from other apps" prompt. Not an App Group: needs a paid
Team ID.

**Verify first** (first step of the plan, a small spike): the extension posts a
notification Tapwise receives; the extension reads the settings file through
the entitlement and receives "settings changed". The existing spike only proved
a URL-scheme hand-off; its menu code is reusable, its hand-off code is not.

**Verified 2026-12-16** (ad-hoc signed spike): the sandboxed extension posted a
request whose `object` string Tapwise's stand-in received; it received the
reply notification with its `object` string; it read the settings file through
the home-relative read-only exception (path from `getpwuid`, not
`NSHomeDirectory()`). No prompts. No fallback needed.

### Security

- Any program on the Mac can post or listen to these notifications, so a
  request is treated as a claim, not a fact:
  - **Actions that only create new files** (New File / Folder, Copy To, ZIP,
    image convert, extract icon, duplicate) or only show or open something
    (File Info, Open in Terminal / Editor, Favourites) run directly. The worst
    a faked request can do is make a new, uniquely named file.
  - **Actions that move, hide, change or delete existing files** (Paste as
    move, Move To, Hide / Show, Set / Remove Icon, Dissolve, Delete
    Permanently) are checked against Finder's own selection and target folder
    (asked via the Apple Events permission the search bar already uses). If
    they match, the action runs. If not (for example the right-clicked item
    wasn't selected), Tapwise asks: "Move 3 items from Downloads to Projects?".
    Delete Permanently and Dissolve always ask.
- Requests carry paths the user right-clicked; other programs can see them.
  Accepted: they're local and Finder already exposes the same over Apple Events.
- Paths are handled as file URLs, never put into a shell command. Terminals,
  editors and `ditto` (zip) are launched with argument arrays.
- Delete Permanently and Dissolve Folder always show a confirmation with the
  item count. Delete Permanently is off by default.
- No network access, no new permissions beyond what Tapwise already asks for.

### Menu layout (user-controlled, added 2026-12-16 at the user's request)

The Right-Click page lets the user decide what shows where:

- **Places:** each action has checkboxes for *Empty space* (right-click in a
  window), *Folders* and *Files*. Places that make no sense for an action are
  shown as a dash (e.g. Copy Name on empty space). A selection with any file
  counts as *Files*; a single folder as *Folders*.
- **File types:** for actions shown on files, a list of extensions (e.g.
  `png, jpg, heic`); empty means all types. Every selected file must match.
- **Order:** drag rows to set the order in Finder's menu.
- **New File types:** a checkbox per type, grouped like the submenu.
- **Enable all / Disable all / Reset** buttons.
- Changes apply on the next right-click; no Finder restart.

- **Open in any app:** "Add app" lists installed editors and terminals (VS Code,
  Cursor, Zed, Sublime, Xcode, Terminal, iTerm, Warp, Ghostty, TextEdit) plus
  "Other App…". Each becomes an "Open in <App>" row with the app's icon and
  the same controls, and can be removed. Empty space or a folder opens that
  folder in the app; files open in it. Requests carry the app's id; Tapwise
  opens only apps on this list. Replaces step 2's fixed Terminal / Editor items.
- Rows can be moved with ↑ ↓ as well as by dragging.

Part of step 1, so the settings file format is settled before more actions.

### Turning it on and off

- **Main switch** on the Right-Click page. On: Tapwise runs
  `pluginkit -e use -i <extension id>`, which turns on the extension in System
  Settings (the spike did this with no prompt). Off: `pluginkit -e ignore`. The
  page reads `pluginkit -m` to show the true state, and links to System Settings
  if the user changed it there.
- **Per-action switches** hide the item from the menu straight away; no Finder
  restart.
- Off by default for new installs. The General page's setup checklist does not
  require it.

### Build and release

- `Package.swift`: executable target `TapwiseFinder`, linked with
  `-e _NSExtensionMain` and built with `-application-extension`.
- `build-app.sh`: build the extension universal (arm64 + x86_64) in the same
  `swift build` call, copy it to
  `Tapwise.app/Contents/PlugIns/TapwiseFinder.appex` with its Info.plist, sign
  the extension first (with its entitlements and
  `--identifier io.github.usmannoor90.Tapwise.FinderExtension`), then the app.
  Same identity both times: the release certificate or ad-hoc. No `--deep`.
- The extension shows up only once Tapwise is in a real folder like
  `/Applications`. macOS ignores it in temporary folders (seen in the spike)
  and probably while Gatekeeper runs the app from Downloads. README says so.
- Version bump: minor (new feature) — 2.1.0.

## Not working alongside the other session

The "Custom Finder search bar" session is editing `Prefs.swift`,
`MainWindow.swift`, `PressGuard.swift`, README and CHANGELOG in the main
checkout right now. This work:

1. starts only after that work is committed, on its own branch in its own
   worktree;
2. keeps its settings out of `Prefs.swift` (own keys, in `RightClickPage.swift`
   and `TapwiseCore/RightClick.swift`);
3. touches shared files only for the two-line `Page` case, one line in
   `main.swift`, `Package.swift`, `build-app.sh`, README and CHANGELOG — small
   merges if both land.

## Approaches considered

1. **Finder Sync extension** (picked). Items in Finder's own menu, including
   empty space. Needs the sandbox and a hand-off to Tapwise. Spike proved it
   works with ad-hoc signing.
2. **Services / Quick Actions.** Native, no extension, but items sit in a
   submenu and need a selection, so New File on empty space is impossible.
   Rejected: half the features can't work.
3. **Tapwise's own popup menu** on ⌥ + two-finger tap. No sandbox, simplest,
   but not Finder's menu. Rejected by the user: not native.

## Known limits

- iCloud Drive, Dropbox and network shares may not get the menu: Finder Sync
  extensions don't always run in File Provider folders. QuickRight needed
  extra work here; leave for a later version and say so in the README.
- The release certificate path is untested (the spike used ad-hoc). Check on
  the first tagged build.

## Delivery order

Each step is its own pull request, shippable alone:

1. Spike check of notifications both ways; extension in the build; main switch;
   Copy Path / Copy Name; New File (text types) / New Folder.
2. Cut / Paste, Copy To / Move To, Duplicate, Open in Terminal / Editor,
   Favourites, Hide / Show.
3. File Info and hashes, ZIP, image convert / compress, colour picker, icons,
   Dissolve, Delete Permanently, Office / Pages templates and user templates.
4. Item order on the settings page.

## Left to the builder

Menu titles and SF Symbol icons, the exact settings layout (follow the existing
pages), JPEG / compress quality, where Extract Icon saves (next to the item),
how long the "last 5 used" list is kept.

## Gap against QuickRight 2.3 and Vorssaint 3.4.6 (checked 2026-12-16 from their bundles)

Done in step 1: New File (text and code kinds), New Folder, Copy Path (⌥ Windows), Copy Name,
Cut / Paste Here, Open in any app (pin up to 3, rest under Open in ▸), external drives,
menu editor in a sample Finder window.

Still missing, proposed order:
1. ⌘X / ⌘V cut and paste with the keyboard in Finder (Vorssaint): goes in FinderKeys
   (PressGuard.swift) after the Finder search session lands; floating card listing cut
   files, hidden when Finder is in the background; progress across drives.
2. Copy To / Move To (up to 9 saved folders, recent targets), Copy Here, Duplicate.
3. Compress to ZIP / Decompress; image Convert (JPEG, PNG, HEIC, TIFF, GIF, BMP) and Compress.
4. Hide selected / Show hidden / toggle hidden files; Dissolve Folder; Permanently Delete
   (confirm first).
5. Office, iWork and WPS templates plus the user's own template files in New File.
6. Favorite folders submenu; Open Terminal Here; Smart Open (per-extension preferred app).
7. File Info and Hash (MD5, SHA-1, SHA-256); Extract Icon; folder colours and custom icons;
   Extract Colors.
8. Developer: Clear DerivedData, Open Project in, Open Containing Folder.
9. iCloud Drive / OneDrive folders (Finder Sync can't reach them; QuickRight uses a modifier +
   right-click with Accessibility).
