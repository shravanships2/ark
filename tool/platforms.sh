#!/usr/bin/env bash
# Makes the Android and Windows host folders with `flutter create`, without touching lib/ or test/,
# then sets the app name, the Android permissions Arka needs, and release signing.
# Runs on the build machine; once these folders carry our own icons and settings they get committed.
set -euo pipefail
cd "$(dirname "$0")/../app"

if [ ! -d android ] || [ ! -d windows ]; then
  tmp="$(mktemp -d)"
  flutter create --platforms=android,windows --org in.stgreenenergy --project-name arka "$tmp/arka" >/dev/null
  [ -d android ] || cp -r "$tmp/arka/android" .
  [ -d windows ] || cp -r "$tmp/arka/windows" .
fi

# `in` is a Kotlin keyword, so flutter create writes `in`.stgreenenergy in Kotlin files. That is right
# inside MainActivity.kt but can leak into the Gradle file and the Windows resources, where it breaks
# the app id. Only those files are cleaned.
for f in android/app/build.gradle.kts android/app/build.gradle windows/runner/Runner.rc; do
  [ -f "$f" ] && sed -i 's/`in`/in/g' "$f"
done

manifest=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="arka"/android:label="Arka"/' "$manifest"
# the network, the camera for the check-in selfie, and location while checked in
for p in INTERNET CAMERA ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION; do
  grep -q "android.permission.$p\"" "$manifest" ||
    sed -i "s#<application#<uses-permission android:name=\"android.permission.$p\"/>\n    <application#" "$manifest"
done

# Release builds are signed with the ST Green key when the build machine provides it (ARKA_KEYSTORE and
# ARKA_KEY_PASSWORD, from the repository secrets). Without it they keep Flutter's temporary debug key.
marker='Arka: sign release builds'
if [ -f android/app/build.gradle.kts ] && ! grep -q "$marker" android/app/build.gradle.kts; then
  cat >> android/app/build.gradle.kts <<'KTS'

// Arka: sign release builds with the ST Green key when the build machine provides it.
System.getenv("ARKA_KEYSTORE")?.let { keystore ->
    android.signingConfigs.create("arka") {
        storeFile = file(keystore)
        storePassword = System.getenv("ARKA_KEY_PASSWORD")
        keyAlias = "arka"
        keyPassword = System.getenv("ARKA_KEY_PASSWORD")
    }
    android.buildTypes.getByName("release").signingConfig = android.signingConfigs.getByName("arka")
}
KTS
elif [ -f android/app/build.gradle ] && ! grep -q "$marker" android/app/build.gradle; then
  cat >> android/app/build.gradle <<'GROOVY'

// Arka: sign release builds with the ST Green key when the build machine provides it.
if (System.getenv("ARKA_KEYSTORE")) {
    android.signingConfigs.create("arka") {
        storeFile file(System.getenv("ARKA_KEYSTORE"))
        storePassword System.getenv("ARKA_KEY_PASSWORD")
        keyAlias "arka"
        keyPassword System.getenv("ARKA_KEY_PASSWORD")
    }
    android.buildTypes.release.signingConfig android.signingConfigs.arka
}
GROOVY
fi

runner=windows/runner/main.cpp
[ -f "$runner" ] && sed -i 's/L"arka"/L"Arka"/' "$runner"
echo "platform folders ready"
