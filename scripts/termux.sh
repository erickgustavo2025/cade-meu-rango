#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SOURCE_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
APP_HOME=${RANGO_HOME:-"$HOME/cade_meu_rango"}
STATE_DIR="$APP_HOME/.termux"
CONTAINER_FILE="$STATE_DIR/container"
SETUP_MARKER="$STATE_DIR/setup-complete"
LOG_FILE="$STATE_DIR/server.log"
PID_FILE="$STATE_DIR/proot.pid"
PG_DATA_DIR="$STATE_DIR/postgres-data"
PG_SOCKET_DIR="$STATE_DIR/postgres-socket"
PG_LOG_FILE="$STATE_DIR/postgres.log"
PG_PORT=55432
PG_SUPERUSER=rango_admin
DEFAULT_CONTAINER=rango-ubuntu
GUEST_ROOT=/opt/cade-meu-rango
HEALTH_URL=http://127.0.0.1:3000/api/health

say() {
  printf '%s\n' "$*"
}

fail() {
  printf 'Erro: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Cadê Meu Rango no Termux

Uso:
  bash scripts/termux.sh install   instala e inicia tudo
  rango start                      inicia API e PostgreSQL
  rango stop                       encerra os processos
  rango restart                    reinicia o servidor
  rango status                     mostra estado e endereços
  rango logs                       acompanha os logs (Ctrl+C sai)
  rango doctor                     verifica o ambiente
  rango shell                      abre o Ubuntu do projeto
EOF
}

require_termux() {
  command -v pkg >/dev/null 2>&1 ||
    fail "este script precisa ser executado no Termux, não dentro do Ubuntu."
  case ${PREFIX:-} in
    /data/data/*/files/usr) ;;
    *) fail "ambiente Termux não reconhecido (PREFIX=${PREFIX:-vazio})." ;;
  esac
}

copy_project_to_private_storage() {
  mkdir -p "$APP_HOME"
  source_path=$(CDPATH= cd -- "$SOURCE_ROOT" && pwd -P)
  app_path=$(CDPATH= cd -- "$APP_HOME" && pwd -P)

  if [ "$source_path" != "$app_path" ]; then
    say "Copiando o projeto para o armazenamento privado do Termux..."
    (
      cd "$SOURCE_ROOT"
      tar \
        --exclude='./.git' \
        --exclude='./.termux' \
        --exclude='./backend/.env' \
        --exclude='./backend/node_modules' \
        --exclude='./backend/dist' \
        --exclude='./backend/uploads' \
        --exclude='./mobile/.dart_tool' \
        --exclude='./mobile/build' \
        -cf - .
    ) | (cd "$APP_HOME" && tar -xf -)
  fi

  mkdir -p "$STATE_DIR" "$APP_HOME/backend/uploads"
  chmod +x \
    "$APP_HOME/scripts/termux.sh" \
    "$APP_HOME/scripts/termux/guest-setup.sh" \
    "$APP_HOME/scripts/termux/guest-start.sh"
  ln -sf "$APP_HOME/scripts/termux.sh" "$PREFIX/bin/rango"
}

container_name() {
  if [ -s "$CONTAINER_FILE" ]; then
    sed -n '1p' "$CONTAINER_FILE"
  else
    printf '%s\n' "$DEFAULT_CONTAINER"
  fi
}

container_works() {
  proot-distro login "$1" -- /bin/true >/dev/null 2>&1
}

proot_distro_works() {
  proot-distro --help >/dev/null 2>&1
}

repair_proot_distro() {
  if proot_distro_works; then
    return
  fi

  say "O proot-distro está com dependências inconsistentes; reparando Python e proot-distro..."
  apt-get install --reinstall -y python proot-distro
  hash -r
  proot_distro_works || {
    first_line=$(sed -n '1p' "$PREFIX/bin/proot-distro" 2>/dev/null || true)
    fail "proot-distro continua quebrado após a reinstalação (${first_line:-sem interpretador})."
  }
}

native_postgres_ready() {
  pg_isready -q -h 127.0.0.1 -p "$PG_PORT" >/dev/null 2>&1
}

initialize_native_postgres() {
  if [ -f "$PG_DATA_DIR/PG_VERSION" ]; then
    return
  fi

  say "Criando o PostgreSQL nativo do Termux..."
  mkdir -p "$PG_DATA_DIR" "$PG_SOCKET_DIR"
  initdb \
    -D "$PG_DATA_DIR" \
    --username="$PG_SUPERUSER" \
    --encoding=UTF8 \
    --locale=C \
    --auth-local=trust \
    --auth-host=scram-sha-256 \
    --no-instructions
  cat >>"$PG_DATA_DIR/postgresql.conf" <<EOF

# Cadê Meu Rango — banco acessível apenas no próprio Android.
listen_addresses = '127.0.0.1'
port = $PG_PORT
unix_socket_directories = '$PG_SOCKET_DIR'
dynamic_shared_memory_type = mmap
max_connections = 40
shared_buffers = 32MB
EOF
}

start_native_postgres() {
  mkdir -p "$PG_SOCKET_DIR"
  if native_postgres_ready; then
    return
  fi

  pg_ctl \
    -D "$PG_DATA_DIR" \
    -l "$PG_LOG_FILE" \
    -w -t 60 start || {
      say "O PostgreSQL nativo não iniciou. Últimas linhas do log:"
      [ -f "$PG_LOG_FILE" ] && tail -n 80 "$PG_LOG_FILE" || true
      exit 1
    }
  native_postgres_ready || fail "PostgreSQL iniciou, mas não respondeu na porta $PG_PORT."
}

prepare_native_database() {
  role_exists=$(psql \
    -h "$PG_SOCKET_DIR" -p "$PG_PORT" \
    -U "$PG_SUPERUSER" -d postgres -tAc \
    "SELECT 1 FROM pg_roles WHERE rolname='cade'" | tr -d '[:space:]')
  if [ "$role_exists" != 1 ]; then
    psql -h "$PG_SOCKET_DIR" -p "$PG_PORT" \
      -U "$PG_SUPERUSER" -d postgres -v ON_ERROR_STOP=1 \
      -c "CREATE ROLE cade LOGIN PASSWORD 'cade_local_password';"
  else
    psql -h "$PG_SOCKET_DIR" -p "$PG_PORT" \
      -U "$PG_SUPERUSER" -d postgres -v ON_ERROR_STOP=1 \
      -c "ALTER ROLE cade WITH LOGIN PASSWORD 'cade_local_password';"
  fi

  database_exists=$(psql \
    -h "$PG_SOCKET_DIR" -p "$PG_PORT" \
    -U "$PG_SUPERUSER" -d postgres -tAc \
    "SELECT 1 FROM pg_database WHERE datname='cade_meu_rango'" | tr -d '[:space:]')
  if [ "$database_exists" != 1 ]; then
    createdb \
      -h "$PG_SOCKET_DIR" -p "$PG_PORT" \
      -U "$PG_SUPERUSER" -O cade cade_meu_rango
  fi

  PGPASSWORD=cade_local_password psql \
    -h 127.0.0.1 -p "$PG_PORT" \
    -U cade -d cade_meu_rango \
    -v ON_ERROR_STOP=1 -c 'SELECT 1;' >/dev/null
}

stop_native_postgres() {
  if [ -f "$PG_DATA_DIR/PG_VERSION" ] &&
    pg_ctl -D "$PG_DATA_DIR" status >/dev/null 2>&1; then
    pg_ctl -D "$PG_DATA_DIR" -w -t 30 stop -m fast >/dev/null 2>&1 || true
  fi
}

install_container() {
  container=$DEFAULT_CONTAINER

  if container_works "$container"; then
    printf '%s\n' "$container" >"$CONTAINER_FILE"
    return
  fi

  say "Instalando Ubuntu 24.04 sem root..."
  if proot-distro install --help 2>&1 | grep -q -- '--name'; then
    proot-distro install --name "$container" ubuntu:24.04
  else
    say "Versão antiga do proot-distro detectada; usando o contêiner Ubuntu padrão."
    container=ubuntu
    if ! container_works "$container"; then
      proot-distro install ubuntu
    fi
  fi

  container_works "$container" ||
    fail "o Ubuntu foi baixado, mas não conseguiu iniciar."
  printf '%s\n' "$container" >"$CONTAINER_FILE"
}

guest_login() {
  container=$(container_name)
  proot-distro login \
    --bind "$APP_HOME:$GUEST_ROOT" \
    --work-dir "$GUEST_ROOT" \
    "$container" -- "$@"
}

health_ok() {
  curl -fsS --max-time 3 "$HEALTH_URL" >/dev/null 2>&1
}

wifi_ip() {
  if command -v ip >/dev/null 2>&1; then
    ip route get 1.1.1.1 2>/dev/null |
      awk '{for (i = 1; i <= NF; i++) if ($i == "src") {print $(i + 1); exit}}'
  fi
}

show_urls() {
  say "No mesmo celular: $HEALTH_URL"
  lan_ip=$(wifi_ip || true)
  if [ -n "${lan_ip:-}" ]; then
    say "Em outro aparelho da mesma rede: http://$lan_ip:3000/api/health"
    say "API_BASE_URL para outro aparelho: http://$lan_ip:3000/api"
  fi
}

start_server() {
  [ -f "$SETUP_MARKER" ] ||
    fail "a instalação ainda não terminou. Rode: bash scripts/termux.sh install"

  if health_ok; then
    say "O servidor já está rodando."
    show_urls
    return
  fi

  start_native_postgres
  command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock || true
  mkdir -p "$STATE_DIR"
  : >"$LOG_FILE"
  container=$(container_name)
  say "Iniciando PostgreSQL e API..."

  if proot-distro login --help 2>&1 | grep -q -- '--detach'; then
    proot-distro login \
      --detach \
      --bind "$APP_HOME:$GUEST_ROOT" \
      --work-dir "$GUEST_ROOT" \
      "$container" -- bash scripts/termux/guest-start.sh
    rm -f "$PID_FILE"
  else
    nohup proot-distro login \
      --bind "$APP_HOME:$GUEST_ROOT" \
      --work-dir "$GUEST_ROOT" \
      "$container" -- bash scripts/termux/guest-start.sh \
      >/dev/null 2>&1 &
    printf '%s\n' "$!" >"$PID_FILE"
  fi

  attempts=0
  while [ "$attempts" -lt 90 ]; do
    if health_ok; then
      say "Servidor pronto."
      show_urls
      return
    fi
    attempts=$((attempts + 1))
    sleep 1
  done

  say "O servidor não respondeu a tempo. Últimas linhas do log:"
  [ -f "$LOG_FILE" ] && tail -n 80 "$LOG_FILE" || true
  exit 1
}

stop_server() {
  container=$(container_name)

  if [ -s "$PID_FILE" ]; then
    pid=$(sed -n '1p' "$PID_FILE")
    case $pid in
      *[!0-9]*|'') ;;
      *) kill "$pid" >/dev/null 2>&1 || true ;;
    esac
    rm -f "$PID_FILE"
  elif [ "$container" = "$DEFAULT_CONTAINER" ] &&
    proot-distro kill --help >/dev/null 2>&1; then
    proot-distro kill "$container" >/dev/null 2>&1 || true
  else
    say "Não encontrei uma sessão exclusiva para encerrar."
  fi

  stop_native_postgres
  command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock || true
  say "Servidor encerrado."
}

show_status() {
  if native_postgres_ready; then
    say "Banco: ONLINE"
  else
    say "Banco: OFFLINE"
  fi
  if health_ok; then
    say "API: ONLINE"
    show_urls
  else
    say "API: OFFLINE"
    say "Inicie com: rango start"
  fi
}

show_logs() {
  [ -f "$LOG_FILE" ] || fail "ainda não existe log. Inicie com: rango start"
  tail -n 120 -f "$LOG_FILE"
}

doctor() {
  say "Projeto: $APP_HOME"
  say "Contêiner: $(container_name)"
  say "proot-distro: $(proot-distro --version 2>/dev/null || echo instalado)"
  say "PostgreSQL: $(postgres --version 2>/dev/null || echo não encontrado)"
  guest_login bash -lc '
    export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
    printf "Node: "; node --version
    printf "Plataforma Node: "; node -p process.platform
    printf "Caminho Node: "; command -v node
    printf "npm: "; npm --version
    test -f /opt/cade-meu-rango/backend/dist/main.js
    echo "Build da API: OK"
  '
  show_status
}

install_all() {
  require_termux
  say "Atualizando os pacotes essenciais do Termux..."
  pkg update -y
  pkg upgrade -y
  pkg install -y python proot-distro postgresql curl tar
  repair_proot_distro
  copy_project_to_private_storage
  install_container
  initialize_native_postgres
  start_native_postgres
  prepare_native_database
  say "Configurando Node, PostgreSQL, Prisma e a API dentro do Ubuntu..."
  guest_login bash scripts/termux/guest-setup.sh
  start_server
  say ""
  say "Instalação concluída. Da próxima vez, basta usar: rango start"
}

command=${1:-help}
case $command in
  install)
    install_all
    ;;
  start)
    require_termux
    start_server
    ;;
  stop)
    require_termux
    stop_server
    ;;
  restart)
    require_termux
    stop_server
    start_server
    ;;
  status)
    require_termux
    show_status
    ;;
  logs)
    require_termux
    show_logs
    ;;
  doctor)
    require_termux
    doctor
    ;;
  shell)
    require_termux
    guest_login bash
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    usage
    exit 1
    ;;
esac
