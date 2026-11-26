"""Binary fixture tests; set ANDROID_HOME or pass SDK via the environment."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "check_android_apk.py"
SDK = Path(os.environ["ANDROID_HOME"])
AAPT = SDK / "build-tools/36.0.0/aapt2"
JAR = SDK / "platforms/android-36/android.jar"
BASE = """<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="rw.mobi.app" android:versionCode="1" android:versionName="test-only">
<uses-sdk android:minSdkVersion="24" android:targetSdkVersion="36"/>
<uses-permission android:name="android.permission.INTERNET"/>
{declarations}
<application android:allowBackup="{backup}" android:debuggable="{debug}">
<activity android:name=".MainActivity" android:exported="true"><intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter>{activity_extra}</activity>
{components}
</application></manifest>"""

class ManifestTest(unittest.TestCase):
    def fixture(self, variant="debug", **kw):
        inputs = {"declarations":"", "backup":"false", "debug":"true", "components":"", "activity_extra":""}
        inputs.update(kw)
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            manifest, apk = root / "AndroidManifest.xml", root / "binary-fixture.apk"
            manifest.write_text(BASE.format(**inputs), encoding="utf-8")
            subprocess.run([str(AAPT), "link", "-o", str(apk), "-I", str(JAR), "--manifest", str(manifest)],
                           check=True, capture_output=True, timeout=20)
            return subprocess.run([sys.executable, str(SCRIPT), "--aapt2", str(AAPT), "--variant", variant,
                                   str(apk)], capture_output=True, text=True, timeout=25)

    def test_clean_debug(self):
        r = self.fixture()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(json.loads(r.stdout)["permissions"], ["android.permission.INTERNET"])

    def test_signature_permission_and_private_provider(self):
        name = "rw.mobi.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
        r = self.fixture(variant="release", debug="false",
                         declarations=f'<permission android:name="{name}" android:protectionLevel="signature"/><uses-permission android:name="{name}"/>',
                         components='<provider android:name=".LocalProvider" android:authorities="rw.mobi.app.test" android:exported="false"/>')
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn(name, json.loads(r.stdout)["permissions"])

    def test_camera_on_api_23_denied(self):
        r = self.fixture(declarations='<uses-permission-sdk-23 android:name="android.permission.CAMERA"/>')
        self.assertEqual(r.returncode, 1)
        self.assertIn("Unexpected APK permissions", r.stderr)

    def test_phone_call_permission_denied(self):
        r = self.fixture(declarations='<uses-permission android:name="android.permission.CALL_PHONE"/>')
        self.assertEqual(r.returncode, 1)
        self.assertIn("Unexpected APK permissions", r.stderr)

    def test_backup_enabled_denied(self):
        r = self.fixture(backup="true")
        self.assertEqual(r.returncode, 1)
        self.assertIn("disable Android backups", r.stderr)

    def test_unexpected_exported_component_denied(self):
        r = self.fixture(components='<service android:name=".Extra" android:exported="true"/>')
        self.assertEqual(r.returncode, 1)
        self.assertIn("no additional exported component", r.stderr)

    def test_alternate_launcher_route_denied(self):
        r = self.fixture(activity_extra='<intent-filter><action android:name="android.intent.action.VIEW"/><category android:name="android.intent.category.DEFAULT"/></intent-filter>')
        self.assertEqual(r.returncode, 1)
        self.assertIn("unexpected additional intent", r.stderr)

    def test_mislabeled_release_denied(self):
        r = self.fixture(variant="release")
        self.assertEqual(r.returncode, 1)
        self.assertIn("debug mode differs", r.stderr)

if __name__ == "__main__":
    unittest.main(verbosity=2)
