#!/usr/bin/env bash
# Exporta la identidad «Prism Local Signing» (certificado + clave privada) a un .p12
# protegido con contraseña, FUERA del repositorio, para usarla como secreto en GitHub Actions.
#
# Uso: ./scripts/export-signing-cert.sh [ruta-salida.p12]
#      (por defecto ~/Desktop/prism-signing.p12)
#
# macOS puede pedir la contraseña del llavero para permitir la exportación de la clave.
set -euo pipefail

NAME="Prism Local Signing"
OUT="${1:-$HOME/Desktop/prism-signing.p12}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

case "$(cd "$(dirname "$OUT")" 2>/dev/null && pwd)/" in
    "$REPO_ROOT"/*) echo "✗ No guardes el .p12 dentro del repositorio ($REPO_ROOT)."; exit 1 ;;
esac

if ! security find-identity -p codesigning | grep -q "\"$NAME\""; then
    echo "✗ No existe la identidad «${NAME}». Créala con ./scripts/create-signing-cert.sh"
    exit 1
fi

read -r -s -p "Contraseña para proteger el .p12: " P12PASS; echo
read -r -s -p "Repite la contraseña: " P12PASS2; echo
[[ "$P12PASS" == "$P12PASS2" && -n "$P12PASS" ]] || { echo "✗ Las contraseñas no coinciden o están vacías."; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Exporta todas las identidades del llavero y se queda solo con la de Prism.
security export -k "$HOME/Library/Keychains/login.keychain-db" -t identities -f pkcs12 \
    -P "$P12PASS" -o "$TMP/all.p12"
openssl pkcs12 -in "$TMP/all.p12" -passin "pass:$P12PASS" -nodes -out "$TMP/all.pem" 2>/dev/null
# Extrae el bloque de certificado y la clave asociados a «Prism Local Signing».
awk -v name="$NAME" '
    /friendlyName:/ { keep = (index($0, name) > 0) }
    keep { print }
' "$TMP/all.pem" > "$TMP/prism.pem"
grep -q "PRIVATE KEY" "$TMP/prism.pem" && grep -q "CERTIFICATE" "$TMP/prism.pem" || {
    echo "✗ No se pudo aislar la clave de «${NAME}»."; exit 1; }
openssl pkcs12 -export -in "$TMP/prism.pem" -name "$NAME" -out "$OUT" -passout "pass:$P12PASS" 2>/dev/null
chmod 600 "$OUT"

echo "✓ Exportado a: $OUT"
cat <<MSG

Ahora sube los secretos al repositorio de GitHub (desde la carpeta del proyecto):

  base64 -i "$OUT" | gh secret set SIGNING_CERT_P12_BASE64 --repo Nonillo/Prism
  gh secret set SIGNING_CERT_PASSWORD --repo Nonillo/Prism     # pega la contraseña cuando la pida

Guarda el .p12 en un lugar seguro (gestor de contraseñas) y bórralo del Escritorio.
MSG
