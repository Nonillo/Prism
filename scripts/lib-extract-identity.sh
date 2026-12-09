#!/usr/bin/env bash
# Extracts one identity (certificate + its private key) from a .p12 holding several
# identities, repackages it as a .p12 that `security import` accepts, and verifies it by
# importing it into a temporary keychain. Used by export-signing-cert.sh (and testable on its own).
#
# Usage: lib-extract-identity.sh <openssl> <is_openssl3 0|1> <input.p12> <input_pass> \
#                                <CN_name> <output.p12> <output_pass>
set -Eeuo pipefail

OPENSSL="$1"; IS3="$2"; IN="$3"; IN_PASS="$4"; NAME="$5"; OUT="$6"; OUT_PASS="$7"
STEP="start"
trap 'echo "✗ Failed at step: ${STEP}." >&2' ERR

WORK="$(mktemp -d)"
TEST_KC=""
cleanup() {
    if [[ -n "$TEST_KC" && -f "$TEST_KC" ]]; then security delete-keychain "$TEST_KC" 2>/dev/null || true; fi
    rm -rf "$WORK"
}
trap cleanup EXIT

# Reads the .p12; with OpenSSL 3, retries with -legacy (RC2/3DES) when needed.
read_p12() { # $1 = unused, $2 = output (extra options come from $OPTS: -nokeys | -nocerts -nodes)
    local out="$2"; shift 2 || true
    if "$OPENSSL" pkcs12 -in "$IN" -passin "pass:$IN_PASS" $OPTS -out "$out" 2>"$WORK/err.txt"; then
        return 0
    fi
    if [[ "$IS3" == "1" ]] && "$OPENSSL" pkcs12 -legacy -in "$IN" -passin "pass:$IN_PASS" $OPTS -out "$out" 2>>"$WORK/err.txt"; then
        return 0
    fi
    cat "$WORK/err.txt" >&2
    return 1
}

STEP="read certificates from the exported .p12"
OPTS="-nokeys"; read_p12 x "$WORK/certs.pem"
STEP="read keys from the exported .p12"
OPTS="-nocerts -nodes"; read_p12 x "$WORK/keys.pem"

# Splits each PEM block into its own file.
split_pem() { # $1 = file, $2 = prefix
    awk -v prefix="$2" '
        /-----BEGIN / { n++; file = sprintf("%s%03d.pem", prefix, n) }
        file { print > file }
        /-----END / { close(file); file = "" }
    ' "$1"
}
STEP="split certificates and keys"
split_pem "$WORK/certs.pem" "$WORK/cert-"
split_pem "$WORK/keys.pem" "$WORK/key-"

STEP="find the \"${NAME}\" certificate"
CERT=""
for c in "$WORK"/cert-*.pem; do
    [[ -f "$c" ]] || continue
    subject="$("$OPENSSL" x509 -in "$c" -noout -subject)"
    if [[ "$subject" =~ CN[[:space:]]*=[[:space:]]*"$NAME"([,/]|$) ]]; then CERT="$c"; break; fi
done
[[ -n "$CERT" ]] || { echo "✗ The \"${NAME}\" certificate was not found in the export." >&2; exit 1; }
"$OPENSSL" x509 -in "$CERT" -noout -pubkey > "$WORK/cert-pub.pem"

STEP="match the private key"
KEY=""
for k in "$WORK"/key-*.pem; do
    [[ -f "$k" ]] || continue
    if "$OPENSSL" pkey -in "$k" -pubout -out "$WORK/key-pub.pem" 2>/dev/null \
        && cmp -s "$WORK/key-pub.pem" "$WORK/cert-pub.pem"; then
        KEY="$k"; break
    fi
done
[[ -n "$KEY" ]] || { echo "✗ The private key for \"${NAME}\" was not found." >&2; exit 1; }

STEP="create the output .p12"
LEGACY=()
[[ "$IS3" == "1" ]] && LEGACY=(-legacy)   # 3DES/SHA1: accepted by `security import` on any macOS
"$OPENSSL" pkcs12 -export ${LEGACY[@]+"${LEGACY[@]}"} -inkey "$KEY" -in "$CERT" -name "$NAME" \
    -out "$OUT" -passout "pass:$OUT_PASS"

STEP="verify by importing into a temporary keychain"
TEST_KC="$WORK/verify.keychain-db"
KC_PASS="$("$OPENSSL" rand -hex 16)"
security create-keychain -p "$KC_PASS" "$TEST_KC"
security unlock-keychain -p "$KC_PASS" "$TEST_KC"
security import "$OUT" -k "$TEST_KC" -P "$OUT_PASS" -f pkcs12 -T /usr/bin/codesign >/dev/null
if ! security find-identity -p codesigning "$TEST_KC" | grep -q "\"$NAME\""; then
    echo "✗ The .p12 was imported but the \"${NAME}\" identity is missing." >&2
    exit 1
fi
echo "✓ Verified: the .p12 contains \"${NAME}\" and imports correctly."
