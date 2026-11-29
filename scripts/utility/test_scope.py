"""Release boundary checks for the canonical Utility source tree."""
import json
from pathlib import Path
import plistlib
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ANDROID = "{http://schemas.android.com/apk/res/android}"


class UtilitySourceBoundary(unittest.TestCase):
    def test_biopay_coverage_documentation_matches_bundled_catalog(self):
        asset = ROOT / "assets/utility"
        market_ids = set(json.loads((asset / "payment_countries.json").read_text()))
        rows = json.loads((asset / "operator_menus.json").read_text())["operators"]
        documented_ids = {row["iso"] for row in rows}
        self.assertLessEqual(documented_ids, market_ids)
        doc = (ROOT / "docs/biopay.md").read_text()
        self.assertIn(f"All {len(market_ids)} markets remain selectable.", doc)
        self.assertIn(f"in {len(documented_ids)} markets ({len(rows)} operator rows).", doc)
        self.assertIn("docs/biopay.md#catalog-gaps", (ROOT / "README.md").read_text())

    def test_retired_apps_and_deployment_routes_are_absent(self):
        for path in (
            "apps", "services", "landing", "cloudflare", "firebase.json",
            "supabase/config.toml", "supabase/migrations", "supabase/functions",
            "docs/drive-imports", "assets/utility/momo_worksheet.json",
        ):
            with self.subTest(path=path):
                self.assertFalse((ROOT / path).exists())
        workflows = {path.name for path in (ROOT / ".github/workflows").iterdir()}
        self.assertEqual(workflows, {"utility-checks.yml"})

    def test_android_only_launches_the_dialer_and_disables_backups(self):
        app = ET.parse(ROOT / "android/app/src/main/AndroidManifest.xml").getroot()
        self.assertEqual([p.get(ANDROID + "name") for p in app.findall("uses-permission")],
                         ["android.permission.INTERNET"])
        self.assertEqual(app.find("application").get(ANDROID + "allowBackup"), "false")
        receiver = app.find("application/receiver")
        self.assertEqual(receiver.get(ANDROID + "name"),
                         "androidx.profileinstaller.ProfileInstallReceiver")
        self.assertEqual(receiver.get("{http://schemas.android.com/tools}node"), "remove")
        activity = (ROOT / "android/app/src/main/kotlin/rw/mobi/app/MainActivity.kt").read_text()
        self.assertIn("Intent.ACTION_DIAL", activity)
        self.assertNotIn("ACTION_CALL", activity)
        self.assertNotIn("sendUssdRequest", activity)
        signing = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertNotIn('getByName("debug")', signing)
        self.assertIn("distributionSha256Sum=", (ROOT / "android/gradle/wrapper/gradle-wrapper.properties").read_text())

    def test_ios_no_legacy_permission_prompts_or_link_handlers(self):
        with (ROOT / "ios/Runner/Info.plist").open("rb") as f:
            info = plistlib.load(f)
        with (ROOT / "ios/Runner/Runner.entitlements").open("rb") as f:
            entitlements = plistlib.load(f)
        self.assertEqual(entitlements, {})
        self.assertFalse({"CFBundleURLTypes", "NSCameraUsageDescription",
                          "NSFaceIDUsageDescription", "NSLocationWhenInUseUsageDescription",
                          "NSLocationAlwaysAndWhenInUseUsageDescription"} & info.keys())
        scene = info["UIApplicationSceneManifest"]["UISceneConfigurations"]
        cls = scene["UIWindowSceneSessionRoleApplication"][0]["UISceneDelegateClassName"]
        self.assertEqual(cls, "$(PRODUCT_MODULE_NAME).MobioSceneDelegate")
        source = (ROOT / "ios/Runner/AppDelegate.swift").read_text()
        self.assertIn("class MobioSceneDelegate: FlutterSceneDelegate", source)
        config = (ROOT / "ios/Runner.xcodeproj/project.pbxproj").read_text()
        pods = (ROOT / "ios/Podfile.lock").read_text()
        self.assertNotIn("FlutterGeneratedPluginSwiftPackage", config)
        self.assertNotIn("APS_ENVIRONMENT", config)
        self.assertNotIn("Firebase", pods)
        self.assertNotIn("camera_avfoundation", pods)

    def test_native_launch_assets_have_no_obsolete_copies(self):
        android = ROOT / "android/app/src/main/res"
        for d in ("drawable-v21", "drawable-night-v21"):
            self.assertFalse((android / d).exists())
        assets = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
        images = json.loads((assets / "Contents.json").read_text())["images"]
        named = {entry["filename"] for entry in images if "filename" in entry}
        self.assertEqual(named, {asset.name for asset in assets.glob("*.png")})

    def test_each_design_token_has_one_public_implementation(self):
        package = ROOT / "packages/design-system/lib"
        self.assertFalse((package / "src/theme").exists())
        for theme in (package / "theme").glob("*.dart"):
            self.assertNotIn("../src/theme", theme.read_text())

    def test_web_listing_describes_only_utility(self):
        manifest = json.loads((ROOT / "web/manifest.json").read_text())
        self.assertEqual(manifest["name"], "Mobio")
        self.assertEqual(manifest["categories"], ["travel", "utilities"])
        self.assertNotIn("administration", manifest["description"])
        for icon in manifest["icons"]:
            self.assertTrue((ROOT / "web" / icon["src"]).is_file())
