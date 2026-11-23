#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
COMPOSE_FILE="$PROJECT_DIR/compose.yaml"
ENV_FILE="$PROJECT_DIR/.env"
COMMAND="${1:-help}"
if [[ "$#" -gt 0 ]]; then
  shift
fi

step() {
  echo
  echo "==> $1"
}

fail() {
  echo "Erro: $1" >&2
  exit 1
}

env_value() {
  local key="$1"
  [[ -f "$ENV_FILE" ]] || return 0
  awk -F= -v key="$key" '
    $1 == key {
      value = substr($0, length(key) + 2)
      sub(/\r$/, "", value)
      print value
      exit
    }
  ' "$ENV_FILE"
}

set_env_value() {
  local key="$1" value="$2" temporary
  temporary="$(mktemp "$PROJECT_DIR/.env.tmp.XXXXXX")"
  awk -v key="$key" -v value="$value" '
    BEGIN { updated = 0 }
    $0 ~ "^" key "=" {
      if (!updated) print key "=" value
      updated = 1
      next
    }
    { print }
    END {
      if (!updated) print key "=" value
    }
  ' "$ENV_FILE" > "$temporary"
  chmod 600 "$temporary"
  mv "$temporary" "$ENV_FILE"
}

ensure_env() {
  if [[ ! -f "$ENV_FILE" ]]; then
    cp "$PROJECT_DIR/.env.example" "$ENV_FILE"
    echo ".env criado. Revise as senhas antes de usar fora da demonstração."
  fi
}

api_port() {
  local value
  value="$(env_value API_PORT)"
  echo "${value:-3000}"
}

detect_host_ip() {
  local saved candidate
  saved="${RANGO_HOST_IP:-$(env_value RANGO_HOST_IP)}"
  if [[ -n "$saved" ]]; then
    echo "$saved"
    return 0
  fi

  if command -v powershell.exe >/dev/null 2>&1; then
    candidate="$(powershell.exe -NoLogo -NoProfile -NonInteractive -OutputFormat Text -Command '$network = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway -ne $null -and $_.NetAdapter.Status -eq "Up" } | Select-Object -First 1; if ($network) { $network.IPv4Address.IPAddress }' 2>/dev/null | tr -d '\r' | grep -Eo '([0-9]{1,3}\.){3}[0-9]{1,3}' | head -n 1 || true)"
    if [[ -n "$candidate" ]]; then
      echo "$candidate"
      return 0
    fi
  fi

  # Dentro do WSL, o endereço da rota padrão é interno e não serve para o
  # celular. Se o PowerShell falhar, pedimos o IP explicitamente.
  if [[ -r /proc/version ]] && grep -qi microsoft /proc/version; then
    return 0
  fi

  if command -v ip >/dev/null 2>&1; then
    ip -4 route get 1.1.1.1 2>/dev/null |
      awk '{ for (index = 1; index <= NF; index += 1) if ($index == "src") { print $(index + 1); exit } }'
  fi
}

is_wsl() {
  [[ -r /proc/version ]] && grep -qi microsoft /proc/version
}

wsl_network_mode() {
  local host_ip
  is_wsl || {
    echo "not-wsl"
    return 0
  }
  host_ip="$(detect_host_ip)"
  if [[ -n "$host_ip" ]] &&
    ip -4 -o addr show scope global 2>/dev/null |
      awk '{split($4, address, "/"); print address[1]}' |
      grep -Fxq "$host_ip"; then
    echo "mirrored"
  else
    echo "nat"
  fi
}

sync_public_base_url() {
  local host_ip port desired current
  is_wsl || return 0
  host_ip="$(detect_host_ip)"
  [[ -n "$host_ip" ]] || return 0
  port="$(api_port)"
  desired="http://$host_ip:$port"
  current="$(env_value PUBLIC_BASE_URL)"
  [[ "$current" == "$desired" ]] && return 0
  set_env_value "PUBLIC_BASE_URL" "$desired"
  echo "PUBLIC_BASE_URL atualizado para $desired"
}

ensure_docker() {
  command -v docker >/dev/null 2>&1 || fail "Docker não encontrado."
  docker info >/dev/null 2>&1 || fail "O serviço do Docker não está rodando."
}

compose() {
  docker compose --project-directory "$PROJECT_DIR" --file "$COMPOSE_FILE" "$@"
}

wait_health() {
  local port attempt container_id state
  command -v curl >/dev/null 2>&1 || fail "curl não encontrado. Instale com: sudo apt install curl"
  port="$(api_port)"
  step "Esperando a API responder"
  for ((attempt = 1; attempt <= 60; attempt += 1)); do
    if curl --silent --fail "http://127.0.0.1:$port/api/health" >/dev/null 2>&1; then
      echo "API online: http://localhost:$port/api/health"
      return 0
    fi

    container_id="$(compose ps --quiet api 2>/dev/null || true)"
    if [[ -n "$container_id" ]]; then
      state="$(docker inspect --format '{{.State.Status}}' "$container_id" 2>/dev/null || true)"
      if [[ "$state" == "restarting" || "$state" == "exited" || "$state" == "dead" ]]; then
        echo "A API caiu durante a inicialização (estado: $state)."
        compose logs --tail 100 api
        fail "Corrija o erro acima antes de tentar novamente."
      fi
    fi

    if ((attempt % 5 == 0)); then
      echo "Ainda esperando... $((attempt * 2))s"
    fi
    sleep 2
  done
  compose logs --tail 100 api database
  fail "A API não respondeu em dois minutos."
}

show_access() {
  local port host_ip mode
  port="$(api_port)"
  host_ip="$(detect_host_ip)"
  echo "Notebook: http://localhost:$port/api/health"
  if [[ -n "$host_ip" ]]; then
    echo "Celular:  http://$host_ip:$port/api"
    if is_wsl; then
      mode="$(wsl_network_mode)"
      if [[ "$mode" == "mirrored" ]]; then
        echo "WSL: rede espelhada; firewall verificado automaticamente no start"
      else
        echo "WSL: portproxy verificado automaticamente no start"
      fi
    fi
  else
    echo "IP da rede não detectado. Use: RANGO_HOST_IP=192.168.x.x ./rango.sh build-apk lan"
  fi
}

configure_wsl_forward() {
  local port host_ip wsl_ip script_path mode
  is_wsl || fail "Este comando é exclusivo do WSL."
  command -v powershell.exe >/dev/null 2>&1 \
    || fail "PowerShell do Windows não encontrado pelo WSL."
  command -v wslpath >/dev/null 2>&1 || fail "wslpath não encontrado."
  port="$(api_port)"
  host_ip="$(detect_host_ip)"
  [[ -n "$host_ip" ]] || fail "Não encontrei o IPv4 do Windows."
  wsl_ip="$(ip -4 -o addr show dev eth0 | awk '{split($4, address, "/"); print address[1]; exit}')"
  [[ -n "$wsl_ip" ]] || fail "Não encontrei o IPv4 interno do WSL."
  mode="$(wsl_network_mode)"
  script_path="$(wslpath -w "$PROJECT_DIR/scripts/wsl-forward.ps1")"
  if [[ "$mode" == "mirrored" ]]; then
    step "Liberando a porta $port no firewall do WSL espelhado"
  else
    step "Encaminhando a porta $port do Windows para o WSL"
  fi
  echo "O Windows poderá pedir confirmação de administrador."
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$script_path" \
    -Port "$port" -WindowsIp "$host_ip" -WslIp "$wsl_ip" -Mode "$mode"
}

refresh_wsl_forward_if_needed() {
  local port host_ip wsl_ip current mode
  is_wsl || return 0
  command -v powershell.exe >/dev/null 2>&1 || return 0

  port="$(api_port)"
  host_ip="$(detect_host_ip)"
  wsl_ip="$(ip -4 -o addr show dev eth0 2>/dev/null | awk '{split($4, address, "/"); print address[1]; exit}')"
  [[ -n "$host_ip" && -n "$wsl_ip" ]] || return 0
  mode="$(wsl_network_mode)"
  if [[ "$mode" == "mirrored" ]]; then
    current="$(
      powershell.exe -NoProfile -NonInteractive -Command \
        "\$rule = Get-NetFirewallHyperVRule -Name 'CadeMeuRangoAPI$port' -ErrorAction SilentlyContinue; if (\$rule) { 'yes' }" \
        2>/dev/null | tr -d '\r' | tail -n 1 || true
    )"
  else
    current="$(
      powershell.exe -NoProfile -NonInteractive -Command \
        'netsh interface portproxy show v4tov4' 2>/dev/null |
        tr -d '\r' |
        awk -v port="$port" -v host="$host_ip" -v target="$wsl_ip" \
          '($1 == "0.0.0.0" || $1 == host) && $2 == port && $3 == target && $4 == port { print "yes"; exit }' \
        || true
    )"
  fi
  [[ "$current" == "yes" ]] && return 0

  if [[ "$mode" == "mirrored" ]]; then
    echo "A regra de entrada do WSL espelhado está ausente."
  else
    echo "O encaminhamento da rede está ausente ou aponta para um IP antigo."
  fi
  if ! configure_wsl_forward; then
    echo "Aviso: não foi possível atualizar a porta. A API local continua online." >&2
    echo "Tente novamente depois com: ./rango.sh forward" >&2
  fi
}

build_apk() {
  local mode="${1:-lan}" explicit_url="${2:-}" port host_ip api_base output
  [[ "$mode" == "lan" || "$mode" == "usb" ]] || fail "Use build-apk lan ou build-apk usb."
  command -v flutter >/dev/null 2>&1 || fail "Flutter não encontrado no PATH."
  ensure_env
  sync_public_base_url
  port="$(api_port)"

  if [[ -n "$explicit_url" ]]; then
    api_base="${explicit_url%/}"
  elif [[ "$mode" == "usb" ]]; then
    api_base="http://127.0.0.1:$port/api"
  else
    host_ip="$(detect_host_ip)"
    [[ -n "$host_ip" ]] || fail "Não encontrei o IP do Windows. Defina RANGO_HOST_IP e tente novamente."
    api_base="http://$host_ip:$port/api"
  fi

  step "Preparando o Flutter"
  "$PROJECT_DIR/scripts/bootstrap-mobile.sh"
  step "Validando o aplicativo"
  (
    cd "$PROJECT_DIR/mobile"
    flutter analyze --no-fatal-infos --no-fatal-warnings
  )
  step "Gerando APK $mode com API $api_base"
  (
    cd "$PROJECT_DIR/mobile"
    flutter build apk --release --dart-define="API_BASE_URL=$api_base"
  )
  output="$PROJECT_DIR/cade-meu-rango-$mode.apk"
  cp "$PROJECT_DIR/mobile/build/app/outputs/flutter-apk/app-release.apk" "$output"
  echo "APK pronto: $output"
  if [[ "$mode" == "usb" ]]; then
    echo "Antes de abrir o app, rode: ./rango.sh usb"
  fi
}

enable_usb() {
  local port adb_command
  port="$(api_port)"
  if command -v adb >/dev/null 2>&1; then
    adb_command="$(command -v adb)"
  elif [[ -x "/mnt/c/Users/Erick/AppData/Local/Android/Sdk/platform-tools/adb.exe" ]]; then
    adb_command="/mnt/c/Users/Erick/AppData/Local/Android/Sdk/platform-tools/adb.exe"
  else
    fail "ADB não encontrado."
  fi
  "$adb_command" reverse "tcp:$port" "tcp:$port"
  echo "USB pronto: http://127.0.0.1:$port/api"
}

show_help() {
  cat <<'HELP'
Cadê Meu Rango no Ubuntu/WSL

  ./rango.sh start                 inicia banco e API sem rebuild
  ./rango.sh stop                  para os serviços sem apagar dados
  ./rango.sh restart               reinicia os contêineres atuais
  ./rango.sh rebuild-api           recompila e inicia banco/API
  ./rango.sh status                mostra contêineres, saúde e endereços
  ./rango.sh logs                  acompanha logs da API e PostgreSQL
  ./rango.sh doctor                verifica Docker, Flutter, Compose e rede
  ./rango.sh build-apk lan         gera APK para a rede Wi-Fi
  ./rango.sh build-apk usb         gera APK para ADB reverse
  ./rango.sh build-apk lan URL     gera APK usando uma API explícita
  ./rango.sh usb                   configura ADB reverse
  ./rango.sh forward               repara automaticamente a rede WSL
  ./rango.sh publish-apk V C lan   compila e publica uma atualização
  ./rango.sh update [ZIP]          atualiza arquivos sem iniciar Docker
HELP
}

case "$COMMAND" in
  start)
    ensure_env
    sync_public_base_url
    ensure_docker
    step "Iniciando PostgreSQL e API"
    compose up -d
    wait_health
    refresh_wsl_forward_if_needed
    show_access
    ;;
  stop)
    ensure_docker
    compose stop
    echo "Serviços parados. Banco e uploads foram preservados."
    ;;
  restart)
    ensure_env
    sync_public_base_url
    ensure_docker
    step "Recriando PostgreSQL e API sem recompilar"
    compose up -d --force-recreate
    wait_health
    refresh_wsl_forward_if_needed
    show_access
    ;;
  rebuild-api|rebuild)
    ensure_env
    sync_public_base_url
    ensure_docker
    step "Recompilando PostgreSQL e API"
    compose up -d --build
    wait_health
    refresh_wsl_forward_if_needed
    show_access
    ;;
  status)
    ensure_docker
    compose ps
    if curl --silent --fail "http://127.0.0.1:$(api_port)/api/health" >/dev/null 2>&1; then
      echo "API: ONLINE"
    else
      echo "API: OFFLINE"
    fi
    show_access
    ;;
  logs)
    ensure_docker
    compose logs --follow --tail 150 api database
    ;;
  doctor)
    ensure_docker
    step "Diagnóstico"
    echo "Projeto: $PROJECT_DIR"
    docker --version
    docker compose version
    compose config --quiet
    if command -v flutter >/dev/null 2>&1; then
      flutter --version | sed -n '1,3p'
    else
      echo "Flutter: não encontrado"
    fi
    show_access
    compose ps
    ;;
  build-apk)
    build_apk "${1:-lan}" "${2:-}"
    ;;
  usb)
    enable_usb
    ;;
  forward|wsl-forward)
    configure_wsl_forward
    ;;
  publish-apk)
    [[ "$#" -ge 2 ]] || fail "Use publish-apk VERSAO CODIGO lan."
    ensure_env
    mode="${3:-lan}"
    port="$(api_port)"
    if [[ "$mode" == "usb" ]]; then
      public_base="http://127.0.0.1:$port"
    else
      host_ip="$(detect_host_ip)"
      [[ -n "$host_ip" ]] || fail "Não encontrei o IP do Windows."
      public_base="http://$host_ip:$port"
    fi
    "$PROJECT_DIR/scripts/build-and-publish-apk.sh" "$1" "$2" "$public_base/api" "$public_base"
    ;;
  update)
    bash "$PROJECT_DIR/scripts/update-from-windows-downloads.sh" "${1:-}" "$PROJECT_DIR"
    ;;
  help|-h|--help)
    show_help
    ;;
  *)
    show_help
    fail "Comando desconhecido: $COMMAND"
    ;;
esac
