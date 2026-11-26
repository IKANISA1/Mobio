#!/usr/bin/env python3
"""Inspect the final binary Android manifest; never installs or runs the APK."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

ANDROID = "http://schemas.android.com/apk/res/android:"
APP_ID = "rw.mobi.app"
MAIN = APP_ID + ".MainActivity"
INTERNET = "android.permission.INTERNET"
RECEIVER = APP_ID + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
ELEMENT = re.compile(r"^(\s*)E: ([\w.-]+) \(line=\d+\)")
ATTRIBUTE = re.compile(r"^\s*A: ([^\s=(]+)(?:\(0x[0-9a-f]+\))?=(.*)$")

def check(dump, variant):
    nodes, stack = [], []
    for line in dump.splitlines():
        elem = ELEMENT.match(line)
        if elem:
            indent, tag = len(elem[1]), elem[2]
            while stack and stack[-1][0] >= indent:
                stack.pop()
            node = {"tag": tag, "parent": stack[-1][1] if stack else None, "attrs": {}}
            stack.append((indent, node))
            nodes.append(node)
        elif (attr := ATTRIBUTE.match(line)) and stack:
            key, value = attr.groups()
            if key.startswith(ANDROID):
                key = "android:" + key.removeprefix(ANDROID)
            if value.startswith('"'):
                value = json.JSONDecoder().raw_decode(value)[0]
            stack[-1][1]["attrs"][key] = value
    def only(tag):
        matches = [n["attrs"] for n in nodes if n["tag"] == tag]
        if len(matches) != 1:
            raise ValueError(f"Expected exactly one {tag} element")
        return matches[0]
    if only("manifest").get("package") != APP_ID:
        raise ValueError("Unexpected Android application ID")
    sdk = only("uses-sdk")
    if (sdk.get("android:minSdkVersion"), sdk.get("android:targetSdkVersion")) != ("24", "36"):
        raise ValueError("Unexpected minimum or target Android SDK")
    app = only("application")
    if app.get("android:allowBackup") != "false":
        raise ValueError("APK must explicitly disable Android backups")
    expected_debug = variant == "debug"
    debug = app.get("android:debuggable", "false")
    if debug not in {"true", "false"} or (debug == "true") != expected_debug:
        raise ValueError("APK debug mode differs from declared variant")
    permissions = {n["attrs"].get("android:name") for n in nodes if n["tag"].startswith("uses-permission")}
    if permissions not in ({INTERNET}, {INTERNET, RECEIVER}):
        raise ValueError("Unexpected APK permissions: " + ", ".join(sorted(str(p) for p in permissions)))
    if RECEIVER in permissions:
        protections = [n["attrs"].get("android:protectionLevel") for n in nodes
                       if n["tag"] == "permission" and n["attrs"].get("android:name") == RECEIVER]
        if protections not in (["0x00000002"], ["0x2"], ["2"], ["signature"]):
            raise ValueError("AndroidX receiver permission is not signature-only")
    components = {"activity", "activity-alias", "provider", "service", "receiver"}
    exported = []
    launcher_filters = 0
    for n in nodes:
        attrs, kind = n["attrs"], n["tag"]
        if kind not in components:
            continue
        name = attrs.get("android:name", "")
        if name.startswith("."):
            name = APP_ID + name
        marker = attrs.get("android:exported")
        if marker not in {None, "true", "false"}:
            raise ValueError("Unresolved component export state")
        filters = [x for x in nodes if x["tag"] == "intent-filter" and x["parent"] is n]
        if marker == "true" or (marker is None and filters):
            exported.append((kind, name))
            if kind == "activity" and name == MAIN:
                for f in filters:
                    keys = {(x["tag"], x["attrs"].get("android:name")) for x in nodes if x["parent"] is f}
                    if keys == {("action", "android.intent.action.MAIN"), ("category", "android.intent.category.LAUNCHER")}:
                        launcher_filters += 1
                    else:
                        raise ValueError("Launcher exposes an unexpected additional intent")
    if exported != [("activity", MAIN)] or launcher_filters != 1:
        raise ValueError("Expected one exported launcher and no additional exported component")
    return {"app_id": APP_ID, "variant": variant, "permissions": sorted(permissions),
            "target_sdk": 36, "min_sdk": 24, "android_backup": False,
            "exported_launcher": MAIN, "verified": "binary manifest only"}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--aapt2", required=True)
    p.add_argument("--variant", choices=("debug", "release"), required=True)
    p.add_argument("apk", type=Path)
    a = p.parse_args()
    try:
        run = subprocess.run([a.aapt2, "dump", "xmltree", "--file", "AndroidManifest.xml", str(a.apk)],
                             check=True, capture_output=True, text=True, timeout=20)
        data = check(run.stdout, a.variant)
        with a.apk.open("rb") as apk:
            data["sha256"] = hashlib.file_digest(apk, "sha256").hexdigest()
        print(json.dumps(data, sort_keys=True))
    except (ValueError, OSError, subprocess.SubprocessError) as err:
        print(f"APK manifest qualification failed: {err}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
