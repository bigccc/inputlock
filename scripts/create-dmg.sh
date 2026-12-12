#!/bin/bash
# Build with Xcode first. Use --no-finder to package without opening a Finder window.
set -euo pipefail

cd "$(dirname "$0")/.."
APP_PATH=${APP_PATH:-build/Build/Products/Release/lockinput.app}
OUTPUT_DIR=${OUTPUT_DIR:-.}
if (( $# > 1 )); then
    echo "Usage: $0 [--no-finder]" >&2
    exit 2
fi
case "${1:-}" in
    "") layout=true ;;
    --no-finder) layout=false ;;
    *) echo "Usage: $0 [--no-finder]" >&2; exit 2 ;;
esac

if [[ ! -f "$APP_PATH/Contents/Info.plist" || ! -x "$APP_PATH/Contents/MacOS/lockinput" ]]; then
    echo "Missing $APP_PATH. Build the Release scheme first." >&2
    exit 1
fi
VERSION=$(plutil -extract CFBundleShortVersionString raw -o - "$APP_PATH/Contents/Info.plist")
if [[ ! "$VERSION" =~ ^[0-9]+([.][0-9]+){0,2}$ ]]; then
    echo "Invalid application version." >&2
    exit 1
fi

VOLUME_NAME="LockInput $VERSION"
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR=$(cd "$OUTPUT_DIR" && pwd)
DMG_PATH="$OUTPUT_DIR/LockInput-$VERSION.dmg"
if [[ -d "$DMG_PATH" ]]; then
    echo "Expected a file at $DMG_PATH, found a directory." >&2
    exit 1
fi
WORK=$(mktemp -d "$OUTPUT_DIR/.lockinput-dmg.XXXXXX")
MOUNT="$WORK/mounted"
mounted=false

cleanup() {
    if $mounted && ! hdiutil detach "$MOUNT" >/dev/null; then
        echo "Could not detach $MOUNT. Preserving $WORK." >&2
        return
    fi
    if [[ -d "$MOUNT" && "$(stat -f %d "$MOUNT")" != "$(stat -f %d "$WORK")" ]]; then
        echo "Volume still mounted at $MOUNT. Preserving $WORK." >&2
        return
    fi
    rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

mkdir "$WORK/stage"
ditto "$APP_PATH" "$WORK/stage/lockinput.app"
ln -s /Applications "$WORK/stage/Applications"

if $layout; then
    hdiutil create -srcfolder "$WORK/stage" -volname "$VOLUME_NAME" -fs HFS+ \
        -format UDRW "$WORK/editable.dmg"
    mkdir "$MOUNT"
    hdiutil attach -noautoopen -readwrite -mountpoint "$MOUNT" "$WORK/editable.dmg"
    mounted=true

    osascript - "$MOUNT" "$VOLUME_NAME" <<'APPLESCRIPT'
on run argv
    set sourceFolder to POSIX file (item 1 of argv) as alias
    set volumeName to item 2 of argv
    tell application "Finder"
        set imageDisk to disk volumeName
        if (imageDisk as alias) is not sourceFolder then error "Unexpected mount point"
        tell imageDisk
            open
            set current view of container window to icon view
            set toolbar visible of container window to false
            set statusbar visible of container window to false
            set bounds of container window to {400, 100, 1000, 500}
            set viewOptions to the icon view options of container window
            set arrangement of viewOptions to not arranged
            set icon size of viewOptions to 100
            set position of item "lockinput.app" of container window to {150, 200}
            set position of item "Applications" of container window to {450, 200}
            close
            open
            update without registering applications
            delay 2
            close
        end tell
    end tell
end run
APPLESCRIPT

    sync
    hdiutil detach "$MOUNT"
    mounted=false
    hdiutil convert "$WORK/editable.dmg" -format UDZO -imagekey zlib-level=9 -o "$WORK/final.dmg"
elif diskutil image create from --help >/dev/null 2>&1; then
    diskutil image create from --format UDZO --volumeName "$VOLUME_NAME" "$WORK/stage" "$WORK/final.dmg"
else
    hdiutil create -srcfolder "$WORK/stage" -volname "$VOLUME_NAME" -fs HFS+ \
        -format UDZO -imagekey zlib-level=9 "$WORK/final.dmg"
fi

# Replace any earlier package only once the new image is complete and verified.
hdiutil verify "$WORK/final.dmg" >/dev/null
mv -f "$WORK/final.dmg" "$DMG_PATH"
echo "Created $DMG_PATH ($(du -h "$DMG_PATH" | cut -f1))"
