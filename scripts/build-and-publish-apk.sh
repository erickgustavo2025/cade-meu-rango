#!/usr/bin/env sh
set -eu

if [ "$#" -lt 3 ]; then
  echo "Uso: $0 VERSAO CODIGO http://IP:3000/api [http://IP:3000]"
  exit 1
fi

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT_DIR=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
VERSION_NAME=$1
VERSION_CODE=$2
API_BASE=$3
PUBLIC_BASE=${4:-${API_BASE%/api}}

"$SCRIPT_DIR/bootstrap-mobile.sh"
cd "$PROJECT_DIR/mobile"
flutter build apk \
  --release \
  --build-name="$VERSION_NAME" \
  --build-number="$VERSION_CODE" \
  --dart-define="API_BASE_URL=$API_BASE"

cd "$PROJECT_DIR"
node scripts/register-apk.mjs \
  mobile/build/app/outputs/flutter-apk/app-release.apk \
  "$VERSION_NAME" \
  "$VERSION_CODE" \
  "$API_BASE" \
  "$PUBLIC_BASE"
