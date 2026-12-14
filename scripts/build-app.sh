#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-${VERSION:-0.1.0}}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
APP="$ROOT/dist/DayCue.app"
BUILD_DIR="$ROOT/build"
ICONSET="$BUILD_DIR/AppIcon.iconset"
ICON_SOURCE="$ROOT/Resources/Assets/AppIcon-1024.png"
ICNS="$BUILD_DIR/AppIcon.icns"

mkdir -p "$BUILD_DIR" "$ROOT/dist"

echo "==> Preparing design-aligned assets (icon + character artwork)"
swift "$ROOT/scripts/prepare-assets.swift" >/dev/null
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for spec in "16 icon_16x16.png" "32 icon_16x16@2x.png" "32 icon_32x32.png" "64 icon_32x32@2x.png" \
            "128 icon_128x128.png" "256 icon_128x128@2x.png" "256 icon_256x256.png" "512 icon_256x256@2x.png" \
            "512 icon_512x512.png" "1024 icon_512x512@2x.png"; do
    size="${spec%% *}"
    name="${spec#* }"
    sips -z "$size" "$size" "$ICON_SOURCE" --out "$ICONSET/$name" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$ICNS"

echo "==> Building universal release binary (arm64 + x86_64)"
swift build -c release --arch arm64 --arch x86_64 --product DayCue
BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path | tail -n 1)"
BINARY="$BIN_DIR/DayCue"
if [ ! -x "$BINARY" ]; then
    echo "error: release binary not found at $BINARY" >&2
    exit 1
fi

echo "==> Assembling dist/DayCue.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BINARY" "$APP/Contents/MacOS/DayCue"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp "$ICNS" "$APP/Contents/Resources/AppIcon.icns"
mkdir -p "$APP/Contents/Resources/Characters"
cp "$ROOT/Resources/Assets/Characters/"*.png "$APP/Contents/Resources/Characters/"

echo "==> Ad-hoc signing"
codesign --force --sign - --timestamp=none "$APP" >/dev/null
codesign --verify --strict --verbose=2 "$APP" 2>&1 | sed 's/^/    /'

echo "==> Built $APP (version $VERSION, build $BUILD_NUMBER, $(lipo -archs "$APP/Contents/MacOS/DayCue"))"
du -sh "$APP" | awk '{print "    size: " $1}'
