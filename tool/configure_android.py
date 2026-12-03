#!/usr/bin/env python3
"""Adjusts the Android project that `flutter create` generates in CI.

The android/ folder is not committed: CI generates it with the Flutter version
it runs, then this script applies Kinbo's settings:

  * applicationId com.kinbo.app (must match the Firebase Android app)
  * minSdk at least 23 (Firebase requirement)
  * Google services Gradle plugin (reads google-services.json)
  * release signing from android/key.properties when present
  * app label "Kinbo" and INTERNET permission
  * launcher icon and native splash from tool/android_res
  * MainActivity with the kinbo/share channel (share sheet, send to one app)
  * invite links (https://kinbo-1ac5d.web.app/j/..., kinbo://app/j/...) open the app

It is idempotent: running it twice changes nothing the second time.
"""
import pathlib
import re
import shutil
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent / "android"
APP_ID = "com.kinbo.app"
GMS_VERSION = "4.4.2"


def fail(msg: str) -> None:
    print(f"configure_android: {msg}", file=sys.stderr)
    sys.exit(1)


def read(path: pathlib.Path) -> str:
    if not path.exists():
        fail(f"missing {path} (did `flutter create` run?)")
    return path.read_text(encoding="utf-8")


def configure_settings() -> None:
    path = ROOT / "settings.gradle.kts"
    text = read(path)
    if "com.google.gms.google-services" not in text:
        new, n = re.subn(
            r'(\n(\s*)id\("com\.android\.application"\)[^\n]*)',
            r'\1\n\2id("com.google.gms.google-services") version "' + GMS_VERSION + r'" apply false',
            text,
            count=1,
        )
        if n != 1:
            fail("could not find the Android plugin line in settings.gradle.kts")
        text = new
    path.write_text(text, encoding="utf-8")


SIGNING_BLOCK = '''
    signingConfigs {
        create("release") {
            val keyProps = Properties()
            val keyFile = rootProject.file("key.properties")
            if (keyFile.exists()) {
                keyFile.inputStream().use { keyProps.load(it) }
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

'''


def configure_app() -> None:
    path = ROOT / "app" / "build.gradle.kts"
    text = read(path)

    text, n = re.subn(r'applicationId\s*=\s*"[^"]*"', f'applicationId = "{APP_ID}"', text)
    if n == 0:
        fail("applicationId not found in app/build.gradle.kts")

    text = re.sub(
        r"minSdk\s*=\s*flutter\.minSdkVersion(?!\s*,)",
        "minSdk = maxOf(flutter.minSdkVersion, 23)",
        text,
    )

    if 'id("com.google.gms.google-services")' not in text:
        text, n = re.subn(
            r'(\n(\s*)id\("dev\.flutter\.flutter-gradle-plugin"\))',
            r'\1\n\2id("com.google.gms.google-services")',
            text,
            count=1,
        )
        if n != 1:
            fail("Flutter Gradle plugin line not found in app/build.gradle.kts")

    if "import java.util.Properties" not in text:
        text = "import java.util.Properties\n\n" + text

    if "signingConfigs {" not in text:
        text, n = re.subn(r"(\n\s*buildTypes\s*\{)", SIGNING_BLOCK.rstrip("\n") + r"\n\1", text, count=1)
        if n != 1:
            fail("buildTypes block not found in app/build.gradle.kts")

    text = text.replace(
        'signingConfig = signingConfigs.getByName("debug")',
        'signingConfig = if (rootProject.file("key.properties").exists()) '
        'signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
    )
    path.write_text(text, encoding="utf-8")


def configure_manifest() -> None:
    path = ROOT / "app" / "src" / "main" / "AndroidManifest.xml"
    text = read(path)
    text = re.sub(r'android:label="[^"]*"', 'android:label="Kinbo"', text, count=1)
    for perm in ("INTERNET", "RECORD_AUDIO", "CAMERA"):
        if f"android.permission.{perm}" not in text:
            text = text.replace(
                "<application",
                f'<uses-permission android:name="android.permission.{perm}"/>\n    <application',
                1,
            )
    # Android 11+ hides the speech recognizer unless the app declares it.
    if "android.speech.RecognitionService" not in text:
        intent = (
            '<intent>\n            <action android:name="android.speech.RecognitionService"/>\n        </intent>'
        )
        if "<queries>" in text:
            text = text.replace("<queries>", "<queries>\n        " + intent, 1)
        else:
            text = text.replace("</manifest>", "    <queries>\n        " + intent + "\n    </queries>\n</manifest>", 1)
    # Invite links open the app. The https one opens it directly once the
    # site's /.well-known/assetlinks.json names this app's signing key.
    if "kinbo-1ac5d.web.app" not in text:
        links = (
            '<meta-data android:name="flutter_deeplinking_enabled" android:value="true"/>\n'
            '            <intent-filter android:autoVerify="true">\n'
            '                <action android:name="android.intent.action.VIEW"/>\n'
            '                <category android:name="android.intent.category.DEFAULT"/>\n'
            '                <category android:name="android.intent.category.BROWSABLE"/>\n'
            '                <data android:scheme="https" android:host="kinbo-1ac5d.web.app" android:pathPrefix="/j/"/>\n'
            '                <data android:scheme="https" android:host="kinbo-1ac5d.firebaseapp.com" android:pathPrefix="/j/"/>\n'
            '            </intent-filter>\n'
            '            <intent-filter>\n'
            '                <action android:name="android.intent.action.VIEW"/>\n'
            '                <category android:name="android.intent.category.DEFAULT"/>\n'
            '                <category android:name="android.intent.category.BROWSABLE"/>\n'
            '                <data android:scheme="kinbo" android:host="app"/>\n'
            '            </intent-filter>\n'
            '        </activity>'
        )
        if "</activity>" not in text:
            fail("no </activity> in AndroidManifest.xml")
        text = text.replace("</activity>", links, 1)
    path.write_text(text, encoding="utf-8")


def configure_resources() -> None:
    """Copies the launcher icon and native splash over the generated ones."""
    source = pathlib.Path(__file__).resolve().parent / "android_res"
    if not source.is_dir():
        fail(f"missing {source}")
    target = ROOT / "app" / "src" / "main" / "res"
    if not target.is_dir():
        fail(f"missing {target} (did `flutter create` run?)")
    shutil.copytree(source, target, dirs_exist_ok=True)


MAIN_ACTIVITY = """package {package}

import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// Kinbo: sharing text without a plugin. "share" opens the system share sheet;
// "shareTo" sends straight to one app (WhatsApp, Messenger) and answers false
// when that app is not installed.
class MainActivity : FlutterActivity() {{
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kinbo/share").setMethodCallHandler {{ call, result ->
            val text = call.argument<String>("text") ?: ""
            val send = Intent(Intent.ACTION_SEND).apply {{
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
            }}
            when (call.method) {{
                "share" -> {{
                    try {{
                        startActivity(Intent.createChooser(send, call.argument<String>("title")))
                        result.success(true)
                    }} catch (e: ActivityNotFoundException) {{
                        result.success(false)
                    }}
                }}
                "shareTo" -> {{
                    send.setPackage(call.argument<String>("package"))
                    try {{
                        startActivity(send)
                        result.success(true)
                    }} catch (e: ActivityNotFoundException) {{
                        result.success(false)
                    }}
                }}
                else -> result.notImplemented()
            }}
        }}
    }}
}}
"""


def configure_main_activity() -> None:
    found = list((ROOT / "app" / "src" / "main").glob("**/MainActivity.kt"))
    if len(found) != 1:
        fail(f"expected one MainActivity.kt, found {len(found)}")
    path = found[0]
    match = re.search(r"^package\s+([\w.]+)", read(path), re.M)
    if not match:
        fail("no package line in MainActivity.kt")
    path.write_text(MAIN_ACTIVITY.format(package=match.group(1)), encoding="utf-8")


if __name__ == "__main__":
    configure_settings()
    configure_app()
    configure_manifest()
    configure_resources()
    configure_main_activity()
    print("configure_android: done")
