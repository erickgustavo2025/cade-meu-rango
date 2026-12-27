param(
  [Parameter(Mandatory = $true)][string]$VersionName,
  [Parameter(Mandatory = $true)][int]$VersionCode,
  [Parameter(Mandatory = $true)][string]$ApiBase,
  [string]$PublicBase
)

$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
if (-not $PublicBase) {
  $PublicBase = $ApiBase -replace '/api/?$', ''
}
$ApiBase = $ApiBase.TrimEnd('/')
$PublicBase = $PublicBase.TrimEnd('/')

& (Join-Path $PSScriptRoot "bootstrap-mobile.ps1")
Push-Location (Join-Path $ProjectDir "mobile")
try {
  $flutterArguments = @(
    "build",
    "apk",
    "--release",
    "--build-name=$VersionName",
    "--build-number=$VersionCode",
    "--dart-define=API_BASE_URL=$ApiBase"
  )
  & flutter @flutterArguments
  if ($LASTEXITCODE -ne 0) {
    throw "A compilação do APK falhou."
  }
} finally {
  Pop-Location
}

$sourceApk = Join-Path $ProjectDir "mobile\build\app\outputs\flutter-apk\app-release.apk"
$safeVersion = $VersionName -replace '[^A-Za-z0-9._-]', '-'
$fileName = "cade-meu-rango-$safeVersion.apk"
$destinationDirectory = Join-Path $ProjectDir "backend\uploads\apks"
$destinationApk = Join-Path $destinationDirectory $fileName
New-Item -ItemType Directory -Path $destinationDirectory -Force | Out-Null
Copy-Item $sourceApk $destinationApk -Force

$sha256 = (Get-FileHash -Path $destinationApk -Algorithm SHA256).Hash.ToLowerInvariant()
$managerUser = $env:RANGO_MANAGER_USER
if ([string]::IsNullOrWhiteSpace($managerUser)) {
  $managerUser = "gestor"
}
$managerPassword = $env:RANGO_MANAGER_PASSWORD
if ([string]::IsNullOrWhiteSpace($managerPassword)) {
  throw "Defina RANGO_MANAGER_PASSWORD com a senha da gestão."
}

$loginBody = @{
  enrollment = $managerUser
  password = $managerPassword
} | ConvertTo-Json
$login = Invoke-RestMethod `
  -Uri "$ApiBase/auth/login" `
  -Method Post `
  -ContentType "application/json" `
  -Body $loginBody

$minimumVersion = 1
if (-not [string]::IsNullOrWhiteSpace($env:RANGO_MIN_VERSION)) {
  if (-not [int]::TryParse($env:RANGO_MIN_VERSION, [ref]$minimumVersion)) {
    throw "RANGO_MIN_VERSION precisa ser um número inteiro."
  }
}
$releaseNotes = $env:RANGO_RELEASE_NOTES
if ([string]::IsNullOrWhiteSpace($releaseNotes)) {
  $releaseNotes = "Atualização $VersionName"
}

$releaseBody = @{
  platform = "ANDROID"
  versionCode = $VersionCode
  versionName = $VersionName
  minimumSupportedVersion = $minimumVersion
  downloadUrl = "$PublicBase/uploads/apks/$fileName"
  sha256 = $sha256
  releaseNotes = $releaseNotes
} | ConvertTo-Json

Invoke-RestMethod `
  -Uri "$ApiBase/app-releases" `
  -Method Post `
  -ContentType "application/json" `
  -Headers @{ Authorization = "Bearer $($login.accessToken)" } `
  -Body $releaseBody | Out-Null

Write-Host "APK publicado: $PublicBase/uploads/apks/$fileName" -ForegroundColor Green
Write-Host "SHA-256: $sha256"
