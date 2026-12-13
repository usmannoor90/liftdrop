#!/bin/bash
# Builds dist/Tapwise.app (universal, ad-hoc signed) and dist/Tapwise.zip.
# Usage: scripts/build-app.sh            (needs Xcode or the Command Line Tools)
set -euo pipefail
cd "$(dirname "$0")/.."

APP=dist/Tapwise.app
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Universal binary: Apple silicon and Intel (own scratch path: a multi-arch build
# in .build breaks `swift test` with the Command Line Tools).
swift build -c release --arch arm64 --arch x86_64 --scratch-path .build/universal
cp "$(swift build -c release --arch arm64 --arch x86_64 --scratch-path .build/universal --show-bin-path)/Tapwise" "$APP/Contents/MacOS/Tapwise"
cp App/Info.plist "$APP/Contents/"
cp App/AppIcon.icns "$APP/Contents/Resources/"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# Ad-hoc signature: free, but macOS ties the Accessibility grant to this exact
# build, so after an update re-tick Tapwise in Privacy & Security > Accessibility.
codesign --force --sign - --identifier io.github.usmannoor90.Tapwise "$APP"
codesign --verify --strict "$APP"

ditto -c -k --keepParent "$APP" dist/Tapwise.zip
echo "Built $APP ($(du -sh "$APP" | cut -f1)) and dist/Tapwise.zip ($(du -h dist/Tapwise.zip | cut -f1))"
