#!/bin/bash
# Builds Dear Me.app (and optionally the disk image) into build/.
#   ./build.sh            the release app, for Apple silicon and Intel
#   ./build.sh --dmg      also package build/DearMe.dmg
#   ./build.sh --install  copy it to /Applications and open it
set -euo pipefail
cd "$(dirname "$0")"

DMG=0
INSTALL=0
for arg in "$@"; do
    case "$arg" in
        --dmg) DMG=1 ;;
        --install) INSTALL=1 ;;
        *) echo "unknown option: $arg" >&2; exit 1 ;;
    esac
done

xcodegen generate >/dev/null
xcodebuild -project DearMe.xcodeproj -scheme DearMe -configuration Release -derivedDataPath build \
    ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build | grep -E "error:|warning: unre|BUILD" || true
BUILT="build/Build/Products/Release/Dear Me.app"
[[ -d "$BUILT" ]] || { echo "the build failed" >&2; exit 1; }

APP="build/Dear Me.app"
rm -rf "$APP"
ditto "$BUILT" "$APP"
# Not notarized (no paid Apple account), so signed for this Mac only: people allow it once by hand.
codesign --force --deep --sign - "$APP"
echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/Dear Me"))"

if [[ $DMG == 1 ]]; then
    # Install window: Tools/DiskImage/background.png and @2x (redraw with `"Dear Me" --art .` from a debug build)
    # are 660x420 pt. Dear Me sits at (170,236), Applications at (490,236); both match the art.
    VOL="Dear Me"
    WORK="$(mktemp -d)"
    RW="$WORK/rw.dmg"
    OUT=build/DearMe.dmg
    tiffutil -cathidpicheck Tools/DiskImage/background.png Tools/DiskImage/background@2x.png -out "$WORK/background.tiff" 2>/dev/null
    # Detach stale mounts of an earlier run first (only volumes named exactly Dear Me that came from a disk image).
    for dev in $(hdiutil info | awk '/^\/dev\/disk/ {d=$1} /\/Volumes\/Dear Me( [0-9]+)?$/ {print d}' | sort -u); do
        hdiutil detach -quiet "$dev" || hdiutil detach -quiet -force "$dev" || true
    done
    hdiutil create -quiet -size 40m -fs HFS+ -volname "$VOL" -ov "$RW"
    MOUNT="$(hdiutil attach -nobrowse -noverify -noautoopen -readwrite "$RW" | awk -F'\t' '/\/Volumes\// {print $NF}')"
    ditto "$APP" "$MOUNT/Dear Me.app"
    ln -s /Applications "$MOUNT/Applications"
    mkdir "$MOUNT/.background"
    cp "$WORK/background.tiff" "$MOUNT/.background/background.tiff"
    SetFile -a V "$MOUNT/.background"
    # Finder remembers the layout in the volume's .DS_Store. 28 pt extra is the title bar.
    osascript <<OSA
tell application "Finder"
    tell disk "$VOL"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set sidebar width of container window to 0
        set the bounds of container window to {200, 120, 860, 568}
        set opts to the icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 128
        set text size of opts to 13
        set background picture of opts to file ".background:background.tiff"
        set position of item "Dear Me.app" of container window to {170, 236}
        set position of item "Applications" of container window to {490, 236}
        update without registering applications
        delay 2
        close
    end tell
end tell
OSA
    # The volume icon goes in last: Finder drops it while it lays out the window.
    cp "$APP/Contents/Resources/AppIcon.icns" "$MOUNT/.VolumeIcon.icns"
    SetFile -a V "$MOUNT/.VolumeIcon.icns"
    SetFile -a C "$MOUNT"
    sync
    sleep 2
    chmod -Rf go-w "$MOUNT" || true
    hdiutil detach -quiet "$MOUNT" || { sleep 3; hdiutil detach -quiet -force "$MOUNT"; }
    rm -f "$OUT"
    hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$OUT"
    rm -rf "$WORK"
    echo "Built $OUT ($(du -h "$OUT" | cut -f1 | tr -d ' '), sha256 $(shasum -a 256 "$OUT" | cut -d' ' -f1))"
fi

if [[ $INSTALL == 1 ]]; then
    # Quit a running copy first so the new one can take its place.
    osascript -e 'tell application id "com.germanndarian.dearme" to quit' >/dev/null 2>&1 || true
    sleep 1
    rm -rf "/Applications/Dear Me.app"
    ditto "$APP" "/Applications/Dear Me.app"
    open "/Applications/Dear Me.app"
    echo "Installed /Applications/Dear Me.app"
fi
