import AVFoundation
import Flutter
import UIKit

/// iOS backend for bass_player, backed by AVPlayer.
/// Equalizer / GrooveShift are accepted as no-ops on iOS.
public class BassPlayerPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  private var player: AVPlayer?
  private var item: AVPlayerItem?
  private var eventSink: FlutterEventSink?
  private var timeObserver: Any?
  private var statusObservation: NSKeyValueObservation?
  private var bufferObservation: NSKeyValueObservation?
  private var playing = false
  private var state = "idle"
  private var volume: Float = 1.0
  private var seq = 0

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = BassPlayerPlugin()
    let methods = FlutterMethodChannel(
      name: "com.cyshine.music/bass_player/methods",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methods)
    let events = FlutterEventChannel(
      name: "com.cyshine.music/bass_player/events",
      binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance)
  }

  public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }

  public func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func snapshot(event: String? = nil) -> [String: Any] {
    seq += 1
    var map: [String: Any] = [
      "playing": playing,
      "processingState": state,
      "positionMs": Int((player?.currentTime().seconds ?? 0).isFinite ? (player?.currentTime().seconds ?? 0) * 1000 : 0),
      "bufferedPositionMs": bufferedMs(),
      "snapshotSeq": seq,
      "networkAvailable": true,
    ]
    if let d = item?.duration.seconds, d.isFinite, d > 0 {
      map["durationMs"] = Int(d * 1000)
    }
    if let event { map["event"] = event }
    return map
  }

  private func bufferedMs() -> Int {
    guard let range = item?.loadedTimeRanges.first?.timeRangeValue else { return 0 }
    let end = CMTimeGetSeconds(range.start) + CMTimeGetSeconds(range.duration)
    return end.isFinite ? Int(end * 1000) : 0
  }

  private func emit(_ event: String? = nil) {
    eventSink?(snapshot(event: event))
  }

  private func teardownItem() {
    if let obs = timeObserver, let p = player { p.removeTimeObserver(obs) }
    timeObserver = nil
    statusObservation?.invalidate(); statusObservation = nil
    bufferObservation?.invalidate(); bufferObservation = nil
    NotificationCenter.default.removeObserver(self)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "initialize":
      result(["version": "AVPlayer", "fxVersion": "none", "plugins": [String: String]()])
    case "load":
      guard let uri = args["uri"] as? String, let url = URL(string: uri) else {
        result(FlutterError(code: "BASS_-1", message: "invalid uri", details: ["operation": "load"]))
        return
      }
      teardownItem()
      state = "loading"; playing = false
      let headers = args["headers"] as? [String: String] ?? [:]
      let asset: AVURLAsset
      if url.isFileURL || headers.isEmpty {
        asset = AVURLAsset(url: url)
      } else {
        asset = AVURLAsset(url: url, options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
      }
      let newItem = AVPlayerItem(asset: asset)
      item = newItem
      if player == nil {
        player = AVPlayer(playerItem: newItem)
      } else {
        player?.replaceCurrentItem(with: newItem)
      }
      player?.volume = volume
      player?.automaticallyWaitsToMinimizeStalling = true
      statusObservation = newItem.observe(\.status, options: [.new]) { [weak self] it, _ in
        guard let self else { return }
        DispatchQueue.main.async {
          switch it.status {
          case .readyToPlay:
            if self.state == "loading" || self.state == "buffering" { self.state = "ready" }
            self.emit()
          case .failed:
            self.state = "error"; self.playing = false
            var map = self.snapshot(event: "error")
            map["errorCode"] = -1
            map["errorMessage"] = it.error?.localizedDescription ?? "load failed"
            map["operation"] = "load"
            self.eventSink?(map)
          default: break
          }
        }
      }
      bufferObservation = newItem.observe(\.isPlaybackBufferEmpty, options: [.new]) { [weak self] it, _ in
        guard let self else { return }
        DispatchQueue.main.async {
          if it.isPlaybackBufferEmpty && self.playing { self.state = "buffering" }
          else if self.state == "buffering" { self.state = "ready" }
          self.emit()
        }
      }
      NotificationCenter.default.addObserver(
        self, selector: #selector(didFinish),
        name: .AVPlayerItemDidPlayToEndTime, object: newItem)
      timeObserver = player?.addPeriodicTimeObserver(
        forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main
      ) { [weak self] _ in self?.emit() }
      // Resolve duration when available, but don't block load forever.
      asset.loadValuesAsynchronously(forKeys: ["duration"]) { [weak self] in
        DispatchQueue.main.async { self?.emit() }
      }
      result(snapshot())
    case "play":
      player?.play(); playing = true
      if state == "completed" { player?.seek(to: .zero) }
      if state != "loading" { state = "ready" }
      result(snapshot())
    case "pause":
      player?.pause(); playing = false
      result(snapshot())
    case "stop":
      player?.pause(); playing = false; state = "idle"
      player?.seek(to: .zero)
      result(snapshot())
    case "seek":
      let ms = (args["positionMs"] as? NSNumber)?.doubleValue ?? 0
      player?.seek(to: CMTime(seconds: ms / 1000, preferredTimescale: 600),
                   toleranceBefore: .zero, toleranceAfter: .zero)
      if state == "completed" { state = "ready" }
      result(snapshot())
    case "setVolume":
      volume = Float((args["volume"] as? NSNumber)?.doubleValue ?? 1)
      player?.volume = volume
      result(snapshot())
    case "setEqualizer", "setGrooveShift", "setGrooveShiftNext",
         "confirmGrooveShift", "cancelGrooveShift", "setDiagnosticRecording":
      result(snapshot())
    case "dispose":
      teardownItem()
      player?.pause(); player = nil; item = nil
      playing = false; state = "idle"
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @objc private func didFinish() {
    playing = false; state = "completed"
    emit()
  }
}
