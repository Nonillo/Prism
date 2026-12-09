#!/usr/bin/env bash
# Compila Prism y empaqueta dist/Prism.app
# Uso: ./build.sh          → compila
#      ./build.sh run      → compila y abre la app (cerrando la instancia anterior)
#      ./build.sh clean    → borra .build y dist
#
# Variables opcionales:
#   PRISM_SIGN_IDENTITY     identidad de firma (por defecto "Prism Local Signing" si existe; si no, ad-hoc)
#   PRISM_SIGNING_KEYCHAIN  llavero concreto donde buscar la identidad (p. ej. el temporal de CI);
#                           si no se indica, se usa la lista de búsqueda por defecto
#   PRISM_UPDATE_FEED_URL   URL del feed de actualizaciones (por defecto GitHub Releases; "" = oculta)
#   PRISM_ALLOW_ADHOC=1     permitir firma ad-hoc si la identidad no está disponible
set -euo pipefail

# `timeout` no existe en todas las versiones de macOS: sin él, se ejecuta sin límite.
command -v timeout >/dev/null 2>&1 || timeout() { shift; "$@"; }

cd "$(dirname "$0")"
ROOT="$(pwd)"
APP="$ROOT/dist/Prism.app"
CONFIG="release"

if [[ "${1:-}" == "clean" ]]; then
    rm -rf .build dist
    echo "Limpio."
    exit 0
fi

# --- Versión (fuente única: VERSION) ---
VERSION="$(grep -E '^VERSION=' VERSION | cut -d= -f2 | tr -d '[:space:]')"
BUILD="$(grep -E '^BUILD=' VERSION | cut -d= -f2 | tr -d '[:space:]')"
[[ -n "$VERSION" && -n "$BUILD" ]] || { echo "✗ VERSION mal formado"; exit 1; }

echo "▸ Compilando Prism $VERSION ($BUILD) [$CONFIG]…"
swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/Prism"

echo "▸ Empaquetando Prism.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Prism"
cp Resources/Info.plist "$APP/Contents/Info.plist"
PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" "$PLIST"
# Feed de actualizaciones: por defecto la API de GitHub Releases. PRISM_UPDATE_FEED_URL="" lo desactiva.
FEED_URL="${PRISM_UPDATE_FEED_URL-https://api.github.com/repos/Nonillo/Prism/releases/latest}"
/usr/libexec/PlistBuddy -c "Set :PrismUpdateFeedURL $FEED_URL" "$PLIST"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "▸ Generando icono…"
ICON_CACHE="$ROOT/.build/AppIcon.icns"
if [[ ! -f "$ICON_CACHE" || Tools/make-icon.swift -nt "$ICON_CACHE" ]]; then
    TMP="$(mktemp -d)"
    swift Tools/make-icon.swift "$TMP/AppIcon.iconset" >/dev/null
    iconutil -c icns "$TMP/AppIcon.iconset" -o "$ICON_CACHE"
    rm -rf "$TMP"
fi
cp "$ICON_CACHE" "$APP/Contents/Resources/AppIcon.icns"

# --- Firma ---
IDENTITY="${PRISM_SIGN_IDENTITY:-Prism Local Signing}"
SIGNED_WITH="adhoc"
KEYCHAIN_ARGS=()
[[ -n "${PRISM_SIGNING_KEYCHAIN:-}" ]] && KEYCHAIN_ARGS=(--keychain "$PRISM_SIGNING_KEYCHAIN")
if security find-identity -p codesigning ${PRISM_SIGNING_KEYCHAIN:+"$PRISM_SIGNING_KEYCHAIN"} 2>/dev/null \
    | grep -q "\"$IDENTITY\""; then
    echo "▸ Firmando con «${IDENTITY}» (firma estable, hardened runtime)…"
    # timeout: si el llavero pide permiso mediante un diálogo, no nos quedamos colgados.
    if timeout 45 codesign --force --options runtime --timestamp=none \
        --identifier dev.local.prism ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} -s "$IDENTITY" "$APP"; then
        SIGNED_WITH="identity"
    else
        cat >&2 <<MSG
✗ codesign no pudo usar la clave de «${IDENTITY}» (el llavero pide permiso o lo denegó).
  Ejecuta UNA vez en Terminal (te pedirá la contraseña de tu Mac) y vuelve a compilar:

    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -D "${IDENTITY}" -t private ~/Library/Keychains/login.keychain-db

MSG
        if [[ "${PRISM_ALLOW_ADHOC:-0}" != "1" ]]; then exit 1; fi
        echo "⚠︎ PRISM_ALLOW_ADHOC=1: se firma ad-hoc (la firma NO será estable)." >&2
    fi
fi
if [[ "$SIGNED_WITH" == "adhoc" ]]; then
    echo "▸ Firmando ad-hoc (crea una firma estable con ./scripts/create-signing-cert.sh)…"
    codesign --force --identifier dev.local.prism -s - "$APP"
fi
codesign --verify --strict "$APP"

echo "✓ Listo: $APP"

if [[ "${1:-}" == "run" ]]; then
    pkill -x Prism 2>/dev/null || true
    sleep 0.3
    open "$APP"
    echo "▸ Prism en ejecución (icono en la barra de menús)."
fi
