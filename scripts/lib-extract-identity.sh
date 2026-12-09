#!/usr/bin/env bash
# Extrae una identidad (certificado + su clave privada) de un .p12 con varias identidades,
# la reempaqueta en un .p12 compatible con `security import` y lo verifica importándolo
# en un llavero temporal. Lo usa export-signing-cert.sh (y se puede probar por separado).
#
# Uso: lib-extract-identity.sh <openssl> <es_openssl3 0|1> <entrada.p12> <pass_entrada> \
#                              <nombre_CN> <salida.p12> <pass_salida>
set -Eeuo pipefail

OPENSSL="$1"; IS3="$2"; IN="$3"; IN_PASS="$4"; NAME="$5"; OUT="$6"; OUT_PASS="$7"
STEP="inicio"
trap 'echo "✗ Error en el paso: ${STEP}." >&2' ERR

WORK="$(mktemp -d)"
TEST_KC=""
cleanup() {
    if [[ -n "$TEST_KC" && -f "$TEST_KC" ]]; then security delete-keychain "$TEST_KC" 2>/dev/null || true; fi
    rm -rf "$WORK"
}
trap cleanup EXIT

# Lee el .p12; con OpenSSL 3 reintenta con -legacy (RC2/3DES) si hace falta.
read_p12() { # $1 = opciones extra (-nokeys | -nocerts -nodes), $2 = salida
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

STEP="leer certificados del .p12 exportado"
OPTS="-nokeys"; read_p12 x "$WORK/certs.pem"
STEP="leer claves del .p12 exportado"
OPTS="-nocerts -nodes"; read_p12 x "$WORK/keys.pem"

# Separa cada bloque PEM en su propio archivo.
split_pem() { # $1 = archivo, $2 = prefijo
    awk -v prefix="$2" '
        /-----BEGIN / { n++; file = sprintf("%s%03d.pem", prefix, n) }
        file { print > file }
        /-----END / { close(file); file = "" }
    ' "$1"
}
STEP="separar certificados y claves"
split_pem "$WORK/certs.pem" "$WORK/cert-"
split_pem "$WORK/keys.pem" "$WORK/key-"

STEP="localizar el certificado «${NAME}»"
CERT=""
for c in "$WORK"/cert-*.pem; do
    [[ -f "$c" ]] || continue
    subject="$("$OPENSSL" x509 -in "$c" -noout -subject)"
    if [[ "$subject" =~ CN[[:space:]]*=[[:space:]]*"$NAME"([,/]|$) ]]; then CERT="$c"; break; fi
done
[[ -n "$CERT" ]] || { echo "✗ No se encontró el certificado «${NAME}» en la exportación." >&2; exit 1; }
"$OPENSSL" x509 -in "$CERT" -noout -pubkey > "$WORK/cert-pub.pem"

STEP="emparejar la clave privada"
KEY=""
for k in "$WORK"/key-*.pem; do
    [[ -f "$k" ]] || continue
    if "$OPENSSL" pkey -in "$k" -pubout -out "$WORK/key-pub.pem" 2>/dev/null \
        && cmp -s "$WORK/key-pub.pem" "$WORK/cert-pub.pem"; then
        KEY="$k"; break
    fi
done
[[ -n "$KEY" ]] || { echo "✗ No se encontró la clave privada de «${NAME}»." >&2; exit 1; }

STEP="crear el .p12 de salida"
LEGACY=()
[[ "$IS3" == "1" ]] && LEGACY=(-legacy)   # 3DES/SHA1: lo acepta `security import` en cualquier macOS
"$OPENSSL" pkcs12 -export ${LEGACY[@]+"${LEGACY[@]}"} -inkey "$KEY" -in "$CERT" -name "$NAME" \
    -out "$OUT" -passout "pass:$OUT_PASS"

STEP="verificar importando en un llavero temporal"
TEST_KC="$WORK/verify.keychain-db"
KC_PASS="$("$OPENSSL" rand -hex 16)"
security create-keychain -p "$KC_PASS" "$TEST_KC"
security unlock-keychain -p "$KC_PASS" "$TEST_KC"
security import "$OUT" -k "$TEST_KC" -P "$OUT_PASS" -f pkcs12 -T /usr/bin/codesign >/dev/null
if ! security find-identity -p codesigning "$TEST_KC" | grep -q "\"$NAME\""; then
    echo "✗ El .p12 se importó pero no aparece la identidad «${NAME}»." >&2
    exit 1
fi
echo "✓ Verificado: el .p12 contiene «${NAME}» y se importa correctamente."
