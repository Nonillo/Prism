#!/usr/bin/env bash
# Exports the "Prism Local Signing" identity (certificate + private key) to a
# password-protected .p12 OUTSIDE the repository, to use as a GitHub Actions secret.
#
# Usage: ./scripts/export-signing-cert.sh [output-path.p12]
#        (default ~/Desktop/prism-signing.p12)
#
# macOS will ask for the keychain password to allow exporting the key
# (that's expected: choose "Allow").
#
# Steps:
#   1. `security export` exports ALL identities from the login keychain.
#   2. OpenSSL splits certificates and keys and keeps only "Prism Local Signing"
#      (matching the key by its public key, without relying on .p12 attributes).
#   3. A new .p12 is created with "legacy" algorithms (3DES/SHA1), which `security import`
#      accepts on any macOS, including the GitHub Actions runner.
#   4. It is verified by importing it into a temporary keychain, just like the workflow does.
set -Eeuo pipefail

NAME="Prism Local Signing"
OUT="${1:-$HOME/Desktop/prism-signing.p12}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STEP="start"
trap 'echo "✗ Failed at step: ${STEP}. See the messages above." >&2' ERR

# --- OpenSSL: prefer Homebrew's OpenSSL 3; otherwise the system one (LibreSSL) ---
STEP="find OpenSSL"
OPENSSL=""
for candidate in /opt/homebrew/bin/openssl \
                 "$( (brew --prefix openssl@3 2>/dev/null || true) )/bin/openssl" \
                 /usr/local/bin/openssl /usr/bin/openssl; do
    if [[ -x "$candidate" ]]; then OPENSSL="$candidate"; break; fi
done
[[ -n "$OPENSSL" ]] || { echo "✗ openssl not found." >&2; exit 1; }
OPENSSL_VERSION="$("$OPENSSL" version)"
IS_OPENSSL3=0
[[ "$OPENSSL_VERSION" == OpenSSL\ 3* ]] && IS_OPENSSL3=1
echo "▸ Using $OPENSSL ($OPENSSL_VERSION)"

# --- Output path outside the repository ---
STEP="check the output path"
OUT_DIR="$(cd "$(dirname "$OUT")" 2>/dev/null && pwd)" || { echo "✗ The folder for $OUT doesn't exist" >&2; exit 1; }
OUT="$OUT_DIR/$(basename "$OUT")"
case "$OUT_DIR/" in
    "$REPO_ROOT"/*) echo "✗ Don't save the .p12 inside the repository ($REPO_ROOT)." >&2; exit 1 ;;
esac

STEP="find the identity"
if ! security find-identity -p codesigning | grep -q "\"$NAME\""; then
    echo "✗ The \"${NAME}\" identity doesn't exist. Create it with ./scripts/create-signing-cert.sh" >&2
    exit 1
fi

STEP="read the password"
read -r -s -p "Password to protect the .p12: " P12PASS; echo
read -r -s -p "Repeat the password: " P12PASS2; echo
[[ "$P12PASS" == "$P12PASS2" && -n "$P12PASS" ]] || { echo "✗ The passwords don't match or are empty." >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Export every identity (macOS will ask for permission).
STEP="export from the keychain (security export)"
EXPORT_PASS="$("$OPENSSL" rand -hex 16)"
security export -k "$HOME/Library/Keychains/login.keychain-db" -t identities -f pkcs12 \
    -P "$EXPORT_PASS" -o "$TMP/all.p12"

STEP="extract and verify the identity"
/bin/bash "$(dirname "$0")/lib-extract-identity.sh" "$OPENSSL" "$IS_OPENSSL3" "$TMP/all.p12" "$EXPORT_PASS" \
    "$NAME" "$OUT" "$P12PASS"
STEP="file permissions"
chmod 600 "$OUT"

echo "✓ Exported and verified: $OUT"
cat <<MSG

Now upload the secrets to the GitHub repository:

  base64 -i "$OUT" | gh secret set SIGNING_CERT_P12_BASE64 --repo Nonillo/Prism
  gh secret set SIGNING_CERT_PASSWORD --repo Nonillo/Prism     # paste the .p12 password

Keep the .p12 somewhere safe (a password manager) and delete it from the Desktop.
MSG
