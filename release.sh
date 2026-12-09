#!/usr/bin/env bash
# Genera los artefactos de distribución de Prism en dist/:
#   Prism-<versión>.dmg   (fondo personalizado + acceso a Aplicaciones + LEEME.txt)
#   Prism-<versión>.zip   (ditto, conserva firma y atributos)
#   SHA256SUMS, LEEME.txt, INSTALAR.md
set -euo pipefail

# `timeout` no existe en todas las versiones de macOS: sin él, se ejecuta sin límite.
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
    echo "✗ La app está firmada ad-hoc: los compañeros perderían Accesibilidad en cada actualización."
    echo "  Ejecuta ./scripts/create-signing-cert.sh (o PRISM_ALLOW_ADHOC=1 ./release.sh para forzar)."
    exit 1
fi

WORK="$(mktemp -d)"
trap 'hdiutil detach "/Volumes/$VOLNAME" -quiet 2>/dev/null || true; rm -rf "$WORK"' EXIT

sed "s/__VERSION__/$VERSION/" Resources/LEEME.txt > "$WORK/LEEME.txt"

# ---------- DMG ----------
echo "▸ Preparando contenido del DMG…"
STAGE="$WORK/stage"
mkdir -p "$STAGE/.background"
ditto "$APP" "$STAGE/Prism.app"
ln -s /Applications "$STAGE/Aplicaciones"
cp "$WORK/LEEME.txt" "$STAGE/LEEME.txt"
swift Tools/make-dmg-background.swift "$WORK/bg.png" "$WORK/bg@2x.png"
tiffutil -cathidpicheck "$WORK/bg.png" "$WORK/bg@2x.png" -out "$STAGE/.background/background.tiff" >/dev/null 2>&1

if [[ -d "/Volumes/$VOLNAME" ]]; then
    echo "✗ Ya hay un volumen montado en /Volumes/$VOLNAME; expúlsalo y reintenta."; exit 1
fi

SIZE_MB=$(( $(du -sm "$STAGE" | cut -f1) + 20 ))
hdiutil create -quiet -volname "$VOLNAME" -srcfolder "$STAGE" -fs HFS+ \
    -format UDRW -size "${SIZE_MB}m" -ov "$WORK/rw.dmg"
hdiutil attach -quiet -readwrite -noverify -noautoopen "$WORK/rw.dmg"

echo "▸ Diseñando la ventana del DMG con Finder…"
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
        set position of item "Aplicaciones" of container window to {490, 200}
        set position of item "LEEME.txt" of container window to {600, 62}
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
    echo "⚠︎ Finder no permitió automatizar la ventana (permiso de Automatización)."
    echo "  Se genera un DMG correcto pero sin fondo ni posiciones personalizadas."
fi

rm -rf "/Volumes/$VOLNAME/.fseventsd" 2>/dev/null || true
sync
hdiutil detach -quiet "/Volumes/$VOLNAME" || { sleep 2; hdiutil detach -force -quiet "/Volumes/$VOLNAME"; }

echo "▸ Comprimiendo DMG (UDZO)…"
rm -f "$DIST/$NAME.dmg"
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -o "$DIST/$NAME.dmg"
hdiutil verify -quiet "$DIST/$NAME.dmg"

# ---------- ZIP ----------
echo "▸ Creando ZIP…"
rm -f "$DIST/$NAME.zip"
ditto -c -k --keepParent "$APP" "$DIST/$NAME.zip"

# ---------- Documentación y sumas ----------
cp "$WORK/LEEME.txt" "$DIST/LEEME.txt"
cp docs/INSTALAR.md "$DIST/INSTALAR.md"
(cd "$DIST" && shasum -a 256 "$NAME.dmg" "$NAME.zip" > SHA256SUMS)

echo
echo "✓ Release $VERSION lista en dist/:"
(cd "$DIST" && ls -lh "$NAME.dmg" "$NAME.zip" SHA256SUMS LEEME.txt INSTALAR.md | awk '{print "   " $5 "\t" $NF}')
[[ $FANCY == 1 ]] && echo "   DMG con fondo y posiciones personalizadas." || echo "   DMG sin personalizar (ver aviso arriba)."
codesign -dv "$APP" 2>&1 | grep -E "Authority=|Signature=" | sed 's/^/   /' || true
