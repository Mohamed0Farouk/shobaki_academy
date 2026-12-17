import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var securityChannel: FlutterMethodChannel?

  private static var isScreenCaptured: Bool {
    if let windowScene = UIApplication.shared.connectedScenes
      .compactMap({ $0 as? UIWindowScene })
      .first(where: {
        $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive
      })
    {
      return windowScene.screen.isCaptured
    }
    return UIScreen.main.isCaptured
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "shobaki/security",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    securityChannel = channel

    channel.setMethodCallHandler { call, result in
      let captured = Self.isScreenCaptured
      switch call.method {
      case "isRecordingDetected":
        result(captured)
      case "getDetectedApp":
        result(captured ? "iOS Screen Recording" : "")
      case "getDetectedApps":
        result(captured ? ["iOS Screen Recording"] : [])
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
