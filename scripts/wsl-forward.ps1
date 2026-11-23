param(
  [Parameter(Mandatory = $true)][int]$Port,
  [Parameter(Mandatory = $true)][string]$WindowsIp,
  [Parameter(Mandatory = $true)][string]$WslIp,
  [Parameter(Mandatory = $true)]
  [ValidateSet("nat", "mirrored")]
  [string]$Mode
)

$ErrorActionPreference = "Stop"
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
$isAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isAdmin) {
  $arguments = @(
    "-NoProfile",
    "-ExecutionPolicy", "Bypass",
    "-File", ('"' + $PSCommandPath + '"'),
    "-Port", $Port,
    "-WindowsIp", $WindowsIp,
    "-WslIp", $WslIp,
    "-Mode", $Mode
  ) -join " "
  $process = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList $arguments
  exit $process.ExitCode
}

& netsh interface portproxy delete v4tov4 listenaddress=0.0.0.0 listenport=$Port 2>$null | Out-Null
& netsh interface portproxy delete v4tov4 listenaddress=$WindowsIp listenport=$Port 2>$null | Out-Null

$ruleName = "Cadê Meu Rango API $Port"
$windowsRuleName = "CadeMeuRangoAPI${Port}Windows"
$hyperVRuleName = "CadeMeuRangoAPI$Port"
Remove-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue
Remove-NetFirewallRule -Name $windowsRuleName -ErrorAction SilentlyContinue
New-NetFirewallRule `
  -Name $windowsRuleName `
  -DisplayName $ruleName `
  -Direction Inbound `
  -Action Allow `
  -Protocol TCP `
  -LocalPort $Port `
  -RemoteAddress LocalSubnet `
  -Profile Any | Out-Null

if (Get-Command Remove-NetFirewallHyperVRule -ErrorAction SilentlyContinue) {
  Remove-NetFirewallHyperVRule -Name $hyperVRuleName -ErrorAction SilentlyContinue
}

if ($Mode -eq "mirrored") {
  if (-not (Get-Command New-NetFirewallHyperVRule -ErrorAction SilentlyContinue)) {
    throw "O Windows não oferece o firewall Hyper-V necessário ao modo espelhado do WSL. Atualize o Windows/WSL ou use networkingMode=nat."
  }

  New-NetFirewallHyperVRule `
    -Name $hyperVRuleName `
    -DisplayName "$ruleName - WSL" `
    -Direction Inbound `
    -VMCreatorId "{40E0AC32-46A5-438A-A0B2-2B479E8F2E90}" `
    -Protocol TCP `
    -LocalPorts $Port | Out-Null
} else {
  Set-Service iphlpsvc -StartupType Automatic
  Start-Service iphlpsvc
  & netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=$Port connectaddress=$WslIp connectport=$Port | Out-Null
  if ($LASTEXITCODE -ne 0) {
    throw "O Windows não conseguiu criar o portproxy para a porta $Port."
  }
}

Write-Host ""
if ($Mode -eq "mirrored") {
  Write-Host "Firewall do WSL espelhado configurado com sucesso." -ForegroundColor Green
} else {
  Write-Host "Encaminhamento NAT atualizado com sucesso." -ForegroundColor Green
  Write-Host "Windows ${WindowsIp}:${Port} -> WSL ${WslIp}:${Port}"
}
Write-Host "Celular: http://${WindowsIp}:${Port}/api/health"
