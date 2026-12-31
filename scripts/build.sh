#!/bin/bash
# 編譯並打包成 dist/Meow Cursor.app 和給別人下載的 zip。可重複執行，不安裝、不啟動 app。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="0.4"
APP="$ROOT/dist/Meow Cursor.app"
ZIP="$ROOT/dist/Meow-Cursor-$VERSION.zip"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/catcursor.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

echo "1/5 編譯"
# 預設 universal（arm64 + x86_64）：zip 是給別人下載的，Intel 和 Apple Silicon 都要能跑。
# 只編本機架構：MEOW_NATIVE=1 scripts/build.sh。$ARCHS 不加引號是故意的字串展開
# （macOS 內建 bash 3.2 的空陣列配 set -u 會出錯，不能用陣列）。
ARCHS="--arch arm64 --arch x86_64"
if [ "${MEOW_NATIVE:-}" = "1" ]; then ARCHS=""; fi
# shellcheck disable=SC2086
swift build -c release --package-path "$ROOT" $ARCHS
# shellcheck disable=SC2086
BIN="$(swift build -c release --package-path "$ROOT" $ARCHS --show-bin-path)/CatCursor"
if [ -n "$ARCHS" ]; then
  GOT="$(lipo -archs "$BIN")"
  case " $GOT " in *" arm64 "*) ;; *) echo "universal binary 缺 arm64：$GOT" >&2; exit 1 ;; esac
  case " $GOT " in *" x86_64 "*) ;; *) echo "universal binary 缺 x86_64：$GOT" >&2; exit 1 ;; esac
  echo "架構：$GOT"
fi

echo "2/5 組裝"
NEW="$WORK/Meow Cursor.app"
mkdir -p "$NEW/Contents/MacOS" "$NEW/Contents/Resources"
cp "$BIN" "$NEW/Contents/MacOS/CatCursor"
# 編譯器會把原始碼的完整路徑（含電腦帳號名稱）寫進執行檔，拿掉
strip -S -x "$NEW/Contents/MacOS/CatCursor"
# 不附任何貓：cats/ 裡的是開發用的範例，使用者第一次打開會做自己的
cp -R "$ROOT"/locales/*.lproj "$NEW/Contents/Resources/"
cat > "$NEW/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>zh-Hant</string>
	<key>CFBundleDisplayName</key><string>Meow Cursor</string>
	<key>CFBundleExecutable</key><string>CatCursor</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIdentifier</key><string>local.catcursor</string>
	<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
	<key>CFBundleName</key><string>Meow Cursor</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$VERSION</string>
	<key>CFBundleVersion</key><string>$VERSION</string>
	<key>CFBundleDocumentTypes</key>
	<array><dict>
		<key>CFBundleTypeName</key><string>Meow Cursor Cat</string>
		<key>CFBundleTypeRole</key><string>Editor</string>
		<key>LSHandlerRank</key><string>Owner</string>
		<key>LSItemContentTypes</key><array><string>local.catcursor.cat</string></array>
	</dict></array>
	<key>UTExportedTypeDeclarations</key>
	<array><dict>
		<key>UTTypeIdentifier</key><string>local.catcursor.cat</string>
		<key>UTTypeDescription</key><string>Meow Cursor Cat</string>
		<key>UTTypeConformsTo</key><array><string>public.json</string></array>
		<key>UTTypeTagSpecification</key><dict><key>public.filename-extension</key><array><string>meowcat</string></array></dict>
	</dict></array>
	<key>LSHasLocalizedDisplayName</key><true/>
	<key>LSApplicationCategoryType</key><string>public.app-category.entertainment</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>LSUIElement</key><true/>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST
plutil -lint -s "$NEW/Contents/Info.plist"

echo "3/5 圖示"
# 重做 fork 圖示（黑貓+三花 template）：scripts/icon.sh；用自己的貓：CatCursor --cats <資料夾> --panel-shot x.iconset，再 iconutil -c icns x.iconset -o assets/AppIcon.icns
cp "$ROOT/assets/AppIcon.icns" "$NEW/Contents/Resources/"

echo "4/5 簽章"
xattr -cr "$NEW"
codesign --force --sign - "$NEW"
codesign --verify --strict "$NEW"

echo "5/5 檢查 bundle 不靠專案資料夾也能用"
(cd / && "$NEW/Contents/MacOS/CatCursor" --panel-shot "$WORK/check/panel.png" >/dev/null)
[ -s "$WORK/check/panel-welcome.png" ] || { echo "bundle 畫不出引導頁" >&2; exit 1; }
[ ! -e "$NEW/Contents/Resources/cats" ] || { echo "bundle 裡不該有貓" >&2; exit 1; }
! LC_ALL=C /usr/bin/grep -rqaF "$HOME" "$NEW" || { echo "bundle 裡有個人路徑 $HOME" >&2; exit 1; }

# 全部成功才換掉舊的
mkdir -p "$ROOT/dist"
rm -rf "$APP"
ditto "$NEW" "$APP"
rm -f "$ZIP"
ditto -c -k --norsrc --noextattr --noqtn --keepParent "$NEW" "$ZIP"
echo "完成：$APP"
echo "下載檔：$ZIP"
