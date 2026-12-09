#!/usr/bin/env bash
# Creates (once) a self-signed "Prism Local Signing" code-signing certificate in the
# login keychain. This keeps Prism's signature stable across builds, so macOS keeps the
# Accessibility permission after every update.
#
# Usage: ./scripts/create-signing-cert.sh        (idempotent: does nothing if it already exists)
set -euo pipefail

NAME="Prism Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "✓ The \"${NAME}\" certificate already exists in the login keychain."
    security find-identity -p codesigning "$KEYCHAIN" | grep "$NAME" || true
    exit 0
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/cert.cnf" <<CNF
[ req ]
distinguished_name = dn
x509_extensions    = ext
prompt             = no
[ dn ]
CN = $NAME
O  = Prism
[ ext ]
basicConstraints     = critical, CA:false
keyUsage             = critical, digitalSignature
extendedKeyUsage     = critical, codeSigning
subjectKeyIdentifier = hash
CNF

echo "▸ Generating key and certificate (RSA 2048, 10 years)…"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -sha256 \
    -config "$TMP/cert.cnf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null

# Temporary password, only used to carry the .p12 into the keychain.
P12PASS="prism-$(openssl rand -hex 8)"
openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$NAME" \
    -out "$TMP/identity.p12" -passout "pass:$P12PASS" 2>/dev/null

echo "▸ Importing into the login keychain…"
# -T: codesign may use the key without asking for permission.
security import "$TMP/identity.p12" -k "$KEYCHAIN" -P "$P12PASS" -f pkcs12 \
    -T /usr/bin/codesign -T /usr/bin/security >/dev/null

echo "✓ Identity created:"
security find-identity -p codesigning "$KEYCHAIN" | grep "$NAME" || true

cat <<MSG

Note: the certificate is self-signed, so macOS marks it as "not trusted"
(CSSMERR_TP_NOT_TRUSTED). That's fine: codesign can still sign with it and the
signature is stable. There's no need to mark it as trusted.

If macOS asks for the keychain password for "codesign" while building, choose
"Always Allow", or run this once (it will ask for your Mac password):

  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -D "$NAME" -t private "$KEYCHAIN"
MSG
