#!/usr/bin/env bash
# Uso: scripts/build-web.sh https://SUA-API.onrender.com/api
set -euo pipefail
API="${1:?Informe a URL da API terminando em /api}"
cd "$(dirname "$0")/../mobile"
flutter build web --release --dart-define=API_BASE_URL="$API"
cat > build/web/vercel.json <<'JSON'
{
  "cleanUrls": true,
  "rewrites": [{ "source": "/(.*)", "destination": "/index.html" }],
  "headers": [
    { "source": "/(.*)", "headers": [{ "key": "X-Content-Type-Options", "value": "nosniff" }] }
  ]
}
JSON
echo "Pronto: mobile/build/web (publique essa pasta na Vercel)"
