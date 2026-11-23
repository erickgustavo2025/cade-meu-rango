$ErrorActionPreference = "Stop"
$ProjectDir = Split-Path -Parent $PSScriptRoot
$MobileDir = Join-Path $ProjectDir "mobile"
$AndroidDir = Join-Path $MobileDir "android"

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  throw "Flutter não encontrado. Instale o Flutter e adicione-o ao PATH."
}

$Gradlew = Join-Path $AndroidDir "gradlew.bat"
$LegacySettings = Join-Path $AndroidDir "settings.gradle"
$ModernSettings = Join-Path $AndroidDir "settings.gradle.kts"
$NeedsWrapperRefresh = (-not (Test-Path $Gradlew)) -or (Test-Path $LegacySettings) -or (-not (Test-Path $ModernSettings))
$AppGradle = Join-Path $AndroidDir "app\build.gradle.kts"
if ((Test-Path $AppGradle) -and (Select-String -Path $AppGradle -SimpleMatch "maxOf(flutter.compileSdkVersion, 37)" -Quiet)) {
  Write-Host "Removendo a configuração experimental da API 37."
  $NeedsWrapperRefresh = $true
}

if ($NeedsWrapperRefresh) {
  $TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("cademeurango-" + [System.Guid]::NewGuid())
  New-Item -ItemType Directory -Path $TempDir | Out-Null
  try {
    $Manifest = Join-Path $AndroidDir "app\src\main\AndroidManifest.xml"
    $ManifestBackup = Join-Path $TempDir "AndroidManifest.xml"
    if (Test-Path $Manifest) {
      Copy-Item $Manifest $ManifestBackup
    }

    $GeneratedProject = Join-Path $TempDir "cademeurango"
    $flutterCreateArguments = @(
      "create",
      "--platforms=android",
      "--org=com.escola",
      "--project-name=cademeurango",
      $GeneratedProject
    )
    & flutter @flutterCreateArguments
    if ($LASTEXITCODE -ne 0) {
      throw "Não foi possível criar o wrapper Android."
    }

    # Flutter moderno usa arquivos Gradle Kotlin (.kts). Substituir todo o
    # wrapper evita que settings.gradle legado tenha prioridade sobre eles.
    if (Test-Path $AndroidDir) {
      Remove-Item $AndroidDir -Recurse -Force
    }
    Copy-Item (Join-Path $GeneratedProject "android") $AndroidDir -Recurse -Force

    if (Test-Path $ManifestBackup) {
      $Manifest = Join-Path $AndroidDir "app\src\main\AndroidManifest.xml"
      Copy-Item $ManifestBackup $Manifest -Force
    }
  } finally {
    if (Test-Path $TempDir) {
      Remove-Item $TempDir -Recurse -Force
    }
  }
}

$GradleProperties = Join-Path $AndroidDir "gradle.properties"
$GradleText = if (Test-Path $GradleProperties) {
  Get-Content $GradleProperties -Raw
} else {
  ""
}
if ($GradleText -match "(?m)^org\.gradle\.jvmargs=") {
  $GradleText = $GradleText -replace "(?m)^org\.gradle\.jvmargs=.*$", "org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:+HeapDumpOnOutOfMemoryError"
} else {
  $GradleText += "`norg.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:+HeapDumpOnOutOfMemoryError"
}
if ($GradleText -notmatch "(?m)^org\.gradle\.workers\.max=") {
  $GradleText += "`norg.gradle.workers.max=2"
}
if ($GradleText -notmatch "(?m)^kotlin\.daemon\.jvmargs=") {
  $GradleText += "`nkotlin.daemon.jvmargs=-Xmx512m"
}
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText(
  $GradleProperties,
  ($GradleText.Trim() + "`n"),
  $Utf8NoBom
)

Push-Location $MobileDir
try {
  & flutter pub get
  if ($LASTEXITCODE -ne 0) {
    throw "flutter pub get falhou."
  }
} finally {
  Pop-Location
}
Write-Host "Mobile pronto. Use flutter run --dart-define=API_BASE_URL=http://IP_DA_MAQUINA:3000/api"
