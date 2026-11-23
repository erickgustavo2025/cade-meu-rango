#!/usr/bin/env sh
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
MOBILE_DIR="$PROJECT_DIR/mobile"

command -v flutter >/dev/null 2>&1 || {
  echo "Flutter não encontrado. Instale o Flutter e adicione-o ao PATH."
  exit 1
}

REGENERATE_ANDROID=0
if [ ! -f "$MOBILE_DIR/android/gradlew" ] \
  || [ -f "$MOBILE_DIR/android/settings.gradle" ] \
  || [ ! -f "$MOBILE_DIR/android/settings.gradle.kts" ]; then
  REGENERATE_ANDROID=1
elif grep -Eq 'gradle-8\.' "$MOBILE_DIR/android/gradle/wrapper/gradle-wrapper.properties"; then
  echo "Configuração Android antiga detectada; atualizando com o Flutter atual."
  REGENERATE_ANDROID=1
elif grep -q 'maxOf(flutter.compileSdkVersion, 37)' \
  "$MOBILE_DIR/android/app/build.gradle.kts" 2>/dev/null; then
  echo "Removendo a configuração experimental da API 37."
  REGENERATE_ANDROID=1
fi

if [ "$REGENERATE_ANDROID" -eq 1 ]; then
  TEMP_DIR=$(mktemp -d)
  cp "$MOBILE_DIR/android/app/src/main/AndroidManifest.xml" "$TEMP_DIR/AndroidManifest.xml"
  flutter create \
    --platforms=android \
    --org=com.escola \
    --project-name=cademeurango \
    "$TEMP_DIR/cademeurango"
  rm -rf "$MOBILE_DIR/android"
  cp -R "$TEMP_DIR/cademeurango/android" "$MOBILE_DIR/android"
  cp "$TEMP_DIR/AndroidManifest.xml" "$MOBILE_DIR/android/app/src/main/AndroidManifest.xml"
  rm -rf "$TEMP_DIR"
  (
    cd "$MOBILE_DIR"
    flutter clean
  )
fi

GRADLE_PROPERTIES="$MOBILE_DIR/android/gradle.properties"
if grep -q '^org.gradle.jvmargs=' "$GRADLE_PROPERTIES"; then
  sed -i 's/^org.gradle.jvmargs=.*/org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:+HeapDumpOnOutOfMemoryError/' "$GRADLE_PROPERTIES"
else
  printf '%s\n' 'org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:+HeapDumpOnOutOfMemoryError' >> "$GRADLE_PROPERTIES"
fi
grep -q '^org.gradle.workers.max=' "$GRADLE_PROPERTIES" \
  || printf '%s\n' 'org.gradle.workers.max=2' >> "$GRADLE_PROPERTIES"
grep -q '^kotlin.daemon.jvmargs=' "$GRADLE_PROPERTIES" \
  || printf '%s\n' 'kotlin.daemon.jvmargs=-Xmx512m' >> "$GRADLE_PROPERTIES"

cd "$MOBILE_DIR"
flutter pub get
echo "Mobile pronto. Use ./rango.sh build-apk lan a partir da raiz do projeto."
