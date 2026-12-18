#!/bin/bash
# Regenerates App/AppIcon.icns, docs/logo.png, docs/apple-touch-icon.png and docs/brand/icon-1024.png
# from scripts/make-icon.swift.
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
# iPhone/iPad home-screen icon for the website.
sips -z 180 180 "$tmp/icon.png" --out docs/apple-touch-icon.png >/dev/null
mkdir -p docs/brand && cp "$tmp/icon.png" docs/brand/icon-1024.png
rm -rf "$tmp"
echo "Wrote App/AppIcon.icns, docs/logo.png, docs/apple-touch-icon.png and docs/brand/icon-1024.png"
