#!/usr/bin/env bash
# Crea (una sola vez) un certificado autofirmado de firma de código "Prism Local Signing"
# en el llavero de inicio de sesión. Así la firma de Prism es estable entre compilaciones
# y macOS conserva el permiso de Accesibilidad tras cada actualización.
#
# Uso: ./scripts/create-signing-cert.sh        (idempotente: si ya existe, no hace nada)
set -euo pipefail

NAME="Prism Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-certificate -c "$NAME" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "✓ El certificado «${NAME}» ya existe en el llavero de inicio de sesión."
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

echo "▸ Generando clave y certificado (RSA 2048, 10 años)…"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -sha256 \
    -config "$TMP/cert.cnf" -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null

# Contraseña temporal solo para transportar el .p12 hasta el llavero.
P12PASS="prism-$(openssl rand -hex 8)"
openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$NAME" \
    -out "$TMP/identity.p12" -passout "pass:$P12PASS" 2>/dev/null

echo "▸ Importando en el llavero de inicio de sesión…"
# -T: codesign puede usar la clave sin pedir permiso.
security import "$TMP/identity.p12" -k "$KEYCHAIN" -P "$P12PASS" -f pkcs12 \
    -T /usr/bin/codesign -T /usr/bin/security >/dev/null

echo "✓ Identidad creada:"
security find-identity -p codesigning "$KEYCHAIN" | grep "$NAME" || true

cat <<MSG

Nota: el certificado es autofirmado, así que macOS lo marca como «no fiable»
(CSSMERR_TP_NOT_TRUSTED). No importa: codesign puede firmar con él igualmente y la
firma es estable. No hace falta marcarlo como de confianza.

Si al compilar macOS pide la contraseña del llavero para «codesign», elige
«Permitir siempre», o ejecuta una vez (te pedirá la contraseña de tu Mac):

  security set-key-partition-list -S apple-tool:,apple:,codesign: -s -D "$NAME" -t private "$KEYCHAIN"
MSG
