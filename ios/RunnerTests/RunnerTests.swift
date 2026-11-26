import Flutter
import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  func testUtilityUsesFlutterSceneWithoutLegacyAppLinks() throws {
    let bundle = Bundle(for: AppDelegate.self)
    let scene = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "UIApplicationSceneManifest")
      as? [String: Any])
    let roles = try XCTUnwrap(scene["UISceneConfigurations"] as? [String: [[String: Any]]])
    let entry = try XCTUnwrap(roles["UIWindowSceneSessionRoleApplication"]?.first)
    let delegate = try XCTUnwrap(entry["UISceneDelegateClassName"] as? String)
    XCTAssertTrue(delegate.hasSuffix(".MobioSceneDelegate"))
    XCTAssertTrue(NSClassFromString(delegate) == MobioSceneDelegate.self)
    for key in ["CFBundleURLTypes", "NSCameraUsageDescription", "NSFaceIDUsageDescription",
                "NSLocationWhenInUseUsageDescription", "NSLocationAlwaysAndWhenInUseUsageDescription"] {
      XCTAssertNil(bundle.object(forInfoDictionaryKey: key), key)
    }
  }
}
