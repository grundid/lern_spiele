import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BodyCamera") {
      BodyCamera.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "VoiceEar") {
      VoiceEar.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ScreenAwake") {
      ScreenAwake.register(with: registrar)
    }
  }
}

/// Hält den Bildschirm an, solange ihn noch jemand braucht. Nur auf dem
/// Haupt-Thread benutzen.
enum ScreenAwake {
  private static var holders: Set<String> = []

  static func hold(_ who: String, _ on: Bool) {
    if on { holders.insert(who) } else { holders.remove(who) }
    UIApplication.shared.isIdleTimerDisabled = !holders.isEmpty
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    FlutterMethodChannel(name: "lernspiele/wach", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "hold" else { return result(FlutterMethodNotImplemented) }
        hold("app", call.arguments as? Bool ?? false)
        result(nil)
      }
  }
}
