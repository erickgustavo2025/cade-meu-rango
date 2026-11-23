#!/usr/bin/env bash
set -Eeuo pipefail

ZIP_PATH="${1:-}"
PROJECT_DIR="${2:-${CADE_MEU_RANGO_DIR:-$HOME/projetos/cade_meu_rango}}"

if [[ -z "$ZIP_PATH" ]]; then
  for candidate in /mnt/c/Users/*/Downloads/cade_meu_rango_fixed*.zip; do
    [[ -f "$candidate" ]] || continue
    if [[ -z "$ZIP_PATH" || "$candidate" -nt "$ZIP_PATH" ]]; then
      ZIP_PATH="$candidate"
    fi
  done
fi

if [[ -z "$ZIP_PATH" || ! -f "$ZIP_PATH" ]]; then
  echo "Não encontrei cade_meu_rango_fixed.zip nos Downloads do Windows."
  exit 1
fi

REQUIRED_COMMANDS=(unzip rsync)
if [[ "${UPDATE_ONLY_FILES:-0}" != "1" ]]; then
  REQUIRED_COMMANDS+=(flutter)
fi
for command_name in "${REQUIRED_COMMANDS[@]}"; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    echo "Comando obrigatório não encontrado: $command_name"
    exit 1
  fi
done

PROJECT_DIR="$(realpath -m "$PROJECT_DIR")"
if [[ "$PROJECT_DIR" == "/" || "$PROJECT_DIR" == "$HOME" || "$(basename "$PROJECT_DIR")" != "cade_meu_rango" ]]; then
  echo "Destino recusado por segurança: $PROJECT_DIR"
  echo "O diretório precisa terminar em /cade_meu_rango."
  exit 1
fi

TEMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf -- "$TEMP_DIR"
}
trap cleanup EXIT

echo "==> Conferindo o pacote"
unzip -q "$ZIP_PATH" -d "$TEMP_DIR"
SOURCE_DIR="$TEMP_DIR/cade_meu_rango"
if [[ ! -f "$SOURCE_DIR/compose.yaml" || ! -f "$SOURCE_DIR/backend/package.json" || ! -f "$SOURCE_DIR/mobile/pubspec.yaml" ]]; then
  echo "O ZIP não contém um projeto Cadê Meu Rango válido."
  exit 1
fi

mkdir -p "$PROJECT_DIR"
BACKUP_DIR="$PROJECT_DIR/.update-backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

RSYNC_ARGS=(
  -a
  --delete
  --backup
  --backup-dir="$BACKUP_DIR"
  --exclude=/.env
  --exclude=/.git/
  --exclude=/.update-backups/
  --exclude=/backend/node_modules/
  --exclude=/backend/dist/
  --exclude=/backend/uploads/
  --exclude=/mobile/.dart_tool/
  --exclude=/mobile/build/
  --exclude=/mobile/android/local.properties
  --exclude=/mobile/android/.gradle/
  --exclude=/mobile/android/app/build/
  --exclude=/cade-meu-rango-*.apk
)

# O wrapper Android completo é gerado localmente pelo Flutter. Se já existe,
# ele é preservado para a atualização não trazer de volta o wrapper parcial.
if [[ -f "$PROJECT_DIR/mobile/android/gradlew" ]]; then
  RSYNC_ARGS+=(--exclude=/mobile/android/)
fi

echo "==> Atualizando os arquivos do projeto"
rsync "${RSYNC_ARGS[@]}" "$SOURCE_DIR/" "$PROJECT_DIR/"
chmod +x "$PROJECT_DIR/rango.sh" "$PROJECT_DIR"/scripts/*.sh "$PROJECT_DIR"/scripts/termux/*.sh

if [[ "${UPDATE_INSTALL_COMMAND:-1}" == "1" ]]; then
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$PROJECT_DIR/rango.sh" "$HOME/.local/bin/rango"
fi

if [[ ! -f "$PROJECT_DIR/.env" ]]; then
  cp "$PROJECT_DIR/.env.example" "$PROJECT_DIR/.env"
  echo "==> .env criado a partir do exemplo"
fi

if [[ "${UPDATE_ONLY_FILES:-0}" != "1" ]]; then
  echo "==> Atualizando o projeto Flutter"
  (
    cd "$PROJECT_DIR"
    ./scripts/bootstrap-mobile.sh
  )
fi

echo
echo "Atualização concluída."
echo "Projeto: $PROJECT_DIR"
echo "Backup dos arquivos substituídos: $BACKUP_DIR"
echo "O Docker não foi iniciado."
echo "Use '$PROJECT_DIR/rango.sh rebuild-api' para aplicar a nova API."
echo "Depois, use '$PROJECT_DIR/rango.sh start|stop|status|logs|build-apk'."
