# Finder right-click menu, step 1 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a Finder Sync extension inside Tapwise.app with a main switch, Copy Path / Copy Name, New File (text types) and New Folder, on the startup disk and external drives.

**Architecture:** A sandboxed `FIFinderSync` extension (`TapwiseFinder.appex`) builds the menu from a settings JSON file and does copy actions itself; file-creating actions go to Tapwise as distributed notifications carrying a JSON `object` string. Pure logic (action list, settings, request format, naming rules) lives in `TapwiseCore` and is unit-tested.

**Tech Stack:** Swift 5.9 SwiftPM, AppKit, FinderSync framework, Swift Testing, `pluginkit`, `codesign`.

**Spec:** `docs/superpowers/specs/2026-12-16-finder-right-click-design.md` (delivery step 1).

## Global Constraints

- Work starts only after the "Custom Finder search bar" work is committed to `main`. Branch `finder-right-click` in its own worktree (superpowers:using-git-worktrees). Do not edit `Prefs.swift`, `FinderSearch.swift`, `PressGuard.swift`.
- macOS floor stays 13.0 (`Package.swift` `.macOS(.v13)`, `LSMinimumSystemVersion` 13.0).
- No new dependencies. No network. No paid Team ID features (no App Groups).
- Extension bundle id `io.github.usmannoor90.Tapwise.FinderExtension`; codesign `--identifier` the same.
- Settings file: `~/Library/Application Support/Tapwise/right-click.json`.
- Notification names: `io.github.usmannoor90.Tapwise.rc.request`, `.rc.ready`, `.rc.settingsChanged`.
- No action ever overwrites a file: clashes become `name 2.ext`, `name 3.ext`… (Finder style).
- At most 1,000 items per request.
- Main switch is off by default for new installs.
- Commits: no "Co-Authored-By: Claude" or "Generated with Claude Code" lines. CHANGELOG line under `## [Unreleased]`; README updated; version 2.1.0 is set only at release time.

## Review Focus

1. **A file named `untitled.txt` already exists, and `untitled 2.txt` too** → the new file is `untitled 3.txt`; nothing is overwritten. (Task 2 `uniqueURLSkipsTakenNames`.)
2. **Read-only or full drive (e.g. NTFS USB stick)** → New File shows an alert with the system's error, no crash. (Task 4 `createFailsOnReadOnlyFolder`.)
3. **Tapwise not running when the item is clicked** → extension launches it, the file still appears within 5 s; if not, a beep and no stray file later. (Task 4 manual check.)
4. **Names with spaces, emoji, `:` or non-Latin letters** → Copy Path / Copy Name copy them exactly; requests round-trip through JSON unchanged. (Task 2 `requestRoundTripsUnicodePaths`.)
5. **A drive plugged in after Finder started** → the menu appears on it without restarting Finder. (Task 3 manual check.)

---

### Task 1: Verify the notification and settings-file channel (throwaway spike)

Not committed. Done in the scratchpad, extending the existing spike at `/private/tmp/claude-501/s/872802645223/scratchpad/finder-spike` (installed at `~/Applications/TapwiseSpike.app`).

- [ ] **Step 1:** Add the entitlement `com.apple.security.temporary-exception.files.home-relative-path.read-only` = `["/Library/Application Support/Tapwise/"]` to the spike's `ext.entitlements`; in `init`, read `~/Library/Application Support/Tapwise/right-click.json` (use `getpwuid(getuid()).pw_dir`, not `NSHomeDirectory()`, which points into the container) and log its contents.
- [ ] **Step 2:** In the spike's New Text File action, replace the URL-scheme hand-off with `DistributedNotificationCenter.default().postNotificationName(.init("io.github.usmannoor90.Tapwise.rc.request"), object: json, userInfo: nil, deliverImmediately: true)`; the host app observes it and creates the file.
- [ ] **Step 3:** Host app posts `.rc.settingsChanged`; extension observes it and logs.
- [ ] **Step 4:** Rebuild, sign, `killall Finder`, right-click. Expected in `log stream --predicate 'subsystem == "TapwiseSpike"'`: file contents logged, file created, "settingsChanged" logged.
- [ ] **Step 5:** Record the result in the spec under "Talking between the extension and Tapwise". If notifications into the extension fail, the extension re-reads the settings file at each `beginObservingDirectory` instead (still no read in `menu(for:)`). If the file read fails, stop and ask the user.

### Task 2: Core logic in TapwiseCore

**Files:**
- Create: `Sources/TapwiseCore/RightClick.swift`
- Test: `Tests/TapwiseCoreTests/RightClickTests.swift`

**Interfaces — Produces:**
```swift
public enum RCAction: String, Codable, CaseIterable, CodingKeyRepresentable { case newFile, newFolder, copyPath, copyName }  // CodingKeyRepresentable: dictionary encodes as a JSON object
public struct RCSettings: Codable, Equatable {
    public var enabled: Bool            // main switch, default false
    public var actions: [RCAction: Bool] // default: all true
    public static let `default`: RCSettings
    public func isOn(_ a: RCAction) -> Bool   // enabled && actions[a, default: true]
}
public enum RCFileType: String, Codable, CaseIterable { case txt, md, html, py, swift, sh }
public struct RCRequest: Codable, Equatable {
    public var action: RCAction; public var target: String; public var items: [String]; public var option: String?
    public func encoded() -> String?            // nil when items.count > 1000
    public static func decode(_ s: String) -> RCRequest?
}
public func rcUniqueURL(in dir: URL, base: String, ext: String?, exists: (URL) -> Bool) -> URL
public func rcWindowsPath(_ posix: String) -> String
public enum RCNames { static let request, ready, settingsChanged: String; static let settingsPath: String /* relative to home */ }
```

- [ ] **Step 1: Write the failing tests** in `RightClickTests.swift` (`@Suite struct RightClickTests`, `import Testing`, `@testable import TapwiseCore`):
  - `defaultsAreOffWithAllActions`: `RCSettings.default.enabled == false`; with `enabled = true`, `isOn` is true for every `RCAction`.
  - `disabledActionIsOff`: `actions[.copyName] = false` → `isOn(.copyName) == false`, `isOn(.copyPath) == true`.
  - `uniqueURLSkipsTakenNames`: taken = `untitled.txt`, `untitled 2.txt` → `rcUniqueURL(in: /tmp/x, base: "untitled", ext: "txt")` ends in `untitled 3.txt`; folder (`ext: nil`) with `untitled folder` taken → `untitled folder 2`.
  - `requestRoundTripsUnicodePaths`: items `["/Volumes/New Volume/naïve 📁/a:b.txt"]` → `decode(encoded()!) == original`.
  - `requestOverLimitIsRejected`: 1,001 items → `encoded() == nil`; 1,000 → non-nil.
  - `windowsPath`: `"/Users/me/a b/c.txt"` → `"\\Users\\me\\a b\\c.txt"`; `"/Volumes/New Volume/x"` → `"New Volume:\\x"`.
  - `settingsRoundTrip`: JSON encode/decode of a non-default `RCSettings` is equal.
- [ ] **Step 2:** `swift test --filter RightClickTests` → FAIL (symbols not defined).
- [ ] **Step 3:** Implement `RightClick.swift`. `rcUniqueURL` tries `base.ext`, then `base 2.ext` upward. `RCSettings` must decode a file missing keys (newer actions) by falling back to defaults — custom `init(from:)` with `decodeIfPresent`.
- [ ] **Step 4:** `swift test` → all pass, including existing suites.
- [ ] **Step 5:** Commit `Add right-click menu core: actions, settings, requests, naming`.

### Task 3: The Finder extension in the build

**Files:**
- Modify: `Package.swift` — add `.executableTarget(name: "TapwiseFinder", dependencies: ["TapwiseCore"], swiftSettings: [.unsafeFlags(["-application-extension"])], linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"]), .linkedFramework("FinderSync")])`
- Create: `Sources/TapwiseFinder/FinderSync.swift`, `App/FinderExtension-Info.plist`, `App/FinderExtension.entitlements`
- Modify: `scripts/build-app.sh`

**Interfaces — Consumes:** Task 2's `RCSettings`, `RCAction`, `RCFileType`, `RCRequest`, `RCNames`, `rcWindowsPath`.

- [ ] **Step 1:** `FinderSync.swift`: `@objc(TapwiseFinderSync) final class TapwiseFinderSync: FIFinderSync`. On init: load settings into a stored property, watch `/` + `mountedVolumeURLs(.skipHiddenVolumes)`, re-list on `NSWorkspace.didMount`/`didUnmount`, observe `settingsChanged` (reload). `menu(for:)` returns `nil` when `!settings.enabled`; otherwise items for each `isOn` action: "New File ▸" (submenu of `RCFileType`, only for `.contextualMenuForContainer` and `.contextualMenuForItems` on a single folder), "New Folder", "Copy Path" (⌥ held → `rcWindowsPath`; no selection → target folder), "Copy Name". Menu built only from memory.
- [ ] **Step 2:** New File / New Folder post an `RCRequest` (`option` = file type raw value). If no Tapwise process is running (`NSRunningApplication.runningApplications(withBundleIdentifier: "io.github.usmannoor90.Tapwise")` empty), launch it with `NSWorkspace.shared.openApplication(at:)` using the app URL two levels above the appex bundle, hold the request until `ready` arrives, give up after 5 s with `NSSound.beep()`.
- [ ] **Step 3:** `App/FinderExtension-Info.plist`: as the spike's, with `CFBundleIdentifier io.github.usmannoor90.Tapwise.FinderExtension`, `CFBundleExecutable TapwiseFinder`, `NSExtensionPrincipalClass TapwiseFinderSync`, version strings copied from `App/Info.plist` by the build script. Entitlements: `app-sandbox` + the home-relative read-only exception from Task 1.
- [ ] **Step 4:** `build-app.sh`: after copying the app binary, copy `TapwiseFinder` from the same universal build into `$APP/Contents/PlugIns/TapwiseFinder.appex/Contents/MacOS/`, copy the plist (set both version keys from `App/Info.plist` with `PlistBuddy`), `plutil -lint`. Sign the appex first (both branches: certificate and ad-hoc) with `--entitlements App/FinderExtension.entitlements --identifier io.github.usmannoor90.Tapwise.FinderExtension`, then the app as today. Keep `codesign --verify --strict` on the app and add it for the appex.
- [ ] **Step 5:** Verify: `swift test && scripts/build-app.sh` succeeds; `lipo -archs dist/Tapwise.app/Contents/PlugIns/TapwiseFinder.appex/Contents/MacOS/TapwiseFinder` → `x86_64 arm64`; `codesign -d --entitlements - <appex>` shows `app-sandbox`.
- [ ] **Step 6:** Manual: remove the spike (`pluginkit -r ~/Applications/TapwiseSpike.app/Contents/PlugIns/SpikeFinder.appex`, delete the app), copy `dist/Tapwise.app` to `/Applications`, `pluginkit -e use -i io.github.usmannoor90.Tapwise.FinderExtension`, write a settings file with `enabled: true`, `killall Finder`. Right-click on Macintosh HD and on an external drive: Copy Path / Copy Name work (⌥ gives the Windows form). Plug a drive in after Finder started → menu appears there (Review Focus 5). Second and later right-clicks open as fast as Finder's own menu.
- [ ] **Step 7:** Commit `Finder extension: menu, Copy Path, Copy Name, all drives`.

### Task 4: Tapwise handles New File / New Folder

**Files:**
- Create: `Sources/Tapwise/RightClickActions.swift`
- Modify: `Sources/Tapwise/main.swift` (one line in `applicationDidFinishLaunching`: `RightClickActions.shared.start()`)
- Test: `Tests/TapwiseCoreTests/RightClickTests.swift` (the file-system part goes in Core so it is testable)

**Interfaces:**
- Produces in Core: `public func rcCreate(_ req: RCRequest, fm: FileManager = .default) throws -> URL` — creates an empty file (`RCFileType`) or folder named via `rcUniqueURL` (`untitled.<ext>` / `untitled folder`) in `req.target`; throws if `target` isn't an existing directory or creation fails.
- Produces in app: `final class RightClickActions { static let shared; func start() }` — observes `RCNames.request`, decodes, runs `rcCreate` on a background queue, then on main: `NSWorkspace.shared.activateFileViewerSelecting([url])`, or `NSAlert` with the error's `localizedDescription`. Posts `RCNames.ready` from `start()`.

- [ ] **Step 1: Failing tests:** `createMakesUniqueFile` (temp dir already holding `untitled.txt` → returns `untitled 2.txt`, file exists, size 0, original untouched); `createMakesFolder` (`newFolder` → `untitled folder` directory); `createFailsOnMissingTarget` (target path doesn't exist → throws, nothing created); `createFailsOnReadOnlyFolder` (temp dir with permissions `0o555` → throws).
- [ ] **Step 2:** `swift test --filter RightClickTests` → the four new tests FAIL.
- [ ] **Step 3:** Implement `rcCreate` and `RightClickActions`. Create with `FileManager.createFile` / `createDirectory(withIntermediateDirectories: false)`, never with a shell.
- [ ] **Step 4:** `swift test` → all pass.
- [ ] **Step 5:** Manual: with Tapwise running, New File ▸ Markdown on Macintosh HD and on the external drive → `untitled.md` appears selected; again → `untitled 2.md`. Quit Tapwise, click New Folder → Tapwise starts and the folder appears (Review Focus 3).
- [ ] **Step 6:** Commit `Tapwise creates new files and folders from the Finder menu`.

### Task 5: Right-Click settings page and main switch

**Files:**
- Create: `Sources/Tapwise/RightClickPage.swift`
- Modify: `Sources/Tapwise/MainWindow.swift` — add `case rightClick = "Right-Click"` to `Page` (symbol `"contextualmenu.and.cursorarrow"`) and `case .rightClick: RightClickPage()` in the detail switch. Nothing else in that file.

**Interfaces — Produces:** `enum RCStore { static func load() -> RCSettings; static func save(_ s: RCSettings) }` (in `RightClickPage.swift`): writes the JSON atomically to the settings path, creating the folder, then posts `RCNames.settingsChanged`. `enum RCExtension { static var isOn: Bool; static func set(_ on: Bool) }` runs `/usr/bin/pluginkit` with `-m -i <id>` (on when the line starts with `+`) / `-e use|ignore -i <id>` via `Process` with an argument array.

- [ ] **Step 1:** Page layout, following `FinderPage` (Form, Sections, `.toggleStyle(.switch)`, `Box` instead of `@State`): main switch "Tapwise items in Finder's right-click menu" → `RCExtension.set` + `RCStore.save(enabled:)`; one switch per `RCAction` with a one-line description, disabled while the main switch is off; footer: "Works in Finder windows on every drive, not on the Desktop. If items don't show, check System Settings → General → Login Items & Extensions → Finder." with a button that opens `x-apple.systempreferences:com.apple.LoginItems-Settings.extension`.
- [ ] **Step 2:** On page appear, if `RCExtension.isOn` disagrees with the saved `enabled`, show the real state (the user changed it in System Settings) and save it.
- [ ] **Step 3:** `swift build` succeeds; `swift test` passes.
- [ ] **Step 4:** Manual: switching an action off removes it from the next right-click with no Finder restart; main switch off removes all Tapwise items and `pluginkit -m` shows `-`; on again shows `+` and the items.
- [ ] **Step 5:** Commit `Right-Click settings page with main and per-action switches`.

### Task 6: Docs and release checks

**Files:** Modify `README.md`, `CHANGELOG.md`.

- [ ] **Step 1:** CHANGELOG under `## [Unreleased]` → `### Added`: "Right-click menu in Finder (Right-Click page): New File, New Folder, Copy Path and Copy Name, on every drive. Off until you turn it on."
- [ ] **Step 2:** README: a "Right-click menu" section — what it adds, how to turn it on, that Tapwise must be in `/Applications` (not run from Downloads) for Finder to see it, works in Finder windows not on the Desktop, iCloud/Dropbox/network folders not yet.
- [ ] **Step 3:** Full check per RELEASING.md: `swift test && scripts/build-app.sh`, open `dist/Tapwise.app`, tap, double-tap a folder, tap-tap-drag, two-finger tap still work; repeat Task 3 Step 6 and Task 4 Step 5 on the built app.
- [ ] **Step 4:** Commit `Docs for the Finder right-click menu`; push the branch and open a PR (body without Claude attribution lines).
