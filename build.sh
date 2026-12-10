#!/usr/bin/env bash
# Builds Prism and packages dist/Prism.app
# Usage: ./build.sh          → build
#        ./build.sh run      → build and open the app (quitting the running instance)
#        ./build.sh clean    → remove .build and dist
#
# Optional variables:
#   PRISM_SIGN_IDENTITY     signing identity (default "Prism Local Signing" if present; otherwise ad-hoc)
#   PRISM_SIGNING_KEYCHAIN  specific keychain to look up the identity in (e.g. the temporary CI one);
#                           when unset, the default search list is used
#   PRISM_UPDATE_FEED_URL   update feed URL (default GitHub Releases; "" = hidden)
#   PRISM_ALLOW_ADHOC=1     allow ad-hoc signing if the identity is not available
#   PRISM_DEMO_BUILD=1      screenshot build (dist/demo/Prism.app, bundle id dev.local.prism.demo,
#                           compiled with -DPRISM_DEMO, ad-hoc signed). See docs/SCREENSHOTS.md.
set -euo pipefail

# `timeout` is not available on every macOS version: without it, commands run unbounded.
command -v timeout >/dev/null 2>&1 || timeout() { shift; "$@"; }

cd "$(dirname "$0")"
ROOT="$(pwd)"
APP="$ROOT/dist/Prism.app"
CONFIG="release"
SWIFT_ARGS=()
BUNDLE_ID="dev.local.prism"
DEMO="${PRISM_DEMO_BUILD:-0}"
if [[ "$DEMO" == "1" ]]; then
    APP="$ROOT/dist/demo/Prism.app"
    SWIFT_ARGS=(-Xswiftc -DPRISM_DEMO --scratch-path "$ROOT/.build/demo")
    BUNDLE_ID="dev.local.prism.demo"
fi

if [[ "${1:-}" == "clean" ]]; then
    rm -rf .build dist
    echo "Clean."
    exit 0
fi

# --- Version (single source: VERSION) ---
VERSION="$(grep -E '^VERSION=' VERSION | cut -d= -f2 | tr -d '[:space:]')"
BUILD="$(grep -E '^BUILD=' VERSION | cut -d= -f2 | tr -d '[:space:]')"
[[ -n "$VERSION" && -n "$BUILD" ]] || { echo "✗ Malformed VERSION file"; exit 1; }

echo "▸ Building Prism $VERSION ($BUILD) [$CONFIG]…"
swift build -c "$CONFIG" ${SWIFT_ARGS[@]+"${SWIFT_ARGS[@]}"}
BIN="$(swift build -c "$CONFIG" ${SWIFT_ARGS[@]+"${SWIFT_ARGS[@]}"} --show-bin-path)/Prism"

echo "▸ Packaging Prism.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Prism"
cp Resources/Info.plist "$APP/Contents/Info.plist"
PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$PLIST"
# Update feed: GitHub Releases API by default. PRISM_UPDATE_FEED_URL="" disables it.
FEED_URL="${PRISM_UPDATE_FEED_URL-https://api.github.com/repos/Nonillo/Prism/releases/latest}"
/usr/libexec/PlistBuddy -c "Set :PrismUpdateFeedURL $FEED_URL" "$PLIST"
printf 'APPL????' > "$APP/Contents/PkgInfo"

echo "▸ Compiling localizations…"
# Resources/Localizable.xcstrings → Contents/Resources/{en,es}.lproj (.strings/.stringsdict)
xcrun xcstringstool compile Resources/Localizable.xcstrings --output-directory "$APP/Contents/Resources"

echo "▸ Generating icon…"
ICON_CACHE="$ROOT/.build/AppIcon.icns"
if [[ ! -f "$ICON_CACHE" || Tools/make-icon.swift -nt "$ICON_CACHE" ]]; then
    TMP="$(mktemp -d)"
    swift Tools/make-icon.swift "$TMP/AppIcon.iconset" >/dev/null
    iconutil -c icns "$TMP/AppIcon.iconset" -o "$ICON_CACHE"
    rm -rf "$TMP"
fi
cp "$ICON_CACHE" "$APP/Contents/Resources/AppIcon.icns"

# --- Signing ---
IDENTITY="${PRISM_SIGN_IDENTITY:-Prism Local Signing}"
SIGNED_WITH="adhoc"
KEYCHAIN_ARGS=()
[[ -n "${PRISM_SIGNING_KEYCHAIN:-}" ]] && KEYCHAIN_ARGS=(--keychain "$PRISM_SIGNING_KEYCHAIN")
if [[ "$DEMO" == "1" ]]; then
    : # the demo build is always ad-hoc signed (it never touches the Keychain)
elif security find-identity -p codesigning ${PRISM_SIGNING_KEYCHAIN:+"$PRISM_SIGNING_KEYCHAIN"} 2>/dev/null \
    | grep -q "\"$IDENTITY\""; then
    echo "▸ Signing with \"${IDENTITY}\" (stable signature, hardened runtime)…"
    # timeout: if the keychain asks for permission with a dialog, we don't hang.
    if timeout 45 codesign --force --options runtime --timestamp=none \
        --identifier dev.local.prism ${KEYCHAIN_ARGS[@]+"${KEYCHAIN_ARGS[@]}"} -s "$IDENTITY" "$APP"; then
        SIGNED_WITH="identity"
    else
        cat >&2 <<MSG
✗ codesign couldn't use the key for "${IDENTITY}" (the keychain is asking for permission or denied it).
  Run this ONCE in Terminal (it will ask for your Mac password), then build again:

    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -D "${IDENTITY}" -t private ~/Library/Keychains/login.keychain-db

MSG
        if [[ "${PRISM_ALLOW_ADHOC:-0}" != "1" ]]; then exit 1; fi
        echo "⚠︎ PRISM_ALLOW_ADHOC=1: signing ad-hoc (the signature will NOT be stable)." >&2
    fi
fi
if [[ "$SIGNED_WITH" == "adhoc" ]]; then
    echo "▸ Signing ad-hoc (create a stable signature with ./scripts/create-signing-cert.sh)…"
    codesign --force --identifier "$BUNDLE_ID" -s - "$APP"
fi
codesign --verify --strict "$APP"

echo "✓ Done: $APP"

if [[ "${1:-}" == "run" ]]; then
    pkill -x Prism 2>/dev/null || true
    sleep 0.3
    open "$APP"
    echo "▸ Prism is running (icon in the menu bar)."
fi
