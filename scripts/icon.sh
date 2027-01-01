#!/bin/bash
# Regenerate assets/AppIcon.icns from the black cat (macOS only).
set -euo pipefail
cd "$(dirname "$0")/.."
command -v iconutil >/dev/null || { echo "needs iconutil (built into macOS)" >&2; exit 1; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
swift build -c release
.build/release/CatCursor --icon "$tmp/AppIcon.iconset"
iconutil -c icns "$tmp/AppIcon.iconset" -o assets/AppIcon.icns
ls -l assets/AppIcon.icns
