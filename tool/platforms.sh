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

# Build 20 (note 102): WhatsApp with the PDF. Arka's channel arka/whatsapp opens the customer's chat in WhatsApp
# Business (or WhatsApp) with the file attached and the message as its caption, even for a number not saved on the
# phone; the file goes out through Arka's own file provider. MainActivity carries the channel.
activity=$(find android/app/src/main -name MainActivity.kt | head -1)
if [ -n "$activity" ] && ! grep -q 'arka/whatsapp' "$activity"; then
  cat > "$activity" <<'KT'
package `in`.stgreenenergy.arka

import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// Arka (Build 20, note 102): sendFile opens a chat in WhatsApp Business, else WhatsApp, with a file attached and the
// message as its caption. "jid" names the chat, so the number need not be saved on the phone.
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arka/whatsapp").setMethodCallHandler { call, result ->
            if (call.method != "sendFile") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val path = call.argument<String>("path")
            val text = call.argument<String>("text") ?: ""
            val phone = call.argument<String>("phone") ?: ""
            val mime = call.argument<String>("mime") ?: "application/pdf"
            if (path == null || !File(path).exists()) {
                result.success("failed")
                return@setMethodCallHandler
            }
            val uri = try {
                FileProvider.getUriForFile(this, "$packageName.arka_files", File(path))
            } catch (e: IllegalArgumentException) {
                result.success("failed")
                return@setMethodCallHandler
            }
            for (pkg in listOf("com.whatsapp.w4b", "com.whatsapp")) {
                if (!installed(pkg)) continue
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = mime
                    setPackage(pkg)
                    putExtra(Intent.EXTRA_STREAM, uri)
                    if (text.isNotEmpty()) putExtra(Intent.EXTRA_TEXT, text)
                    if (phone.isNotEmpty()) putExtra("jid", "$phone@s.whatsapp.net")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                try {
                    startActivity(send)
                    result.success(if (pkg == "com.whatsapp.w4b") "business" else "whatsapp")
                    return@setMethodCallHandler
                } catch (e: ActivityNotFoundException) {
                    continue
                }
            }
            result.success("no_whatsapp")
        }
    }

    private fun installed(pkg: String): Boolean = try {
        packageManager.getPackageInfo(pkg, 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }
}

// The files Arka hands to WhatsApp, from its cache folder (res/xml/arka_files.xml).
class ArkaFileProvider : FileProvider()
KT
fi
if ! grep -q 'ArkaFileProvider' "$manifest"; then
  python3 - "$manifest" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
block = '''        <provider android:name=".ArkaFileProvider"
            android:authorities="${applicationId}.arka_files"
            android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/arka_files"/>
        </provider>
'''
text = text.replace('</application>', block + '    </application>', 1)
# Android 11 and later: Arka may look for the two WhatsApp apps
packages = '''        <package android:name="com.whatsapp"/>
        <package android:name="com.whatsapp.w4b"/>
'''
text = text.replace('</queries>', packages + '    </queries>', 1)
open(path, 'w').write(text)
PY
fi
cat > android/app/src/main/res/xml/arka_files.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <cache-path name="arka_cache" path="."/>
</paths>
XML
if [ -f "$gradle" ] && ! grep -q 'androidx.core:core-ktx' "$gradle"; then
  printf '\ndependencies {\n    implementation("androidx.core:core-ktx:1.13.1")\n}\n' >> "$gradle"
fi
if [ -f "$gradle_groovy" ] && ! grep -q 'androidx.core:core-ktx' "$gradle_groovy"; then
  printf '\ndependencies {\n    implementation "androidx.core:core-ktx:1.13.1"\n}\n' >> "$gradle_groovy"
fi

# Build 20 (piece G): the office phone's location service of its own (flutter_foreground_task), of the location
# type, not stopped by a swipe, with Arka's notification mark; the plugin's receivers bring it back after a restart
# of the phone and after an update. The plugin needs Kotlin 1.9.10 or later; Flutter 3.29 writes 1.8.22.
if ! grep -q 'flutter_foreground_task.service.ForegroundService' "$manifest"; then
  python3 - "$manifest" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
block = """        <service android:name="com.pravera.flutter_foreground_task.service.ForegroundService"
            android:foregroundServiceType="location" android:exported="false" android:stopWithTask="false"/>
        <meta-data android:name="in.stgreenenergy.arka.location_icon" android:resource="@drawable/ic_stat_arka"/>
"""
text = text.replace('</application>', block + '    </application>', 1)
open(path, 'w').write(text)
PY
fi
for f in android/settings.gradle.kts android/settings.gradle; do
  [ -f "$f" ] && sed -i -E 's/(org\.jetbrains\.kotlin\.android"?\)? version )"1\.[0-9.]+"/\1"2.1.0"/' "$f"
done

runner=windows/runner/main.cpp
[ -f "$runner" ] && sed -i 's/L"arka"/L"Arka"/' "$runner"

# Build 16 (B3): the app icon, the ST Green roof (design/new-look/art3d, R32), made by tool/app_icons.py into
# platform/: Android's launcher and adaptive icons and the notification mark, and the Windows .ico.
[ -d platform/android/res ] && cp -r platform/android/res/. android/app/src/main/res/
[ -f platform/windows/runner/resources/app_icon.ico ] && cp platform/windows/runner/resources/app_icon.ico windows/runner/resources/app_icon.ico
echo "platform folders ready"
