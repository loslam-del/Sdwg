#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
: "${SDK:?Android SDK is required}"
BT="$SDK/build-tools/35.0.0"
JAR="$SDK/platforms/android-35/android.jar"
mkdir -p build/assets build/classes build/dex
cp index.html build/assets/
"$BT/aapt2" link -I "$JAR" --manifest android/AndroidManifest.xml -A build/assets -o build/unsigned.apk
javac --release 8 -classpath "$JAR" -d build/classes android/src/com/roundrivals/mobile/MainActivity.java
"$BT/d8" --min-api 23 --lib "$JAR" --output build/dex $(find build/classes -name '*.class')
(cd build/dex && zip -q ../unsigned.apk classes.dex)
"$BT/zipalign" -f -p 4 build/unsigned.apk build/aligned.apk
KEY="${APK_KEYSTORE:-$PWD/build/debug.keystore}"
if [[ ! -f "$KEY" ]]; then
  keytool -genkeypair -keystore "$KEY" -storepass android -keypass android -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Round Rivals Debug"
fi
"$BT/apksigner" sign --ks "$KEY" --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android --out build/RoundRivals.apk build/aligned.apk
"$BT/apksigner" verify --verbose build/RoundRivals.apk
