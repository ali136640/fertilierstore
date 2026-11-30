#!/usr/bin/env bash
# Builds a signed release APK that wraps the live web app in a native shell.
set -euo pipefail

KS="$RUNNER_TEMP/release.keystore"
[ -s "$KS" ] || { echo "keystore missing"; exit 1; }
[ -n "${KSPASS:-}" ] || { echo "KSPASS not set"; exit 1; }
[ -n "${KALIAS:-}" ] || { echo "KALIAS not set"; exit 1; }

# Ensure Android build-tools (zipalign/apksigner) are on PATH
BT="${ANDROID_HOME:-$ANDROID_SDK_ROOT}/build-tools"
if [ -d "$BT" ]; then
  export PATH="$BT/$(ls "$BT" | sort -V | tail -1):$PATH"
fi
command -v zipalign >/dev/null || { echo "zipalign not found in build-tools"; exit 1; }
command -v apksigner >/dev/null || { echo "apksigner not found in build-tools"; exit 1; }

echo "==> 1/5 shell project"
rm -rf apk-shell
mkdir -p apk-shell/www apk-shell/assets
printf '{"name":"fertilier-apk","private":true,"version":"1.0.0"}' > apk-shell/package.json
printf '<!doctype html><html lang="fa" dir="rtl"><head><meta charset="utf-8"><title>loading</title></head><body></body></html>' > apk-shell/www/index.html
cp apk/capacitor.config.json apk-shell/capacitor.config.json
cp apk/icons.js apk-shell/icons.js
cp public/pwa-512x512.png apk-shell/assets/icon-source.png

echo "==> 2/5 capacitor + android platform"
cd apk-shell
npm install --no-audit --no-fund \
  @capacitor/core@6 @capacitor/cli@6 @capacitor/android@6 \
  @capacitor/assets@3 sharp@0.33.5
npx cap add android
npx cap sync android

echo "==> 3/5 brand icon and splash (best effort)"
node icons.js || echo "WARN icon prep failed, using default icon"
npx @capacitor/assets generate --android \
  --iconBackgroundColor '#064e3b' \
  --splashBackgroundColor '#064e3b' || echo "WARN assets generate failed, using default icon"

echo "==> 4/5 gradle assembleRelease"
cd android
chmod +x gradlew
./gradlew assembleRelease --no-daemon --stacktrace

echo "==> 5/5 align and sign"
DIR=app/build/outputs/apk/release
ls -l "$DIR"
UNSIGNED=$(ls "$DIR"/*.apk | head -1)
echo "input=$UNSIGNED"
zipalign -p -f 4 "$UNSIGNED" "$RUNNER_TEMP/aligned.apk"
apksigner sign \
  --ks "$KS" \
  --ks-key-alias "$KALIAS" \
  --ks-pass env:KSPASS \
  --key-pass env:KSPASS \
  --out "$GITHUB_WORKSPACE/fertilierstore-latest.apk" \
  "$RUNNER_TEMP/aligned.apk"
apksigner verify --verbose --print-certs "$GITHUB_WORKSPACE/fertilierstore-latest.apk"
ls -l "$GITHUB_WORKSPACE/fertilierstore-latest.apk"
echo "APK ready: fertilierstore-latest.apk"
