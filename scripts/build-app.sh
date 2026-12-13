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
swift build -c release --arch arm64 --arch x86_64 --scratch-path .build-universal
cp "$(swift build -c release --arch arm64 --arch x86_64 --scratch-path .build-universal --show-bin-path)/Tapwise" "$APP/Contents/MacOS/Tapwise"
cp App/Info.plist "$APP/Contents/"
cp App/AppIcon.icns "$APP/Contents/Resources/"
plutil -lint "$APP/Contents/Info.plist" >/dev/null

# Signing. With TAPWISE_P12 (+ TAPWISE_P12_PASSWORD) every build is signed with
# the same certificate, so macOS keeps the Accessibility permission across
# updates. Without it the build is ad-hoc signed: macOS then ties the permission
# to this exact build and asks again after every update.
if [[ -n "${TAPWISE_P12:-}" ]]; then
    tmp="$(mktemp -d)"
    kc="$tmp/tapwise.keychain-db"
    kcpw="$(uuidgen)"
    old_list="$(security list-keychains -d user | tr -d '"')"
    trap 'security list-keychains -d user -s $old_list; security delete-keychain "$kc" 2>/dev/null; rm -rf "$tmp"' EXIT
    security create-keychain -p "$kcpw" "$kc"
    # codesign only finds identities in keychains on the search list.
    security list-keychains -d user -s "$kc" $old_list
    security unlock-keychain -p "$kcpw" "$kc"
    security import "$TAPWISE_P12" -k "$kc" -P "$TAPWISE_P12_PASSWORD" -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$kcpw" "$kc" >/dev/null
    identity="$(security find-identity -p codesigning "$kc" | awk '/Tapwise Code Signing/ {print $2; exit}')"
    codesign --force --keychain "$kc" --sign "$identity" --identifier io.github.usmannoor90.Tapwise "$APP"
else
    codesign --force --sign - --identifier io.github.usmannoor90.Tapwise "$APP"
fi
codesign --verify --strict "$APP"
codesign -d -r- "$APP" 2>&1 | grep designated

ditto -c -k --keepParent "$APP" dist/Tapwise.zip
echo "Built $APP ($(du -sh "$APP" | cut -f1)) and dist/Tapwise.zip ($(du -h dist/Tapwise.zip | cut -f1))"
