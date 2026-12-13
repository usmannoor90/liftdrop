#!/bin/bash
# Regenerates App/AppIcon.icns and docs/logo.png from scripts/make-icon.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
swift scripts/make-icon.swift "$tmp/icon.png"
mkdir "$tmp/AppIcon.iconset"
for s in 16 32 128 256 512; do
    sips -z $s $s "$tmp/icon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s * 2)) $((s * 2)) "$tmp/icon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$tmp/AppIcon.iconset" -o App/AppIcon.icns
sips -z 256 256 "$tmp/icon.png" --out docs/logo.png >/dev/null
rm -rf "$tmp"
echo "Wrote App/AppIcon.icns and docs/logo.png"
