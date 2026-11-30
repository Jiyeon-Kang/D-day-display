import Flutter
import UIKit
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  func testInstalledAppHasTheApprovedFixedHomeScreenName() {
    XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "Christmas Tree")
  }

  func testCompiledPhoneAndPadIconsIncludeEveryDateAndLoadTheirImages() throws {
    let expectedNames = Set((1...25).map { String(format: "ChristmasDay%02d", $0) })
    // NSBundle resolves device-qualified keys, and UIImage(named:) filters out
    // iPad-only PNGs on an iPhone test host. Inspect the shipped plist and PNGs
    // directly so this test validates both device families on either host.
    let plistURL = Bundle.main.bundleURL.appendingPathComponent("Info.plist")
    let info = try XCTUnwrap(
      PropertyListSerialization.propertyList(from: Data(contentsOf: plistURL), format: nil)
        as? [String: Any]
    )
    let pngURLs = try FileManager.default.contentsOfDirectory(
      at: Bundle.main.bundleURL, includingPropertiesForKeys: nil
    ).filter { $0.pathExtension == "png" }
    for key in ["CFBundleIcons", "CFBundleIcons~ipad"] {
      guard let icons = info[key] as? [String: Any],
        let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
        let alternates = icons["CFBundleAlternateIcons"] as? [String: [String: Any]]
      else {
        XCTFail("Compiled \(key) must include primary and alternate icon registrations.")
        continue
      }
      XCTAssertEqual(Set(alternates.keys), expectedNames, key)
      for icon in [primary] + Array(alternates.values) {
        guard let files = icon["CFBundleIconFiles"] as? [String], !files.isEmpty else {
          XCTFail("Each \(key) icon needs compiled image files.")
          continue
        }
        for name in files {
          let variants = pngURLs.filter {
            let stem = $0.deletingPathExtension().lastPathComponent
            return stem == name || stem.hasPrefix(name + "@") || stem.hasPrefix(name + "~")
          }
          XCTAssertFalse(variants.isEmpty, "\(key): missing compiled PNG for \(name)")
          for url in variants {
            let image = try XCTUnwrap(UIImage(contentsOfFile: url.path), url.lastPathComponent)
            let pixels = try XCTUnwrap(image.cgImage, url.lastPathComponent)
            XCTAssertGreaterThan(pixels.width, 0, url.lastPathComponent)
            XCTAssertEqual(pixels.width, pixels.height, url.lastPathComponent)
          }
        }
      }
    }
  }

  func testReadsPrimaryAndAlternateIconNames() {
    let application = FakeIconApplication()
    let handler = AppIconMethodHandler(application: application)
    XCTAssertNil(invoke(handler, method: "getIconName"))
    application.alternateIconName = "ChristmasDay25"
    XCTAssertEqual(invoke(handler, method: "getIconName") as? String, "ChristmasDay25")
  }

  func testSwitchesBundledIconsAndRestoresPrimaryOnMainThread() {
    let application = FakeIconApplication()
    let handler = AppIconMethodHandler(application: application)
    XCTAssertNil(invoke(handler, name: "ChristmasDay01"))
    XCTAssertNil(invoke(handler, name: "ChristmasDay25"))
    XCTAssertNil(invoke(handler, name: nil))
    XCTAssertEqual(application.requests.count, 3)
    XCTAssertEqual(application.requests[0], "ChristmasDay01")
    XCTAssertEqual(application.requests[1], "ChristmasDay25")
    XCTAssertNil(application.requests[2])
    XCTAssertTrue(application.wasCalledOnMainThread)
  }

  func testRejectsUnknownNamesAndMalformedArgumentsWithoutChangingTheIcon() {
    let application = FakeIconApplication()
    let handler = AppIconMethodHandler(application: application)
    for name in ["ChristmasDay00", "ChristmasDay26", "OtherIcon", "../AppIcon"] {
      XCTAssertEqual((invoke(handler, name: name) as? FlutterError)?.code, "unsupported_icon_name")
    }
    for arguments in [[:], ["name": 25], ["other": "ChristmasDay01"]] as [[String: Any]] {
      let error = invoke(handler, method: "setIconName", arguments: arguments) as? FlutterError
      XCTAssertEqual(error?.code, "invalid_arguments")
    }
    XCTAssertTrue(application.requests.isEmpty)
  }

  func testDoesNotRequestAnIconChangeWhileInactiveOrUnsupported() {
    let application = FakeIconApplication()
    let handler = AppIconMethodHandler(application: application)
    application.applicationState = .inactive
    XCTAssertEqual((invoke(handler, name: "ChristmasDay01") as? FlutterError)?.code, "app_not_active")
    application.applicationState = .background
    XCTAssertEqual((invoke(handler, name: "ChristmasDay01") as? FlutterError)?.code, "app_not_active")
    application.applicationState = .active
    application.supportsAlternateIcons = false
    XCTAssertEqual(
      (invoke(handler, name: "ChristmasDay01") as? FlutterError)?.code, "alternate_icons_unavailable"
    )
    XCTAssertTrue(application.requests.isEmpty)
  }

  func testAnAlreadySelectedIconDoesNotTriggerAnotherSystemChange() {
    let application = FakeIconApplication()
    application.alternateIconName = "ChristmasDay25"
    let handler = AppIconMethodHandler(application: application)
    XCTAssertNil(invoke(handler, name: "ChristmasDay25"))
    XCTAssertTrue(application.requests.isEmpty)
  }

  func testAPlatformFailureIsReportedAndCanBeRetried() {
    let application = FakeIconApplication()
    let handler = AppIconMethodHandler(application: application)
    application.completionError = NSError(domain: "IconTest", code: 42)
    let error = invoke(handler, name: "ChristmasDay25") as? FlutterError
    XCTAssertEqual(error?.code, "icon_update_failed")
    XCTAssertEqual(error?.details as? Int, 42)
    XCTAssertNil(application.alternateIconName)
    application.completionError = nil
    XCTAssertNil(invoke(handler, name: "ChristmasDay25"))
    XCTAssertEqual(application.alternateIconName, "ChristmasDay25")
    XCTAssertEqual(application.requests.count, 2)
  }

  func testWaitsForUIKitCompletionAndRejectsOverlappingRequests() {
    let application = FakeIconApplication()
    application.completesImmediately = false
    let handler = AppIconMethodHandler(application: application)
    let firstCompleted = expectation(description: "First request completes after UIKit")
    let secondRejected = expectation(description: "Overlapping request is rejected")
    DispatchQueue.main.async {
      var hasCompleted = false
      handler.handle(FlutterMethodCall(methodName: "setIconName", arguments: ["name": "ChristmasDay01"])) {
        XCTAssertNil($0)
        hasCompleted = true
        firstCompleted.fulfill()
      }
      XCTAssertFalse(hasCompleted)
      handler.handle(FlutterMethodCall(methodName: "setIconName", arguments: ["name": "ChristmasDay25"])) {
        XCTAssertEqual(($0 as? FlutterError)?.code, "icon_update_in_progress")
        secondRejected.fulfill()
      }
      application.completePendingChange()
    }
    wait(for: [firstCompleted, secondRejected], timeout: 2)
    XCTAssertEqual(application.requests.count, 1)
  }

  private func invoke(_ handler: AppIconMethodHandler, name: String?) -> Any? {
    invoke(handler, method: "setIconName", arguments: ["name": name as Any? ?? NSNull()])
  }

  private func invoke(
    _ handler: AppIconMethodHandler, method: String, arguments: Any? = nil
  ) -> Any? {
    let completed = expectation(description: "Method result")
    var response: Any?
    handler.handle(FlutterMethodCall(methodName: method, arguments: arguments)) {
      response = $0
      XCTAssertTrue(Thread.isMainThread)
      completed.fulfill()
    }
    wait(for: [completed], timeout: 2)
    return response
  }
}

private final class FakeIconApplication: AppIconApplication {
  var alternateIconName: String?
  var supportsAlternateIcons = true
  var applicationState = UIApplication.State.active
  var requests: [String?] = []
  var wasCalledOnMainThread = true
  var completionError: Error?
  var completesImmediately = true
  private var pendingCompletion: ((Error?) -> Void)?
  private var pendingName: String?

  func setAlternateIconName(_ alternateIconName: String?, completionHandler: ((Error?) -> Void)?) {
    wasCalledOnMainThread = wasCalledOnMainThread && Thread.isMainThread
    requests.append(alternateIconName)
    pendingName = alternateIconName
    pendingCompletion = completionHandler
    if completesImmediately { completePendingChange() }
  }

  func completePendingChange() {
    if completionError == nil { alternateIconName = pendingName }
    let completion = pendingCompletion
    pendingCompletion = nil
    completion?(completionError)
  }
}
