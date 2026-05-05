#!/usr/bin/env bash
#
# check-env.sh — Diagnose ~/.env-meta-ads structure WITHOUT printing the token.
#
# Use this when:
# - You want to verify the env file is well-formed before running meta auth status.
# - meta auth status is failing with "Malformed access token" and you want to
#   understand why without exposing the token in chat/logs.
#
# What it checks (and reports):
# - File exists and is readable
# - Permissions are 600 (or warns)
# - Exactly one ACCESS_TOKEN= line
# - Exactly one AD_ACCOUNT_ID= line, with act_ prefix and numeric tail
# - Token length is in 100-400 char range (single, well-formed Meta token)
# - No suspicious patterns (e.g., "ZDZDEAA" indicating triplicated paste)
#
# What it does NOT do:
# - Print the token (ever)
# - Validate the token with Meta API (use `meta auth status` for that)
#
set -euo pipefail

ENV_FILE="${1:-$HOME/.env-meta-ads}"

echo "=== Meta Ads env file diagnostic ==="
echo "File: $ENV_FILE"
echo

# --- Existence ---
if [[ ! -f "$ENV_FILE" ]]; then
  echo "[FAIL] No existe."
  echo "       Crear con: bash $(dirname "$0")/save-token.sh"
  exit 1
fi

if [[ ! -r "$ENV_FILE" ]]; then
  echo "[FAIL] Existe pero no se puede leer (permisos)."
  exit 1
fi

# --- Permissions ---
PERMS=$(stat -c '%a' "$ENV_FILE" 2>/dev/null || stat -f '%A' "$ENV_FILE" 2>/dev/null || echo "unknown")
if [[ "$PERMS" == "600" ]]; then
  echo "[OK]   Permisos: 600"
else
  echo "[WARN] Permisos: $PERMS (esperado: 600). Fix: chmod 600 $ENV_FILE"
fi

# --- File size sanity ---
FILE_SIZE=$(wc -c < "$ENV_FILE")
if [[ "$FILE_SIZE" -lt 100 ]]; then
  echo "[FAIL] Archivo muy pequeño ($FILE_SIZE bytes). Probablemente token vacío."
  exit 1
fi
echo "[OK]   Tamaño: $FILE_SIZE bytes"

# --- ACCESS_TOKEN line count ---
TOKEN_LINES=$(grep -c '^ACCESS_TOKEN=' "$ENV_FILE" || true)
if [[ "$TOKEN_LINES" -ne 1 ]]; then
  echo "[FAIL] Líneas ACCESS_TOKEN=: $TOKEN_LINES (esperado: 1)"
  exit 1
fi
echo "[OK]   1 línea ACCESS_TOKEN="

# --- AD_ACCOUNT_ID line count + format ---
ACC_LINES=$(grep -c '^AD_ACCOUNT_ID=' "$ENV_FILE" || true)
if [[ "$ACC_LINES" -ne 1 ]]; then
  echo "[FAIL] Líneas AD_ACCOUNT_ID=: $ACC_LINES (esperado: 1)"
  exit 1
fi

if ! grep -qE '^AD_ACCOUNT_ID=act_[0-9]+$' "$ENV_FILE"; then
  AD_VALUE=$(grep '^AD_ACCOUNT_ID=' "$ENV_FILE" | cut -d= -f2)
  echo "[FAIL] AD_ACCOUNT_ID mal formado: '$AD_VALUE'"
  echo "       Debe ser 'act_' + dígitos (ej. act_3373046646080988)"
  exit 1
fi
echo "[OK]   AD_ACCOUNT_ID bien formado: $(grep '^AD_ACCOUNT_ID=' "$ENV_FILE" | cut -d= -f2)"

# --- Token length ---
TOKEN_LINE_LEN=$(grep '^ACCESS_TOKEN=' "$ENV_FILE" | head -c -1 | wc -c)  # head -c -1 strips trailing newline
TOKEN_LEN=$((TOKEN_LINE_LEN - 13))  # subtract "ACCESS_TOKEN="

if [[ "$TOKEN_LEN" -lt 50 ]]; then
  echo "[FAIL] Token muy corto: $TOKEN_LEN chars. ¿Está vacío o cortado?"
  exit 1
elif [[ "$TOKEN_LEN" -lt 100 ]]; then
  echo "[WARN] Token corto: $TOKEN_LEN chars (rango típico: 150-300)."
  echo "       Algunos tokens válidos son de este largo. Si meta auth status falla, regenerar."
elif [[ "$TOKEN_LEN" -gt 500 ]]; then
  echo "[FAIL] Token sospechosamente largo: $TOKEN_LEN chars."
  echo "       Probable: pegado múltiple. Revisar con: nano $ENV_FILE"
  exit 1
elif [[ "$TOKEN_LEN" -gt 400 ]]; then
  echo "[WARN] Token largo: $TOKEN_LEN chars."
  echo "       Posible duplicación. Verificar manualmente."
else
  echo "[OK]   Largo del token: $TOKEN_LEN chars (en rango)"
fi

# --- Detect known multiplication patterns ---
# Meta tokens typically end in ZD or similar. If we see "ZDZDEAA" or "...ZDZDEAA..." in the middle
# of the token, that's almost certainly two tokens concatenated.
TOKEN_LINE=$(grep '^ACCESS_TOKEN=' "$ENV_FILE")
if echo "$TOKEN_LINE" | grep -qE 'ZDZDE[A-Z]{2}[0-9]'; then
  echo "[FAIL] Detectado patrón de duplicación: 'ZDZD' seguido de 'EAA...'"
  echo "       El token está pegado múltiples veces. Re-edita: nano $ENV_FILE"
  exit 1
fi

# --- Final verdict ---
echo
echo "=== TODO EN ORDEN ==="
echo "Próximo paso: cargar el env y validar con Meta API:"
echo "  set -a && source $ENV_FILE && set +a && meta auth status"
echo
echo "Si meta auth status retorna 'Authenticated', el setup está completo."
echo "Si retorna 'Invalid OAuth access token', el token fue revocado o nunca fue válido — regenerar."
