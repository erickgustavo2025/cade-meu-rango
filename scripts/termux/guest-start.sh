#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR=/opt/cade-meu-rango
BACKEND_DIR="$PROJECT_DIR/backend"
LOG_FILE="$PROJECT_DIR/.termux/server.log"

# Não deixe o PATH herdado do Termux selecionar o Node para Android.
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

mkdir -p "$(dirname "$LOG_FILE")"
exec >>"$LOG_FILE" 2>&1

echo ""
echo "[$(date -Is)] Iniciando Cadê Meu Rango"
if [[ $(node -p 'process.platform' 2>/dev/null || true) != linux ]]; then
  echo "Erro: o Ubuntu não encontrou um Node.js válido para Linux." >&2
  echo "Rode novamente: bash scripts/termux.sh install" >&2
  exit 1
fi
cd "$BACKEND_DIR"
npx prisma migrate deploy
exec npm run start:prod
