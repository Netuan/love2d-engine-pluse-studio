#!/usr/bin/env python3
"""Add the Android FileProvider and runner MethodChannel to generated Flutter Android files."""

from __future__ import annotations

import argparse
import re
import shutil
import sys
from pathlib import Path
from xml.etree import ElementTree


ROOT = Path(__file__).resolve().parent.parent


def patch_manifest(android: Path) -> None:
    manifest_path = android / "app/src/main/AndroidManifest.xml"
    manifest = manifest_path.read_text(encoding="utf-8")
    root_match = re.search(r"<manifest\b[^>]*>", manifest)
    app_match = re.search(r"<application\b[^>]*>", manifest)
    if not root_match or not app_match:
        raise SystemExit(f"Could not find manifest/application elements in {manifest_path}")

    if "studio.pluse.runner" not in manifest:
        queries = '\n    <queries><package android:name="studio.pluse.runner" /></queries>'
        manifest = manifest[: root_match.end()] + queries + manifest[root_match.end() :]
        app_match = re.search(r"<application\b[^>]*>", manifest)

    permissions = []
    if "android.permission.VIBRATE" not in manifest:
        permissions.append('    <uses-permission android:name="android.permission.VIBRATE" />')
    if "android.permission.INTERNET" not in manifest:
        permissions.append('    <uses-permission android:name="android.permission.INTERNET" />')
    if permissions:
        manifest = manifest[: app_match.start()] + "\n" + "\n".join(permissions) + "\n\n" + manifest[app_match.start() :]

    if "${applicationId}.lovefiles" not in manifest:
        provider = '''
        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.lovefiles"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/love_file_paths" />
        </provider>
'''
        app_match = re.search(r"<application\b[^>]*>", manifest)
        manifest = manifest[: app_match.end()] + provider + manifest[app_match.end() :]

    ElementTree.fromstring(manifest)
    manifest_path.write_text(manifest, encoding="utf-8")


def patch_gradle(android: Path) -> None:
    gradle_candidates = [
        android / "app/build.gradle.kts",
        android / "app/build.gradle",
    ]
    gradle_path = next((path for path in gradle_candidates if path.is_file()), None)
    if gradle_path is None:
        raise SystemExit(f"Could not find app/build.gradle or app/build.gradle.kts in {android}")

    gradle = gradle_path.read_text(encoding="utf-8")
    if "androidx.core:core:" not in gradle:
        dependencies_match = re.search(r"dependencies\s*\{", gradle)
        dependency = (
            '    implementation("androidx.core:core:1.13.1")'
            if gradle_path.suffix == ".kts"
            else '    implementation "androidx.core:core:1.13.1"'
        )
        if dependencies_match:
            gradle = gradle[: dependencies_match.end()] + "\n" + dependency + gradle[dependencies_match.end() :]
        else:
            gradle = gradle.rstrip() + "\n\ndependencies {\n" + dependency + "\n}\n"
    gradle = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", gradle)
    gradle = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", gradle)
    gradle_path.write_text(gradle, encoding="utf-8")


def install_host_activity(android: Path) -> None:
    candidates = list((android / "app/src/main").rglob("MainActivity.kt"))
    if len(candidates) != 1:
        raise SystemExit(f"Expected one generated MainActivity.kt, found {len(candidates)}")
    activity = candidates[0]
    current = activity.read_text(encoding="utf-8")
    package_match = re.search(r"^package\s+([\w.]+)\s*$", current, re.MULTILINE)
    if not package_match:
        raise SystemExit(f"Could not read package name from {activity}")
    template = ROOT / "native/android/MainActivity.kt.template"
    activity.write_text(
        template.read_text(encoding="utf-8").replace("{{PACKAGE}}", package_match.group(1)),
        encoding="utf-8",
    )


def install_file_provider_paths(android: Path) -> None:
    destination = android / "app/src/main/res/xml/love_file_paths.xml"
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "native/android/love_file_paths.xml", destination)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--android-project", type=Path, required=True)
    android = parser.parse_args().android_project.resolve()
    if not (android / "app/src/main/AndroidManifest.xml").is_file():
        raise SystemExit(f"Flutter Android project not found: {android}")
    patch_manifest(android)
    patch_gradle(android)
    install_file_provider_paths(android)
    install_host_activity(android)
    print(f"Installed Studio → Pluse Runner launcher glue in {android}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
