#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR=/opt/cade-meu-rango
BACKEND_DIR="$PROJECT_DIR/backend"
STATE_DIR="$PROJECT_DIR/.termux"

# O proot-distro inclui os binários do Termux no PATH do Ubuntu. Isso pode
# fazer o npm usar o Node compilado para Android e tentar vincular bibliotecas
# como liblog dentro do Linux. Restrinja o ambiente aos binários do convidado.
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

say() {
  printf '\n==> %s\n' "$*"
}

install_node_24() {
  local node_arch archive sums_file expected
  case "$(uname -m)" in
    aarch64|arm64) node_arch=arm64 ;;
    x86_64|amd64) node_arch=x64 ;;
    *)
      echo "Arquitetura não suportada pelo instalador: $(uname -m)" >&2
      echo "Use um aparelho Android 64 bits (arm64 ou x86_64)." >&2
      exit 1
      ;;
  esac

  sums_file=/tmp/node-v24-SHASUMS256.txt
  curl -fL --retry 3 \
    https://nodejs.org/dist/latest-v24.x/SHASUMS256.txt \
    -o "$sums_file"
  archive=$(awk -v suffix="linux-${node_arch}.tar.xz" \
    '$2 ~ suffix "$" {print $2; exit}' "$sums_file")
  [[ -n "$archive" ]] || {
    echo "Não encontrei o binário do Node 24 para $node_arch." >&2
    exit 1
  }

  curl -fL --retry 3 \
    "https://nodejs.org/dist/latest-v24.x/$archive" \
    -o "/tmp/$archive"
  expected=$(awk -v file="$archive" '$2 == file {print $1; exit}' "$sums_file")
  printf '%s  %s\n' "$expected" "$archive" |
    (cd /tmp && sha256sum -c -)
  tar -xJf "/tmp/$archive" -C /usr/local --strip-components=1
  rm -f "/tmp/$archive" "$sums_file"
}

[[ $(id -u) -eq 0 ]] || {
  echo "Execute este script através de scripts/termux.sh no Termux." >&2
  exit 1
}

mkdir -p "$STATE_DIR" "$BACKEND_DIR/uploads"
export DEBIAN_FRONTEND=noninteractive

say "Instalando dependências do Ubuntu"
apt-get update
apt-get install -y --no-install-recommends \
  build-essential \
  ca-certificates \
  curl \
  openssl \
  python3 \
  xz-utils

node_major=0
node_platform=missing
if command -v node >/dev/null 2>&1; then
  node_major=$(node -p 'Number(process.versions.node.split(".")[0])' 2>/dev/null || echo 0)
  node_platform=$(node -p 'process.platform' 2>/dev/null || echo unknown)
fi
if [[ "$node_major" -lt 24 || "$node_platform" != linux ]]; then
  say "Instalando Node.js 24 oficial para Linux"
  install_node_24
  hash -r
fi

node_path=$(command -v node)
node_platform=$(node -p 'process.platform')
[[ "$node_platform" == linux ]] || {
  echo "Node incompatível: plataforma '$node_platform' em $node_path." >&2
  echo "O Ubuntu precisa usar o Node oficial para Linux." >&2
  exit 1
}
case "$node_path" in
  /data/data/*)
    echo "Node incompatível encontrado fora do Ubuntu: $node_path" >&2
    exit 1
    ;;
esac
printf 'Node: %s (%s, %s)\n' "$(node --version)" "$node_platform" "$node_path"
printf 'npm: %s\n' "$(npm --version)"

if [[ ! -f "$BACKEND_DIR/.env" ]]; then
  say "Criando configuração local"
  jwt_secret=$(openssl rand -hex 48)
  umask 077
  cat >"$BACKEND_DIR/.env" <<EOF
NODE_ENV=production
PORT=3000
DATABASE_URL=postgresql://cade:cade_local_password@127.0.0.1:55432/cade_meu_rango
JWT_SECRET=$jwt_secret
JWT_EXPIRES_IN=8h
CORS_ORIGINS=*
PUBLIC_BASE_URL=http://127.0.0.1:3000
UPLOAD_DIR=uploads
SCHOOL_TIMEZONE=America/Sao_Paulo
DEMO_PASSWORD=Rango@2026
REPRESENTATIVE_PASSWORD_PREFIX=Rango
EOF
  chmod 600 "$BACKEND_DIR/.env"
else
  sed -i \
    's#@127\.0\.0\.1:5432/cade_meu_rango#@127.0.0.1:55432/cade_meu_rango#' \
    "$BACKEND_DIR/.env"
fi

say "Instalando dependências do backend"
cd "$BACKEND_DIR"
npm ci --no-audit --no-fund
npx prisma generate

say "Aplicando banco e dados de demonstração"
npx prisma migrate deploy
npm run db:seed

say "Compilando a API"
npm run build
test -f "$BACKEND_DIR/dist/main.js"

date -u +'%Y-%m-%dT%H:%M:%SZ' >"$STATE_DIR/setup-complete"
say "Ambiente Ubuntu configurado"
