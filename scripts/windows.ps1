[CmdletBinding()]
param(
  [Parameter(Position = 0)]
  [string]$Command = "help",

  [Parameter(Position = 1, ValueFromRemainingArguments = $true)]
  [string[]]$CommandArguments
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
$ComposeFile = Join-Path $ProjectDir "compose.yaml"
$EnvFile = Join-Path $ProjectDir ".env"
$FirewallRuleName = "Cade Meu Rango - API local"

function Write-Step {
  param([string]$Message)
  Write-Host ""
  Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Utf8NoBom {
  param(
    [string]$Path,
    [string[]]$Lines
  )
  $encoding = [System.Text.UTF8Encoding]::new($false)
  [System.IO.File]::WriteAllLines($Path, $Lines, $encoding)
}

function Get-EnvValue {
  param(
    [string]$Path,
    [string]$Name
  )
  if (-not (Test-Path $Path)) {
    return $null
  }
  $prefix = "$Name="
  foreach ($line in Get-Content $Path) {
    if ($line.StartsWith($prefix)) {
      return $line.Substring($prefix.Length)
    }
  }
  return $null
}

function Set-EnvValue {
  param(
    [string]$Path,
    [string]$Name,
    [string]$Value
  )
  $lines = @()
  if (Test-Path $Path) {
    $lines = @(Get-Content $Path)
  }
  $prefix = "$Name="
  $found = $false
  $updated = foreach ($line in $lines) {
    if ($line.StartsWith($prefix)) {
      $found = $true
      "$Name=$Value"
    } else {
      $line
    }
  }
  if (-not $found) {
    $updated = @($updated) + "$Name=$Value"
  }
  Write-Utf8NoBom -Path $Path -Lines @($updated)
}

function New-HexSecret {
  param([int]$Bytes = 48)
  $buffer = New-Object byte[] $Bytes
  $generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  try {
    $generator.GetBytes($buffer)
  } finally {
    $generator.Dispose()
  }
  return (($buffer | ForEach-Object { $_.ToString("x2") }) -join "")
}

function Test-UsableIPv4 {
  param([string]$Address)
  $parsed = $null
  if (-not [System.Net.IPAddress]::TryParse($Address, [ref]$parsed)) {
    return $false
  }
  if ($parsed.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) {
    return $false
  }
  return -not (
    $Address.StartsWith("127.") -or
    $Address.StartsWith("169.254.") -or
    $Address -eq "0.0.0.0"
  )
}

function Get-ActiveIPv4Addresses {
  try {
    return @(
      Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop |
        Where-Object {
          (Test-UsableIPv4 $_.IPAddress) -and
          $_.AddressState -ne "Duplicate"
        }
    )
  } catch {
    return @()
  }
}

function Get-LanIPv4 {
  $processOverride = $env:RANGO_HOST_IP
  if (Test-UsableIPv4 $processOverride) {
    return $processOverride
  }

  $savedOverride = Get-EnvValue -Path $EnvFile -Name "RANGO_HOST_IP"
  if (Test-UsableIPv4 $savedOverride) {
    return $savedOverride
  }

  $addresses = @(Get-ActiveIPv4Addresses)

  # O Hotspot Móvel do Windows normalmente usa esta faixa e é uma ótima rede
  # de contingência quando o Wi-Fi da escola isola os dispositivos.
  $hotspot = $addresses |
    Where-Object { $_.IPAddress.StartsWith("192.168.137.") } |
    Select-Object -First 1
  if ($hotspot) {
    return $hotspot.IPAddress
  }

  try {
    $routes = @(
      Get-NetRoute -AddressFamily IPv4 -DestinationPrefix "0.0.0.0/0" -ErrorAction Stop | `
        Where-Object { $_.NextHop -ne "0.0.0.0" } | `
        Sort-Object -Property @("RouteMetric", "InterfaceMetric")
    )
    foreach ($route in $routes) {
      $candidate = $addresses |
        Where-Object { $_.InterfaceIndex -eq $route.InterfaceIndex } |
        Select-Object -First 1
      if ($candidate) {
        return $candidate.IPAddress
      }
    }
  } catch {
    # Continua para a busca sem rota padrão.
  }

  $physical = $addresses |
    Where-Object {
      $_.InterfaceAlias -notmatch "vEthernet|WSL|Docker|Loopback|VPN"
    } |
    Select-Object -First 1
  if ($physical) {
    return $physical.IPAddress
  }
  return $null
}

function Get-ApiPort {
  $value = Get-EnvValue -Path $EnvFile -Name "API_PORT"
  if ([string]::IsNullOrWhiteSpace($value)) {
    return 3000
  }
  $port = 0
  if (-not [int]::TryParse($value, [ref]$port) -or $port -lt 1 -or $port -gt 65535) {
    throw "API_PORT inválida no arquivo .env: $value"
  }
  return $port
}

function Ensure-Environment {
  $hostIp = Get-LanIPv4

  if (-not (Test-Path $EnvFile)) {
    $publicBase = "http://localhost:3000"
    if ($hostIp) {
      $publicBase = "http://${hostIp}:3000"
    }
    Write-Utf8NoBom -Path $EnvFile -Lines @(
      "POSTGRES_DB=cade_meu_rango",
      "POSTGRES_USER=cade",
      "POSTGRES_PASSWORD=$(New-HexSecret -Bytes 24)",
      "API_PORT=3000",
      "JWT_SECRET=$(New-HexSecret -Bytes 48)",
      "JWT_EXPIRES_IN=8h",
      "CORS_ORIGINS=*",
      "PUBLIC_BASE_URL=$publicBase",
      "SCHOOL_TIMEZONE=America/Sao_Paulo",
      "DEMO_PASSWORD=Rango@2026",
      "REPRESENTATIVE_PASSWORD_PREFIX=Rango"
    )
  }

  $defaults = @{
    POSTGRES_DB = "cade_meu_rango"
    POSTGRES_USER = "cade"
    POSTGRES_PASSWORD = (New-HexSecret -Bytes 24)
    API_PORT = "3000"
    JWT_EXPIRES_IN = "8h"
    CORS_ORIGINS = "*"
    SCHOOL_TIMEZONE = "America/Sao_Paulo"
    DEMO_PASSWORD = "Rango@2026"
    REPRESENTATIVE_PASSWORD_PREFIX = "Rango"
  }
  foreach ($name in $defaults.Keys) {
    if ([string]::IsNullOrWhiteSpace((Get-EnvValue -Path $EnvFile -Name $name))) {
      Set-EnvValue -Path $EnvFile -Name $name -Value $defaults[$name]
    }
  }

  $jwtSecret = Get-EnvValue -Path $EnvFile -Name "JWT_SECRET"
  if ([string]::IsNullOrWhiteSpace($jwtSecret) -or $jwtSecret -match "troque|desenvolvimento-local") {
    Set-EnvValue -Path $EnvFile -Name "JWT_SECRET" -Value (New-HexSecret -Bytes 48)
  }

  $apiPort = Get-ApiPort
  $publicBase = "http://localhost:$apiPort"
  if ($hostIp) {
    $publicBase = "http://${hostIp}:$apiPort"
  }
  Set-EnvValue -Path $EnvFile -Name "PUBLIC_BASE_URL" -Value $publicBase

  return [pscustomobject]@{
    ApiPort = $apiPort
    HostIp = $hostIp
    PublicBase = $publicBase
  }
}

function Test-DockerReady {
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    return $false
  }
  & docker info --format "{{.ServerVersion}}" *> $null
  return $LASTEXITCODE -eq 0
}

function Ensure-Docker {
  if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw "Docker não encontrado. Instale com 'winget install -e --id Docker.DockerDesktop', reinicie o Windows se ele pedir, abra o Docker Desktop e rode este comando novamente."
  }

  if (Test-DockerReady) {
    return
  }

  $desktopCandidates = @(
    (Join-Path $env:ProgramFiles "Docker\Docker\Docker Desktop.exe"),
    (Join-Path $env:LOCALAPPDATA "Docker\Docker Desktop.exe")
  )
  $desktop = $desktopCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
  if ($desktop) {
    Write-Step "Abrindo o Docker Desktop"
    Start-Process $desktop | Out-Null
    for ($attempt = 0; $attempt -lt 60; $attempt++) {
      if (Test-DockerReady) {
        return
      }
      Start-Sleep -Seconds 2
    }
  }

  throw "O Docker foi encontrado, mas o mecanismo ainda não iniciou. Abra o Docker Desktop, espere aparecer 'Engine running' e tente novamente."
}

function Invoke-Compose {
  param([string[]]$ComposeArguments)
  & docker compose --project-directory $ProjectDir --file $ComposeFile @ComposeArguments
  if ($LASTEXITCODE -ne 0) {
    throw "docker compose falhou com o código $LASTEXITCODE."
  }
}

function Test-ApiHealth {
  param([int]$Port)
  try {
    $response = Invoke-RestMethod -Uri "http://127.0.0.1:$Port/api/health" -TimeoutSec 3
    return $null -ne $response
  } catch {
    return $false
  }
}

function Wait-ApiHealth {
  param([int]$Port)
  Write-Step "Esperando a API ficar pronta"
  for ($attempt = 0; $attempt -lt 90; $attempt++) {
    if (Test-ApiHealth -Port $Port) {
      return
    }
    Start-Sleep -Seconds 2
  }
  & docker compose --project-directory $ProjectDir --file $ComposeFile logs --tail 100 api database
  throw "A API não respondeu em três minutos. As últimas linhas do log estão acima."
}

function Show-Access {
  param($EnvironmentInfo)
  Write-Host ""
  Write-Host "Cadê Meu Rango está pronto." -ForegroundColor Green
  Write-Host "Notebook: http://localhost:$($EnvironmentInfo.ApiPort)/api/health"
  if ($EnvironmentInfo.HostIp) {
    Write-Host "Celular:  http://$($EnvironmentInfo.HostIp):$($EnvironmentInfo.ApiPort)/api"
    Write-Host "API_BASE_URL=http://$($EnvironmentInfo.HostIp):$($EnvironmentInfo.ApiPort)/api"
    Write-Host "Se o celular não conectar, rode como administrador: .\rango.cmd firewall"
  } else {
    Write-Warning "Não encontrei um IPv4 de rede. Conecte o notebook à rede e use '.\rango.cmd configure IP_DO_NOTEBOOK'."
  }
}

function Start-Rango {
  param([bool]$Build)
  Ensure-Docker
  $environmentInfo = Ensure-Environment
  if ($Build) {
    Write-Step "Construindo e iniciando PostgreSQL e API"
    Invoke-Compose -ComposeArguments @("up", "-d", "--build")
  } else {
    Write-Step "Iniciando PostgreSQL e API"
    Invoke-Compose -ComposeArguments @("up", "-d")
  }
  Wait-ApiHealth -Port $environmentInfo.ApiPort
  Show-Access -EnvironmentInfo $environmentInfo
}

function Test-Administrator {
  $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
  $principal = New-Object Security.Principal.WindowsPrincipal($identity)
  return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Enable-ApiFirewall {
  if (-not (Test-Administrator)) {
    throw "Abra o PowerShell como Administrador, entre nesta pasta e rode '.\rango.cmd firewall'."
  }
  $port = Get-ApiPort
  Get-NetFirewallRule -DisplayName $FirewallRuleName -ErrorAction SilentlyContinue |
    Remove-NetFirewallRule -ErrorAction SilentlyContinue
  New-NetFirewallRule `
    -DisplayName $FirewallRuleName `
    -Direction Inbound `
    -Action Allow `
    -Protocol TCP `
    -LocalPort $port `
    -Profile Any `
    -RemoteAddress LocalSubnet | Out-Null
  Write-Host "Porta $port liberada somente para aparelhos da rede local." -ForegroundColor Green
}

function Disable-ApiFirewall {
  if (-not (Test-Administrator)) {
    throw "Abra o PowerShell como Administrador, entre nesta pasta e rode '.\rango.cmd firewall-remove'."
  }
  Get-NetFirewallRule -DisplayName $FirewallRuleName -ErrorAction SilentlyContinue |
    Remove-NetFirewallRule -ErrorAction SilentlyContinue
  Write-Host "Regra de firewall removida." -ForegroundColor Green
}

function Get-AdbExecutable {
  $commandInfo = Get-Command adb -ErrorAction SilentlyContinue
  if ($commandInfo) {
    return $commandInfo.Source
  }
  $candidate = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
  if (Test-Path $candidate) {
    return $candidate
  }
  return $null
}

function Enable-AdbReverse {
  $adb = Get-AdbExecutable
  if (-not $adb) {
    throw "ADB não encontrado. Instale o Android SDK Platform-Tools ou o Android Studio."
  }
  $port = Get-ApiPort
  $deviceLines = @(& $adb devices | Where-Object { $_ -match "\sdevice$" })
  if ($deviceLines.Count -eq 0) {
    throw "Nenhum Android autorizado no ADB. Conecte-o por USB, ative a depuração e aceite a autorização no celular."
  }
  if ($deviceLines.Count -gt 1 -and [string]::IsNullOrWhiteSpace($env:ANDROID_SERIAL)) {
    throw "Há mais de um Android no ADB. Defina ANDROID_SERIAL antes de executar este comando."
  }
  & $adb reverse "tcp:$port" "tcp:$port"
  if ($LASTEXITCODE -ne 0) {
    throw "Não foi possível criar o encaminhamento ADB."
  }
  Write-Host "USB pronto: o celular alcança a API em http://127.0.0.1:$port/api" -ForegroundColor Green
  Write-Host "Use o APK gerado com '.\rango.cmd build-apk usb'."
}

function Build-Apk {
  param([string]$Mode)
  if ([string]::IsNullOrWhiteSpace($Mode)) {
    $Mode = "lan"
  }
  $Mode = $Mode.ToLowerInvariant()
  if ($Mode -notin @("lan", "usb")) {
    throw "Modo inválido. Use '.\rango.cmd build-apk lan' ou '.\rango.cmd build-apk usb'."
  }
  if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw "Flutter não encontrado. Instale o Flutter/Android Studio e adicione 'flutter' ao PATH. O backend pode rodar sem Flutter."
  }

  $environmentInfo = Ensure-Environment
  if ($Mode -eq "usb") {
    $apiBase = "http://127.0.0.1:$($environmentInfo.ApiPort)/api"
  } else {
    if (-not $environmentInfo.HostIp) {
      throw "Não encontrei o IP do notebook. Use '.\rango.cmd configure IP_DO_NOTEBOOK' e tente novamente."
    }
    $apiBase = "http://$($environmentInfo.HostIp):$($environmentInfo.ApiPort)/api"
  }

  Write-Step "Preparando o projeto Flutter"
  & (Join-Path $PSScriptRoot "bootstrap-mobile.ps1")
  if ($LASTEXITCODE -ne 0) {
    throw "A preparação do Flutter falhou."
  }

  Write-Step "Gerando APK para o modo $Mode"
  Push-Location (Join-Path $ProjectDir "mobile")
  try {
    & flutter build apk --release "--dart-define=API_BASE_URL=$apiBase"
    if ($LASTEXITCODE -ne 0) {
      throw "A compilação do APK falhou."
    }
  } finally {
    Pop-Location
  }

  $sourceApk = Join-Path $ProjectDir "mobile\build\app\outputs\flutter-apk\app-release.apk"
  $destinationApk = Join-Path $ProjectDir "cade-meu-rango-$Mode.apk"
  Copy-Item $sourceApk $destinationApk -Force
  Write-Host "APK pronto: $destinationApk" -ForegroundColor Green
  Write-Host "API configurada no app: $apiBase"
  if ($Mode -eq "usb") {
    Write-Host "Antes de abrir o app, rode '.\rango.cmd usb' com o celular conectado."
  }
}

function Publish-Apk {
  param(
    [string]$VersionName,
    [int]$VersionCode,
    [string]$Mode
  )
  if ([string]::IsNullOrWhiteSpace($VersionName) -or $VersionCode -lt 1) {
    throw "Use '.\rango.cmd publish-apk VERSAO CODIGO lan'. Exemplo: '.\rango.cmd publish-apk 1.1.0 2 lan'."
  }
  if ([string]::IsNullOrWhiteSpace($Mode)) {
    $Mode = "lan"
  }
  $Mode = $Mode.ToLowerInvariant()
  if ($Mode -notin @("lan", "usb")) {
    throw "O modo precisa ser 'lan' ou 'usb'."
  }

  $environmentInfo = Ensure-Environment
  if (-not (Test-ApiHealth -Port $environmentInfo.ApiPort)) {
    throw "A API está offline. Rode '.\rango.cmd start' antes de publicar a atualização."
  }
  if ($Mode -eq "usb") {
    $publicBase = "http://127.0.0.1:$($environmentInfo.ApiPort)"
  } else {
    if (-not $environmentInfo.HostIp) {
      throw "Não encontrei o IP do notebook. Configure-o antes de publicar."
    }
    $publicBase = "http://$($environmentInfo.HostIp):$($environmentInfo.ApiPort)"
  }
  $apiBase = "$publicBase/api"

  & (Join-Path $PSScriptRoot "build-and-publish-apk.ps1") `
    -VersionName $VersionName `
    -VersionCode $VersionCode `
    -ApiBase $apiBase `
    -PublicBase $publicBase
}

function Show-Doctor {
  Ensure-Docker
  $environmentInfo = Ensure-Environment
  Write-Step "Diagnóstico"
  Write-Host "Projeto: $ProjectDir"
  Write-Host "Docker: $(& docker --version)"
  Write-Host "Compose: $(& docker compose version)"
  Write-Host "IP escolhido: $($environmentInfo.HostIp)"
  Write-Host "Porta da API: $($environmentInfo.ApiPort)"
  Write-Host "PUBLIC_BASE_URL: $($environmentInfo.PublicBase)"
  Write-Host "IPv4 ativos:"
  Get-ActiveIPv4Addresses |
    Select-Object -Property @("InterfaceAlias", "IPAddress") |
    Format-Table -AutoSize
  & docker compose --project-directory $ProjectDir --file $ComposeFile config --quiet
  if ($LASTEXITCODE -eq 0) {
    Write-Host "Compose: OK" -ForegroundColor Green
  }
  Invoke-Compose -ComposeArguments @("ps")
  if (Test-ApiHealth -Port $environmentInfo.ApiPort) {
    Write-Host "API: ONLINE" -ForegroundColor Green
  } else {
    Write-Host "API: OFFLINE" -ForegroundColor Yellow
  }
}

function Show-Help {
  Write-Host @"
Cadê Meu Rango no Windows

  .\rango.cmd install              primeira instalação e build
  .\rango.cmd start                inicia banco e API
  .\rango.cmd status               mostra contêineres, IP e saúde
  .\rango.cmd logs                 acompanha os logs
  .\rango.cmd restart              recria os serviços
  .\rango.cmd stop                 para os serviços sem apagar dados
  .\rango.cmd doctor               verifica Docker, rede e configuração
  .\rango.cmd configure IP         fixa o IPv4 usado pelo celular
  .\rango.cmd configure auto       volta à detecção automática
  .\rango.cmd firewall             libera a API na rede local (Administrador)
  .\rango.cmd firewall-remove      remove a regra criada acima
  .\rango.cmd usb                  encaminha a API para o Android via ADB
  .\rango.cmd build-apk lan        gera APK para a mesma rede Wi-Fi
  .\rango.cmd build-apk usb        gera APK de contingência por USB
  .\rango.cmd publish-apk V C lan  compila e publica uma atualização
  .\rango.cmd reset-demo           apaga apenas o banco e recria o seed
"@
}

try {
  switch ($Command.ToLowerInvariant()) {
    "install" {
      Start-Rango -Build $true
    }
    "start" {
      Start-Rango -Build $false
    }
    "restart" {
      Ensure-Docker
      $environmentInfo = Ensure-Environment
      Write-Step "Recriando PostgreSQL e API"
      Invoke-Compose -ComposeArguments @("up", "-d", "--force-recreate")
      Wait-ApiHealth -Port $environmentInfo.ApiPort
      Show-Access -EnvironmentInfo $environmentInfo
    }
    "stop" {
      Ensure-Docker
      Invoke-Compose -ComposeArguments @("stop")
      Write-Host "Servidor parado. Os dados foram preservados." -ForegroundColor Green
    }
    "status" {
      Ensure-Docker
      $environmentInfo = Ensure-Environment
      Invoke-Compose -ComposeArguments @("ps")
      if (Test-ApiHealth -Port $environmentInfo.ApiPort) {
        Write-Host "API: ONLINE" -ForegroundColor Green
        Show-Access -EnvironmentInfo $environmentInfo
      } else {
        Write-Host "API: OFFLINE" -ForegroundColor Yellow
      }
    }
    "logs" {
      Ensure-Docker
      & docker compose --project-directory $ProjectDir --file $ComposeFile logs --follow --tail 150 api database
    }
    "doctor" {
      Show-Doctor
    }
    "configure" {
      if ($CommandArguments.Count -lt 1) {
        throw "Informe um IPv4 ou 'auto'. Exemplo: .\rango.cmd configure 192.168.1.20"
      }
      $requested = $CommandArguments[0]
      if ($requested.ToLowerInvariant() -eq "auto") {
        Set-EnvValue -Path $EnvFile -Name "RANGO_HOST_IP" -Value ""
      } elseif (Test-UsableIPv4 $requested) {
        Set-EnvValue -Path $EnvFile -Name "RANGO_HOST_IP" -Value $requested
      } else {
        throw "IPv4 inválido: $requested"
      }
      $environmentInfo = Ensure-Environment
      Show-Access -EnvironmentInfo $environmentInfo
      Write-Host "Rode '.\rango.cmd restart' se a API já estava aberta."
    }
    "firewall" {
      Enable-ApiFirewall
    }
    "firewall-remove" {
      Disable-ApiFirewall
    }
    "usb" {
      Enable-AdbReverse
    }
    "build-apk" {
      $mode = "lan"
      if ($CommandArguments.Count -gt 0) {
        $mode = $CommandArguments[0]
      }
      Build-Apk -Mode $mode
    }
    "publish-apk" {
      if ($CommandArguments.Count -lt 2) {
        throw "Use '.\rango.cmd publish-apk VERSAO CODIGO lan'. Exemplo: '.\rango.cmd publish-apk 1.1.0 2 lan'."
      }
      $versionCode = 0
      if (-not [int]::TryParse($CommandArguments[1], [ref]$versionCode)) {
        throw "Código de versão inválido: $($CommandArguments[1])"
      }
      $mode = "lan"
      if ($CommandArguments.Count -gt 2) {
        $mode = $CommandArguments[2]
      }
      Publish-Apk -VersionName $CommandArguments[0] -VersionCode $versionCode -Mode $mode
    }
    "reset-demo" {
      Ensure-Docker
      $confirmation = Read-Host "Isso apagará o banco local e recriará os dados de demonstração. Digite APAGAR para continuar"
      if ($confirmation -ne "APAGAR") {
        Write-Host "Cancelado."
        exit 0
      }
      Invoke-Compose -ComposeArguments @("down", "--volumes", "--remove-orphans")
      Start-Rango -Build $false
    }
    "help" {
      Show-Help
    }
    default {
      Show-Help
      throw "Comando desconhecido: $Command"
    }
  }
} catch {
  Write-Host ""
  Write-Host "Erro: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
