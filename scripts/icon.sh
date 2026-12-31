#!/bin/bash
# 重做 app 圖示 assets/AppIcon.icns：fork 固定用黑貓 starter + 三花 template（都是 chibi 體型），
# 不用任何人自己的貓。改了貓臉/體型之後在 Mac 上跑一次，再 commit 新的 icns。
set -euo pipefail
cd "$(dirname "$0")/.."
command -v iconutil >/dev/null || { echo "需要 iconutil（macOS 內建）" >&2; exit 1; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
swift build -c release
.build/release/CatCursor --icon "$tmp/AppIcon.iconset"
iconutil -c icns "$tmp/AppIcon.iconset" -o assets/AppIcon.icns
ls -l assets/AppIcon.icns
