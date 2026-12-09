#!/usr/bin/env bash
# Exporta la identidad «Prism Local Signing» (certificado + clave privada) a un .p12
# protegido con contraseña, FUERA del repositorio, para usarla como secreto en GitHub Actions.
#
# Uso: ./scripts/export-signing-cert.sh [ruta-salida.p12]
#      (por defecto ~/Desktop/prism-signing.p12)
#
# macOS pedirá la contraseña del llavero para permitir la exportación de la clave
# (es normal: elige «Permitir»).
#
# Pasos:
#   1. `security export` exporta TODAS las identidades del llavero de inicio de sesión.
#   2. OpenSSL separa certificados y claves y se queda solo con «Prism Local Signing»
#      (emparejando la clave por su clave pública, sin depender de atributos del .p12).
#   3. Se crea un .p12 nuevo con algoritmos «legacy» (3DES/SHA1), que `security import`
#      acepta en cualquier macOS, incluido el runner de GitHub Actions.
#   4. Se verifica importándolo en un llavero temporal, igual que hace el workflow.
set -Eeuo pipefail

NAME="Prism Local Signing"
OUT="${1:-$HOME/Desktop/prism-signing.p12}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STEP="inicio"
trap 'echo "✗ Error en el paso: ${STEP}. Revisa los mensajes de arriba." >&2' ERR

# --- OpenSSL: preferir OpenSSL 3 de Homebrew; si no, el del sistema (LibreSSL) ---
STEP="buscar OpenSSL"
OPENSSL=""
for candidate in /opt/homebrew/bin/openssl \
                 "$( (brew --prefix openssl@3 2>/dev/null || true) )/bin/openssl" \
                 /usr/local/bin/openssl /usr/bin/openssl; do
    if [[ -x "$candidate" ]]; then OPENSSL="$candidate"; break; fi
done
[[ -n "$OPENSSL" ]] || { echo "✗ No se encontró openssl." >&2; exit 1; }
OPENSSL_VERSION="$("$OPENSSL" version)"
IS_OPENSSL3=0
[[ "$OPENSSL_VERSION" == OpenSSL\ 3* ]] && IS_OPENSSL3=1
echo "▸ Usando $OPENSSL ($OPENSSL_VERSION)"

# --- Ruta de salida fuera del repositorio ---
STEP="comprobar la ruta de salida"
OUT_DIR="$(cd "$(dirname "$OUT")" 2>/dev/null && pwd)" || { echo "✗ No existe la carpeta de $OUT" >&2; exit 1; }
OUT="$OUT_DIR/$(basename "$OUT")"
case "$OUT_DIR/" in
    "$REPO_ROOT"/*) echo "✗ No guardes el .p12 dentro del repositorio ($REPO_ROOT)." >&2; exit 1 ;;
esac

STEP="buscar la identidad"
if ! security find-identity -p codesigning | grep -q "\"$NAME\""; then
    echo "✗ No existe la identidad «${NAME}». Créala con ./scripts/create-signing-cert.sh" >&2
    exit 1
fi

STEP="leer la contraseña"
read -r -s -p "Contraseña para proteger el .p12: " P12PASS; echo
read -r -s -p "Repite la contraseña: " P12PASS2; echo
[[ "$P12PASS" == "$P12PASS2" && -n "$P12PASS" ]] || { echo "✗ Las contraseñas no coinciden o están vacías." >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Exportar todas las identidades (macOS pedirá permiso).
STEP="exportar del llavero (security export)"
EXPORT_PASS="$("$OPENSSL" rand -hex 16)"
security export -k "$HOME/Library/Keychains/login.keychain-db" -t identities -f pkcs12 \
    -P "$EXPORT_PASS" -o "$TMP/all.p12"

STEP="extraer y verificar la identidad"
/bin/bash "$(dirname "$0")/lib-extract-identity.sh" "$OPENSSL" "$IS_OPENSSL3" "$TMP/all.p12" "$EXPORT_PASS" \
    "$NAME" "$OUT" "$P12PASS"
STEP="permisos del archivo"
chmod 600 "$OUT"

echo "✓ Exportado y verificado: $OUT"
cat <<MSG

Ahora sube los secretos al repositorio de GitHub:

  base64 -i "$OUT" | gh secret set SIGNING_CERT_P12_BASE64 --repo Nonillo/Prism
  gh secret set SIGNING_CERT_PASSWORD --repo Nonillo/Prism     # pega la contraseña del .p12

Guarda el .p12 en un lugar seguro (gestor de contraseñas) y bórralo del Escritorio.
MSG
