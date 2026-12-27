#!/usr/bin/env python3
"""Automated structural, syntax, and OWASP MASVS security validator for ECHOES OF EARTH."""

import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ERRORS = []


def check_json_files():
    for path in ROOT.rglob("*.json"):
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
            if path.name == "campaign_levels.json":
                chapters = data.get("chapters", [])
                total_levels = sum(len(c.get("levels", [])) for c in chapters)
                if len(chapters) != 4 or total_levels != 12:
                    ERRORS.append(f"{path}: expected 4 chapters & 12 levels, found {len(chapters)} & {total_levels}")
        except Exception as exc:
            ERRORS.append(f"Invalid JSON in {path}: {exc}")


def check_android_manifest():
    manifest = ROOT / "Assets/Plugins/Android/AndroidManifest.xml"
    if not manifest.exists():
        ERRORS.append("Missing AndroidManifest.xml")
        return

    text = manifest.read_text(encoding="utf-8")
    try:
        ET.fromstring(text)
    except ET.ParseError as exc:
        ERRORS.append(f"Invalid XML in AndroidManifest.xml: {exc}")
        return

    forbidden_perms = [
        "android.permission.INTERNET",
        "android.permission.READ_EXTERNAL_STORAGE",
        "android.permission.WRITE_EXTERNAL_STORAGE",
        "android.permission.ACCESS_FINE_LOCATION",
        "android.permission.CAMERA",
        "android.permission.RECORD_AUDIO",
    ]
    for perm in forbidden_perms:
        if perm in text:
            ERRORS.append(f"OWASP MASVS violation: forbidden permission {perm} in AndroidManifest.xml")

    if 'android:allowBackup="false"' not in text:
        ERRORS.append("OWASP MASVS violation: android:allowBackup must be false")
    if 'android:usesCleartextTraffic="false"' not in text:
        ERRORS.append("OWASP MASVS violation: android:usesCleartextTraffic must be false")


def check_code_hygiene():
    secret_patterns = [
        re.compile(r"AIza[0-9A-Za-z\-_]{35}"),
        re.compile(r"ghp_[0-9A-Za-z]{36}"),
        re.compile(r"BEGIN PRIVATE KEY"),
    ]
    for ext in ("*.cs", "*.kt", "*.shader"):
        for path in ROOT.rglob(ext):
            content = path.read_text(encoding="utf-8")
            if not content.strip():
                ERRORS.append(f"Empty source file: {path}")
                continue
            if content.count("{") != content.count("}"):
                ERRORS.append(f"Unbalanced curly braces in {path}")
            for pat in secret_patterns:
                if pat.search(content):
                    ERRORS.append(f"Potential hardcoded secret detected in {path}")


def main():
    check_json_files()
    check_android_manifest()
    check_code_hygiene()

    if ERRORS:
        print("VALIDATION FAILED:")
        for err in ERRORS:
            print(f"  - {err}")
        sys.exit(1)

    print("ALL CHECKS PASSED: ECHOES OF EARTH repo structure, JSON, code hygiene, and OWASP MASVS rules verified.")


if __name__ == "__main__":
    main()
