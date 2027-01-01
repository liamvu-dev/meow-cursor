#!/bin/bash
# Build dist/Meow Cursor.app and a downloadable zip. Repeatable;
# does not install or launch the app. Universal (arm64 + x86_64) by
# default; MEOW_NATIVE=1 builds only the host architecture.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="0.5"
APP="$ROOT/dist/Meow Cursor.app"
ZIP="$ROOT/dist/Meow-Cursor-$VERSION.zip"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/catcursor.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

echo "1/5 compile"
ARCHS="--arch arm64 --arch x86_64"
if [ "${MEOW_NATIVE:-}" = "1" ]; then ARCHS=""; fi
# shellcheck disable=SC2086
swift build -c release --package-path "$ROOT" $ARCHS
# shellcheck disable=SC2086
BIN="$(swift build -c release --package-path "$ROOT" $ARCHS --show-bin-path)/CatCursor"
if [ -n "$ARCHS" ]; then
  GOT="$(lipo -archs "$BIN")"
  case " $GOT " in *" arm64 "*) ;; *) echo "universal binary missing arm64: $GOT" >&2; exit 1 ;; esac
  case " $GOT " in *" x86_64 "*) ;; *) echo "universal binary missing x86_64: $GOT" >&2; exit 1 ;; esac
  echo "archs: $GOT"
fi

echo "2/5 assemble"
NEW="$WORK/Meow Cursor.app"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
cp "$BIN" "$NEW/Contents/MacOS/CatCursor"
strip -S -x "$NEW/Contents/MacOS/CatCursor"
cp -R "$ROOT"/locales/*.lproj "$NEW/Contents/Resources/"
cat > "$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>CFBundleDevelopmentRegion</key><string>en</string>
\t<key>CFBundleDisplayName</key><string>Meow Cursor</string>
\t<key>CFBundleExecutable</key><string>CatCursor</string>
\t<key>CFBundleIconFile</key><string>AppIcon</string>
\t<key>CFBundleIdentifier</key><string>local.catcursor</string>
\t<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
\t<key>CFBundleName</key><string>Meow Cursor</string>
\t<key>CFBundlePackageType</key><string>APPL</string>
\t<key>CFBundleShortVersionString</key><string>$VERSION</string>
\t<key>CFBundleVersion</key><string>$VERSION</string>
\t<key>LSApplicationCategoryType</key><string>public.app-category.entertainment</string>
\t<key>LSMinimumSystemVersion</key><string>14.0</string>
\t<key>LSUIElement</key><true/>
\t<key>NSHighResolutionCapable</key><true/>
\t<key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST
plutil -lint -s "$NEW/Contents/Info.plist"

echo "3/5 icon"
cp "$ROOT/assets/AppIcon.icns" "$NEW/Contents/Resources/"

echo "4/5 ad-hoc sign"
xattr -cr "$NEW"
codesign --force --sign - "$NEW"
codesign --verify --strict "$NEW"

echo "5/5 bundle self-check"
(cd / && "$NEW/Contents/MacOS/CatCursor" --panel-shot "$WORK/check/panel.png" >/dev/null)
[ -s "$WORK/check/panel.png" ] || { echo "bundle cannot render the settings panel" >&2; exit 1; }
! LC_ALL=C /usr/bin/grep -rqaF "$HOME" "$NEW" || { echo "bundle contains personal path $HOME" >&2; exit 1; }

mkdir -p "$ROOT/dist"
rm -rf "$APP"
ditto "$NEW" "$APP"
rm -f "$ZIP"
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$NEW" "$ZIP"
echo "done: $APP"
echo "zip: $ZIP"
