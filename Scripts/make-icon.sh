#!/bin/bash
# Renders the app icon and packs it as an .icns file.
# Usage: Scripts/make-icon.sh <output.icns>
set -euo pipefail
output="$1"
script_dir="$(cd "$(dirname "$0")" && pwd)"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

swiftc -O "$script_dir/make-icon.swift" -o "$tmp/make-icon"
"$tmp/make-icon" "$tmp/AppIcon.png"
mkdir "$tmp/AppIcon.iconset"
for s in 16 32 128 256 512; do
    sips -z $s $s "$tmp/AppIcon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$tmp/AppIcon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
mkdir -p "$(dirname "$output")"
iconutil -c icns "$tmp/AppIcon.iconset" -o "$output"
