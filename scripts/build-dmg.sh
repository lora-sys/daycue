#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-${VERSION:-0.1.0}}"
APP="$ROOT/dist/DayCue.app"
BUILD_DIR="$ROOT/build"
DMG_NAME="DayCue-v${VERSION}-macOS-universal.dmg"
OUT="$ROOT/dist/$DMG_NAME"
STAGE="$BUILD_DIR/dmg-stage"
RW="$BUILD_DIR/DayCue-rw.dmg"
BACKGROUND="$BUILD_DIR/dmg-background.png"
BACKGROUND_HIDPI="$BUILD_DIR/dmg-background-hidpi.png"
VOLUME_NAME="DayCue"
MOUNT="/Volumes/$VOLUME_NAME"

if [ "${SKIP_APP_BUILD:-0}" != "1" ] || [ ! -d "$APP" ]; then
    bash "$ROOT/scripts/build-app.sh" "$VERSION"
fi

echo "==> Generating original DMG background"
swift "$ROOT/scripts/make-dmg-background.swift" "$BACKGROUND" >/dev/null
sips -s dpiWidth 144 -s dpiHeight 144 "$BACKGROUND" --out "$BACKGROUND_HIDPI" >/dev/null

echo "==> Staging installer contents"
rm -rf "$STAGE" "$RW"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/DayCue.app"
ln -s /Applications "$STAGE/Applications"

echo "==> Creating read-write disk image"
hdiutil create -volname "$VOLUME_NAME" -srcfolder "$STAGE" -ov -format UDRW -fs HFS+ "$RW" >/dev/null

echo "==> Mounting for Finder layout"
if [ -d "$MOUNT" ]; then
    hdiutil detach "$MOUNT" >/dev/null 2>&1 || true
fi
hdiutil attach "$RW" -readwrite -noverify -noautoopen >/dev/null
cleanup_mount() {
    if mount | grep -q "on $MOUNT "; then
        hdiutil detach "$MOUNT" >/dev/null 2>&1 || hdiutil detach "$MOUNT" -force >/dev/null 2>&1 || true
    fi
}
trap cleanup_mount EXIT

mkdir -p "$MOUNT/.background"
cp "$BACKGROUND_HIDPI" "$MOUNT/.background/background.png"
chflags hidden "$MOUNT/.background" 2>/dev/null || true

echo "==> Applying Finder window layout"
# With "Prefer tabs: Always" Finder reuses an existing window as a tab, which drops
# the saved window size and background picture; apply the layout in a clean window.
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1 || true
sleep 0.5
if osascript <<'APPLESCRIPT'
tell application "Finder"
    tell disk "DayCue"
        open
        set containerWindow to container window
        set current view of containerWindow to icon view
        set toolbar visible of containerWindow to false
        set statusbar visible of containerWindow to false
        set bounds of containerWindow to {300, 160, 1068, 672}
        set viewOptions to the icon view options of containerWindow
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 128
        set background picture of viewOptions to file ".background:background.png"
        set position of item "DayCue.app" of containerWindow to {249, 222}
        set position of item "Applications" of containerWindow to {515, 222}
        update without registering applications
        delay 1.5
        close containerWindow
    end tell
end tell
APPLESCRIPT
then
    echo "    Finder layout applied"
else
    echo "    warning: Finder layout could not be applied; image will ship without custom icon positions" >&2
fi

if ! grep -aq "backgroundImageAlias" "$MOUNT/.DS_Store"; then
    echo "error: Finder did not persist the DMG background picture" >&2
    exit 1
fi

sync
hdiutil detach "$MOUNT" >/dev/null
trap - EXIT

echo "==> Compressing disk image"
hdiutil convert "$RW" -format UDZO -imagekey zlib-level=9 -ov -o "$OUT" >/dev/null
rm -rf "$STAGE" "$RW"
rm -f "$OUT.sha256"
( cd "$ROOT/dist" && shasum -a 256 "$DMG_NAME" > "$DMG_NAME.sha256" )

echo "==> Built $OUT"
du -sh "$OUT" | awk '{print "    size: " $1}'
cat "$OUT.sha256" | sed 's/^/    sha256: /'
