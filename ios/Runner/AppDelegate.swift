import Flutter
import UIKit

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  private var appIconChannel: FlutterMethodChannel?
  private var appIconHandler: AppIconMethodHandler?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let didFinishLaunching = super.application(
      application, didFinishLaunchingWithOptions: launchOptions
    )

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "d_day_display/app_icon", binaryMessenger: controller.binaryMessenger
      )
      let handler = AppIconMethodHandler()
      channel.setMethodCallHandler(handler.handle)
      appIconChannel = channel
      appIconHandler = handler
    }

    return didFinishLaunching
  }
}

protocol AppIconApplication: AnyObject {
  var alternateIconName: String? { get }
  var supportsAlternateIcons: Bool { get }
  var applicationState: UIApplication.State { get }

  func setAlternateIconName(
    _ alternateIconName: String?, completionHandler: ((Error?) -> Void)?
  )
}

extension UIApplication: AppIconApplication {}

/// The app chooses from bundled icons; UIKit owns the change and its alert.
final class AppIconMethodHandler {
  private static let allowedNames = Set((1...25).map { String(format: "ChristmasDay%02d", $0) })
  private let application: AppIconApplication
  private var isUpdating = false

  init(application: AppIconApplication = UIApplication.shared) {
    self.application = application
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if Thread.isMainThread {
      handleOnMain(call, result: result)
    } else {
      DispatchQueue.main.async { self.handleOnMain(call, result: result) }
    }
  }

  private func handleOnMain(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getIconName":
      result(application.alternateIconName)
    case "setIconName":
      guard let arguments = call.arguments as? [String: Any],
        let rawName = arguments["name"], rawName is NSNull || rawName is String
      else {
        result(FlutterError(
          code: "invalid_arguments", message: "Provide a string or null in name.", details: nil
        ))
        return
      }

      let name = rawName as? String
      guard name == nil || Self.allowedNames.contains(name!) else {
        result(FlutterError(
          code: "unsupported_icon_name", message: "Unknown bundled app icon.", details: name
        ))
        return
      }
      guard application.applicationState == .active else {
        result(FlutterError(
          code: "app_not_active", message: "Change app icons only while the app is active.", details: nil
        ))
        return
      }
      guard application.supportsAlternateIcons else {
        result(FlutterError(
          code: "alternate_icons_unavailable", message: "This app cannot change its icon.", details: nil
        ))
        return
      }
      guard !isUpdating else {
        result(FlutterError(
          code: "icon_update_in_progress", message: "An icon change is already in progress.", details: nil
        ))
        return
      }
      guard application.alternateIconName != name else {
        result(nil)
        return
      }

      isUpdating = true
      application.setAlternateIconName(name) { error in
        // UIKit may complete on a background queue. Flutter results and state
        // stay on the main queue, and a failed change remains retryable.
        DispatchQueue.main.async {
          self.isUpdating = false
          if let error = error {
            result(FlutterError(
              code: "icon_update_failed", message: error.localizedDescription,
              details: (error as NSError).code
            ))
          } else {
            result(nil)
          }
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
