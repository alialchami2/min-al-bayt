import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var mapsReady = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MinAlBaytMaps") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "min_al_bayt/google_maps", binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "configure", let key = call.arguments as? String, !key.isEmpty else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self else {
        result(false)
        return
      }
      if !self.mapsReady {
        self.mapsReady = GMSServices.provideAPIKey(key)
      }
      result(self.mapsReady)
    }
  }
}
