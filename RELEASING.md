# Releasing Tapwise

Checklist for every change pushed to GitHub. (Written for humans and for AI
coding assistants working on this repo.)

## Every change

1. Keep the tuning constants in `Sources/TapwiseCore/Gestures.swift` unless a
   new measurement of real touches says otherwise; note the measurement in the
   comment next to the constant.
2. Run the tests: `swift test`. A gesture fix gets a new scenario in
   `Tests/TapwiseCoreTests/GestureTests.swift`.
3. Add a line under `## [Unreleased]` in `CHANGELOG.md` (create the heading if
   it is missing): Added / Changed / Fixed, in plain words a user understands.
4. If the change is visible to users (menu, install steps, permissions),
   update `README.md`.
5. Commit on a branch, open a pull request. CI runs the tests and builds the
   app on every pull request.

## Cutting a release

1. Pick the version (semver): bug fix -> patch, new feature or toggle -> minor,
   breaking install/migration -> major.
2. Rename `## [Unreleased]` in `CHANGELOG.md` to `## [x.y.z] - YYYY-MM-DD`.
3. Set `CFBundleShortVersionString` and `CFBundleVersion` in `App/Info.plist`
   to `x.y.z`.
4. Check locally: `swift test && scripts/build-app.sh`, open
   `dist/Tapwise.app`, tap, double-tap a folder, tap-tap-drag, two-finger tap.
5. Merge to `main`, then tag and push:
   ```bash
   git tag vX.Y.Z && git push origin vX.Y.Z
   ```
   The Release workflow builds `Tapwise.zip` and publishes a GitHub release
   whose notes are that CHANGELOG section.
6. Update the README download link if the asset name changed.

## Logo

The icon is drawn by `scripts/make-icon.swift`. After editing it run
`scripts/make-icns.sh`, which rewrites `App/AppIcon.icns` and `docs/logo.png`.

## Signing

Builds are ad-hoc signed (free). macOS ties the Accessibility grant to the
exact build, so release notes for every update must remind users to re-tick
Tapwise in System Settings > Privacy & Security > Accessibility (or remove it
with "-" and add it again). A paid Apple Developer ID would remove that step
and the Gatekeeper warning.
