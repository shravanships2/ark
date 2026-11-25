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
# Build 15: location while checked in with Arka in the background (a foreground service with its
# notification), and installing a new build from inside Arka (one-tap updates).
for p in INTERNET CAMERA ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION READ_CALL_LOG READ_PHONE_STATE POST_NOTIFICATIONS \
         RECEIVE_BOOT_COMPLETED VIBRATE REQUEST_IGNORE_BATTERY_OPTIMIZATIONS \
         ACCESS_BACKGROUND_LOCATION FOREGROUND_SERVICE FOREGROUND_SERVICE_LOCATION REQUEST_INSTALL_PACKAGES; do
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
# One-tap updates (ota_update): its file provider and install receiver, and the folder it downloads into.
if ! grep -q 'OtaUpdateFileProvider' "$manifest"; then
  python3 - "$manifest" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
block = '''        <provider android:name="sk.fourq.otaupdate.OtaUpdateFileProvider"
            android:authorities="${applicationId}.ota_update_provider"
            android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/filepaths"/>
        </provider>
        <receiver android:name="sk.fourq.otaupdate.InstallResultReceiver" android:exported="false">
            <intent-filter><action android:name="${applicationId}.ACTION_INSTALL_COMPLETE"/></intent-filter>
        </receiver>
'''
text = text.replace('</application>', block + '    </application>', 1)
open(path, 'w').write(text)
PY
fi
mkdir -p android/app/src/main/res/xml
cat > android/app/src/main/res/xml/filepaths.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <files-path name="internal_apk_storage" path="ota_update/"/>
</paths>
XML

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

# Build 16 (F3): receive_sharing_intent compiles its Java for 1.8 and its Kotlin for 17; Gradle refuses the
# difference unless told to let it pass (the plugin runs the same either way).
touch android/gradle.properties
grep -q 'kotlin.jvm.target.validation.mode' android/gradle.properties || echo 'kotlin.jvm.target.validation.mode=IGNORE' >> android/gradle.properties

# Build 16 (F3): Arka in Android's Share list, for a location shared from Maps or WhatsApp
# (receive_sharing_intent reads it in MainActivity).
if ! grep -q 'android.intent.action.SEND"' "$manifest"; then
  python3 - "$manifest" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
i = text.find('android:name=".MainActivity"')
j = text.find('</activity>', i)
block = '''    <intent-filter>
                <action android:name="android.intent.action.SEND"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <data android:mimeType="text/plain"/>
            </intent-filter>
        '''
if i >= 0 and j > i:
    text = text[:j] + block + text[j:]
open(path, 'w').write(text)
PY
fi

# One-tap updates (ota_update) need Android 6.0 or later (API 23); the office phones are far newer.
for g in android/app/build.gradle.kts android/app/build.gradle; do
  [ -f "$g" ] || continue
  sed -i -E 's/minSdk = flutter\.minSdkVersion/minSdk = 23/; s/minSdkVersion flutter\.minSdkVersion/minSdkVersion 23/' "$g"
done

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

# Build 16 (B3): the app icon, the ST Green roof (design/new-look/art3d, R32), made by tool/app_icons.py into
# platform/: Android's launcher and adaptive icons and the notification mark, and the Windows .ico.
[ -d platform/android/res ] && cp -r platform/android/res/. android/app/src/main/res/
[ -f platform/windows/runner/resources/app_icon.ico ] && cp platform/windows/runner/resources/app_icon.ico windows/runner/resources/app_icon.ico
echo "platform folders ready"
