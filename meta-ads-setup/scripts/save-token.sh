#!/usr/bin/env bash
#
# save-token.sh — Securely save Meta Ads API credentials to ~/.env-meta-ads
#
# Why this script exists:
# - The "obvious" approach (read -s for hidden paste) has a real-world bug:
#   users paste the token multiple times because they see no visual feedback,
#   ending up with a triplicated token that Meta API rejects AND echoes back
#   in error messages — exposing the token in stdout/logs.
# - This script uses nano (visible paste, easy correction) plus validation
#   that confirms structure WITHOUT printing the token.
#
# Usage:
#   bash save-token.sh
#
# What it does:
#   1. Asks for AD_ACCOUNT_ID interactively (auto-prefixes act_).
#   2. Pre-writes ~/.env-meta-ads structure with empty ACCESS_TOKEN= line.
#   3. Opens it in nano so user pastes the token visibly (single paste).
#   4. Sets chmod 600.
#   5. Validates structure (line count, token length, prefix) without printing the token.
#   6. Reports OK / FAIL with actionable next step.
#
set -euo pipefail

ENV_FILE="$HOME/.env-meta-ads"

echo "=========================================="
echo "  Meta Ads CLI — Save Token Helper"
echo "=========================================="
echo

# --- Step 1: Get AD_ACCOUNT_ID ---
read -p "Pega tu Ad Account ID (con o sin prefijo 'act_'): " AD_ACC_INPUT
AD_ACC_INPUT="${AD_ACC_INPUT// /}"  # strip whitespace

if [[ -z "$AD_ACC_INPUT" ]]; then
  echo "[ERROR] Ad Account ID vacío. Aborto." >&2
  exit 1
fi

# Auto-prefix act_ if user gave numeric only
if [[ "$AD_ACC_INPUT" =~ ^[0-9]+$ ]]; then
  AD_ACCOUNT_ID="act_$AD_ACC_INPUT"
  echo "[i] Auto-añadido prefijo 'act_' → $AD_ACCOUNT_ID"
elif [[ "$AD_ACC_INPUT" =~ ^act_[0-9]+$ ]]; then
  AD_ACCOUNT_ID="$AD_ACC_INPUT"
else
  echo "[ERROR] Formato de Ad Account ID inválido. Esperado: 'act_<numeric>' o solo numérico." >&2
  exit 1
fi

# --- Step 2: Pre-write env file structure ---
if [[ -f "$ENV_FILE" ]]; then
  read -p "[!] Ya existe $ENV_FILE. ¿Sobrescribir? [y/N] " CONFIRM
  if [[ ! "$CONFIRM" =~ ^[yY] ]]; then
    echo "Aborto. Archivo existente intacto."
    exit 0
  fi
fi

cat > "$ENV_FILE" <<EOF
ACCESS_TOKEN=
AD_ACCOUNT_ID=$AD_ACCOUNT_ID
EOF

chmod 600 "$ENV_FILE"

# --- Step 3: Open in nano ---
echo
echo "Voy a abrir $ENV_FILE en nano."
echo
echo "INSTRUCCIONES:"
echo "  1. Posiciona el cursor JUSTO después de 'ACCESS_TOKEN='"
echo "  2. Pega el token UNA SOLA VEZ (click derecho o Ctrl+Shift+V)"
echo "  3. Verifica visualmente: el token debe terminar en 'ZD' (típico)."
echo "     Si ves '...ZDZDEAA...' significa que se pegó duplicado — borra el extra."
echo "  4. Guardar: Ctrl+O → Enter"
echo "  5. Salir:   Ctrl+X"
echo
read -p "Presiona Enter para abrir nano..."

nano "$ENV_FILE"

# --- Step 4: Validate ---
echo
echo "Validando estructura del archivo (sin imprimir el token)..."

# Re-apply chmod in case nano touched it
chmod 600 "$ENV_FILE"

FAILED=0

# Check 1: file exists and non-empty
if [[ ! -s "$ENV_FILE" ]]; then
  echo "[FAIL] Archivo vacío o no existe."
  exit 1
fi

# Check 2: exactly one ACCESS_TOKEN= line
TOKEN_LINES=$(grep -c '^ACCESS_TOKEN=' "$ENV_FILE" || true)
if [[ "$TOKEN_LINES" -ne 1 ]]; then
  echo "[FAIL] Esperaba 1 línea ACCESS_TOKEN=, encontré: $TOKEN_LINES"
  FAILED=1
fi

# Check 3: exactly one AD_ACCOUNT_ID= line
ACC_LINES=$(grep -c '^AD_ACCOUNT_ID=' "$ENV_FILE" || true)
if [[ "$ACC_LINES" -ne 1 ]]; then
  echo "[FAIL] Esperaba 1 línea AD_ACCOUNT_ID=, encontré: $ACC_LINES"
  FAILED=1
fi

# Check 4: AD_ACCOUNT_ID starts with act_
if ! grep -qE '^AD_ACCOUNT_ID=act_[0-9]+$' "$ENV_FILE"; then
  echo "[FAIL] AD_ACCOUNT_ID mal formado (debe ser 'act_' + numérico)."
  FAILED=1
fi

# Check 5: ACCESS_TOKEN value length is reasonable (100-400 chars)
TOKEN_LINE_LEN=$(grep '^ACCESS_TOKEN=' "$ENV_FILE" | wc -c)
TOKEN_LEN=$((TOKEN_LINE_LEN - 14))  # subtract "ACCESS_TOKEN=" (13) + newline (1)

if [[ "$TOKEN_LEN" -lt 50 ]]; then
  echo "[FAIL] ACCESS_TOKEN muy corto ($TOKEN_LEN chars). ¿Pegaste el token?"
  FAILED=1
elif [[ "$TOKEN_LEN" -gt 500 ]]; then
  echo "[FAIL] ACCESS_TOKEN sospechosamente largo ($TOKEN_LEN chars)."
  echo "       Posiblemente se pegó múltiples veces. Re-edita: nano $ENV_FILE"
  FAILED=1
fi

# Check 6: No literal newlines inside the token (token shouldn't span multiple lines)
TOKEN_VALUE_LINES=$(awk '/^ACCESS_TOKEN=/{flag=1; next} flag && /^$/{flag=0} flag' "$ENV_FILE" | wc -l)
if [[ "$TOKEN_VALUE_LINES" -ne 0 ]]; then
  echo "[WARN] Detecté contenido extra después de la línea ACCESS_TOKEN= que no es AD_ACCOUNT_ID=."
  echo "       Verifica con: nano $ENV_FILE"
fi

if [[ "$FAILED" -ne 0 ]]; then
  echo
  echo "=========================================="
  echo "  VALIDACIÓN FALLÓ"
  echo "=========================================="
  echo "Re-edita el archivo: nano $ENV_FILE"
  echo "Después corre: bash $(dirname "$0")/check-env.sh para diagnosticar."
  exit 1
fi

# --- Step 5: Success summary (does not print the token) ---
echo
echo "=========================================="
echo "  ✓ ARCHIVO GUARDADO Y VALIDADO"
echo "=========================================="
echo "Ubicación:    $ENV_FILE"
echo "Permisos:     $(stat -c '%a' "$ENV_FILE" 2>/dev/null || stat -f '%A' "$ENV_FILE" 2>/dev/null) (esperado: 600)"
echo "Token length: $TOKEN_LEN chars (rango esperado 100-400)"
echo "Ad Account:   $(grep '^AD_ACCOUNT_ID=' "$ENV_FILE" | cut -d= -f2)"
echo
echo "Próximo paso: validar autenticación con Meta API:"
echo "  source $ENV_FILE && meta auth status"
echo
echo "Si funciona, agregar auto-load al shell (Fase 7 del SKILL)."
