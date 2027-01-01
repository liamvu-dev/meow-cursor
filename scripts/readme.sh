#!/bin/bash
# Regenerate README artwork into docs/images/ (macOS; needs the app
# renderer). Hero/gallery stills come from --preview.
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
mkdir -p docs/images
.build/release/CatCursor --preview docs/images
ls -l docs/images
