import Flutter
import UIKit

/// iOS stub: Apple Music HLS decryption is Android-only for now.
public class AppleMusicStreamPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "cy_shine_music/apple_music_stream",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(AppleMusicStreamPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "prepare":
      result(FlutterError(
        code: "APPLE_STREAM",
        message: "Apple Music 播放暂不支持 iOS",
        details: nil))
    case "release":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
