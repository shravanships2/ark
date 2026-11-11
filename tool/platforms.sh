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
# the network, the camera for the check-in selfie, location while checked in, and (Build 14) the call
# log and phone state for calls with leads, and notifications on Android 13 and later
for p in INTERNET CAMERA ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION READ_CALL_LOG READ_PHONE_STATE POST_NOTIFICATIONS \
         RECEIVE_BOOT_COMPLETED VIBRATE REQUEST_IGNORE_BATTERY_OPTIMIZATIONS; do
  grep -q "android.permission.$p\"" "$manifest" ||
    sed -i "s#<application#<uses-permission android:name=\"android.permission.$p\"/>\n    <application#" "$manifest"
done
# Android 11 and later only let an app open other apps it names: the dialer (tel:), WhatsApp and Maps links.
if ! grep -q 'android.intent.action.DIAL' "$manifest"; then
  python3 - "$manifest" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
intents = '''        <intent><action android:name="android.intent.action.DIAL"/><data android:scheme="tel"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="whatsapp"/></intent>
        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="geo"/></intent>
'''
if '</queries>' in text:   # Flutter's template already has a queries block (text processing)
    text = text.replace('</queries>', intents + '    </queries>', 1)
else:
    text = text.replace('</manifest>', '    <queries>\n' + intents + '    </queries>\n</manifest>', 1)
open(path, 'w').write(text)
PY
fi

# Scheduled notifications (a visit in 30 minutes) need flutter_local_notifications' receivers, which also
# bring the schedule back after the phone restarts.
if ! grep -q 'ScheduledNotificationReceiver' "$manifest"; then
  python3 - "$manifest" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
receivers = '''        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
text = text.replace('</application>', receivers + '    </application>', 1)
open(path, 'w').write(text)
PY
fi

# flutter_local_notifications needs Java 8+ library desugaring in the app module.
gradle=android/app/build.gradle.kts
if [ -f "$gradle" ] && ! grep -q 'isCoreLibraryDesugaringEnabled' "$gradle"; then
  sed -i 's/compileOptions {/compileOptions {\n        isCoreLibraryDesugaringEnabled = true/' "$gradle"
  printf '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n' >> "$gradle"
fi
gradle_groovy=android/app/build.gradle
if [ -f "$gradle_groovy" ] && ! grep -q 'coreLibraryDesugaringEnabled' "$gradle_groovy"; then
  sed -i 's/compileOptions {/compileOptions {\n        coreLibraryDesugaringEnabled true/' "$gradle_groovy"
  printf '\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"\n}\n' >> "$gradle_groovy"
fi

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
