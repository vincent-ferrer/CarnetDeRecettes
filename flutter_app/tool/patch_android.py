#!/usr/bin/env python3
"""Configure le dossier Android généré par `flutter create` pour les notifications locales.

À lancer depuis le dossier du projet Flutter (là où se trouve `android/`) :
  - permissions (alarme exacte, notifications, redémarrage) et récepteurs de
    `flutter_local_notifications` dans AndroidManifest.xml ;
  - « desugaring » des bibliothèques Java exigé par ce plugin (Gradle).
Le script est sans danger s'il est relancé : il n'ajoute rien qui existe déjà.
"""
import pathlib
import sys

ANDROID = pathlib.Path("android")
MANIFEST = ANDROID / "app" / "src" / "main" / "AndroidManifest.xml"
DESUGAR_VERSION = "2.1.4"

PERMISSIONS = [
    "android.permission.POST_NOTIFICATIONS",
    "android.permission.USE_EXACT_ALARM",
    "android.permission.RECEIVE_BOOT_COMPLETED",
]

RECEIVERS = """
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""


def patch_manifest() -> None:
    text = MANIFEST.read_text(encoding="utf-8")
    original = text
    missing = [p for p in PERMISSIONS if p not in text]
    if missing:
        lines = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in missing)
        marker = "<application"
        if marker not in text:
            sys.exit("AndroidManifest.xml : balise <application> introuvable")
        text = text.replace(marker, lines + "    " + marker, 1)
    if "ScheduledNotificationReceiver" not in text:
        if "</application>" not in text:
            sys.exit("AndroidManifest.xml : balise </application> introuvable")
        text = text.replace("</application>", RECEIVERS + "    </application>", 1)
    if text != original:
        MANIFEST.write_text(text, encoding="utf-8")
        print("AndroidManifest.xml : permissions et récepteurs de notifications ajoutés")
    else:
        print("AndroidManifest.xml : déjà configuré")


def patch_gradle() -> None:
    kts = ANDROID / "app" / "build.gradle.kts"
    groovy = ANDROID / "app" / "build.gradle"
    if kts.exists():
        path, is_kts = kts, True
    elif groovy.exists():
        path, is_kts = groovy, False
    else:
        sys.exit("android/app/build.gradle(.kts) introuvable")
    text = path.read_text(encoding="utf-8")
    original = text

    flag = "isCoreLibraryDesugaringEnabled = true" if is_kts else "coreLibraryDesugaringEnabled true"
    if "oreLibraryDesugaringEnabled" not in text:
        if "compileOptions {" not in text:
            sys.exit(f"{path} : bloc compileOptions introuvable")
        text = text.replace("compileOptions {", "compileOptions {\n        " + flag, 1)

    dep = (
        f'coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:{DESUGAR_VERSION}")'
        if is_kts
        else f"coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:{DESUGAR_VERSION}'"
    )
    if "desugar_jdk_libs" not in text:
        if "\ndependencies {" in text:
            text = text.replace("\ndependencies {", "\ndependencies {\n    " + dep, 1)
        else:
            text = text.rstrip() + "\n\ndependencies {\n    " + dep + "\n}\n"

    if text != original:
        path.write_text(text, encoding="utf-8")
        print(f"{path.name} : desugaring des bibliothèques Java activé")
    else:
        print(f"{path.name} : déjà configuré")


if __name__ == "__main__":
    if not ANDROID.exists():
        sys.exit("Dossier android/ introuvable : lance d'abord `flutter create --platforms=android .`")
    patch_manifest()
    patch_gradle()
