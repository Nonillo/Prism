#!/usr/bin/env bash
# Builds Prism's distribution artifacts in dist/:
#   Prism-<version>.dmg   (custom background + Applications shortcut + README.txt)
#   Prism-<version>.zip   (ditto, preserves signature and attributes)
#   SHA256SUMS, README.txt, INSTALL.md
set -euo pipefail

# `timeout` is not available on every macOS version: without it, commands run unbounded.
command -v timeout >/dev/null 2>&1 || timeout() { shift; "$@"; }

cd "$(dirname "$0")"
ROOT="$(pwd)"
VERSION="$(grep -E '^VERSION=' VERSION | cut -d= -f2 | tr -d '[:space:]')"
NAME="Prism-$VERSION"
VOLNAME="Prism $VERSION"
DIST="$ROOT/dist"

echo "══ Release Prism $VERSION ══"
./build.sh clean
./build.sh
APP="$DIST/Prism.app"
if codesign -dv "$APP" 2>&1 | grep -q "Signature=adhoc" && [[ "${PRISM_ALLOW_ADHOC:-0}" != "1" ]]; then
    echo "✗ The app is signed ad-hoc: users would lose Accessibility access on every update."
    echo "  Run ./scripts/create-signing-cert.sh (or PRISM_ALLOW_ADHOC=1 ./release.sh to force it)."
    exit 1
fi

WORK="$(mktemp -d)"
trap 'hdiutil detach "/Volumes/$VOLNAME" -quiet 2>/dev/null || true; rm -rf "$WORK"' EXIT

sed "s/__VERSION__/$VERSION/" Resources/README.txt > "$WORK/README.txt"

# ---------- DMG ----------
echo "▸ Staging DMG contents…"
STAGE="$WORK/stage"
mkdir -p "$STAGE/.background"
ditto "$APP" "$STAGE/Prism.app"
ln -s /Applications "$STAGE/Applications"
cp "$WORK/README.txt" "$STAGE/README.txt"
swift Tools/make-dmg-background.swift "$WORK/bg.png" "$WORK/bg@2x.png"
tiffutil -cathidpicheck "$WORK/bg.png" "$WORK/bg@2x.png" -out "$STAGE/.background/background.tiff" >/dev/null 2>&1

if [[ -d "/Volumes/$VOLNAME" ]]; then
    echo "✗ A volume is already mounted at /Volumes/$VOLNAME; eject it and try again."; exit 1
fi

SIZE_MB=$(( $(du -sm "$STAGE" | cut -f1) + 20 ))
hdiutil create -quiet -volname "$VOLNAME" -srcfolder "$STAGE" -fs HFS+ \
    -format UDRW -size "${SIZE_MB}m" -ov "$WORK/rw.dmg"
hdiutil attach -quiet -readwrite -noverify -noautoopen "$WORK/rw.dmg"

echo "▸ Laying out the DMG window with Finder…"
FANCY=1
if ! timeout 90 osascript <<APPLESCRIPT
tell application "Finder"
    tell disk "$VOLNAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 120, 860, 568}
        set opts to the icon view options of container window
        set arrangement of opts to not arranged
        set icon size of opts to 88
        set text size of opts to 12
        set background picture of opts to file ".background:background.tiff"
        set position of item "Prism.app" of container window to {170, 200}
        set position of item "Applications" of container window to {490, 200}
        set position of item "README.txt" of container window to {600, 62}
        close
        open
        update without registering applications
        delay 1
        close
    end tell
end tell
APPLESCRIPT
then
    FANCY=0
    echo "⚠︎ Finder didn't allow automating the window (Automation permission)."
    echo "  The DMG is still valid, just without the custom background and icon positions."
fi

rm -rf "/Volumes/$VOLNAME/.fseventsd" 2>/dev/null || true
sync
hdiutil detach -quiet "/Volumes/$VOLNAME" || { sleep 2; hdiutil detach -force -quiet "/Volumes/$VOLNAME"; }

echo "▸ Compressing DMG (UDZO)…"
rm -f "$DIST/$NAME.dmg"
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DIST/$NAME.dmg"
hdiutil verify -quiet "$DIST/$NAME.dmg"

# ---------- ZIP ----------
echo "▸ Creating ZIP…"
rm -f "$DIST/$NAME.zip"
ditto -c -k --keepParent "$APP" "$DIST/$NAME.zip"

# ---------- Docs and checksums ----------
cp "$WORK/README.txt" "$DIST/README.txt"
cp docs/INSTALL.md "$DIST/INSTALL.md"
(cd "$DIST" && shasum -a 256 "$NAME.dmg" "$NAME.zip" > SHA256SUMS)

echo
echo "✓ Release $VERSION ready in dist/:"
(cd "$DIST" && ls -lh "$NAME.dmg" "$NAME.zip" SHA256SUMS README.txt INSTALL.md | awk '{print "   " $5 "\t" $NF}')
[[ $FANCY == 1 ]] && echo "   DMG with custom background and icon positions." || echo "   DMG without customization (see warning above)."
codesign -dv "$APP" 2>&1 | grep -E "Authority=|Signature=" | sed 's/^/   /' || true
