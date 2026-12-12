import CoreAudio
import CoreMedia
import FlutterMacOS
import ScreenCaptureKit

/// Systeemgeluid via ScreenCaptureKit (#2518). `describe` vraagt niets.
/// `open` is de enige weg die het schermopnamevenster mag tonen. Video
/// wordt weggegooid; het eigen proces telt niet mee, anders neemt de
/// presentatie-doorvoer zichzelf op.
@available(macOS 13.0, *)
final class SystemCapture: NSObject, FlutterStreamHandler, SCStreamOutput,
  SCStreamDelegate
{
  static let shared = SystemCapture()

  private var eventSink: FlutterEventSink?
  private var stream: SCStream?
  private var running = false
  private var startup: Task<Void, Never>?
  private let queue = DispatchQueue(label: "ocideck.system-capture")

  func register(messenger: FlutterBinaryMessenger) {
    let methods = FlutterMethodChannel(
      name: "ocideck/system_capture", binaryMessenger: messenger)
    let events = FlutterEventChannel(
      name: "ocideck/system_capture_pcm", binaryMessenger: messenger)
    events.setStreamHandler(self)
    methods.setMethodCallHandler { [weak self] call, result in
      guard let self else { return }
      switch call.method {
      case "describe":
        result(self.describe())
      case "open":
        self.open(result: result)
      case "stop":
        self.stopCapture()
        result(nil)
      case "freeBytes":
        let args = call.arguments as? [String: Any]
        result(self.freeBytes(args?["path"] as? String))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  func onListen(
    withArguments arguments: Any?,
    eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    stopCapture()
    return nil
  }

  private func describe() -> [String: Any] {
    [
      "availability": "tryAfterPermission",
      "inputs": [] as [Any],
    ]
  }

  private func open(result: @escaping FlutterResult) {
    if running || startup != nil {
      result(
        FlutterError(
          code: "sourceUnavailable",
          message: "systeemgeluid is al open",
          details: nil))
      return
    }
    let granted =
      CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess()
    if !granted {
      result(
        FlutterError(
          code: "permissionDenied",
          message: "toestemming voor systeemgeluid geweigerd",
          details: nil))
      return
    }
    startup = Task { @MainActor in
      defer { self.startup = nil }
      do {
        try await self.begin(result: result)
      } catch {
        self.stopCapture()
        result(
          FlutterError(
            code: "sourceUnavailable",
            message: "systeemgeluid openen mislukt",
            details: nil))
      }
    }
  }

  private func begin(result: @escaping FlutterResult) async throws {
    let content = try await SCShareableContent.excludingDesktopWindows(
      false, onScreenWindowsOnly: true)
    try Task.checkCancellation()
    guard let display = content.displays.first else {
      throw CocoaError(.fileNoSuchFile)
    }
    let filter = SCContentFilter(display: display, excludingWindows: [])
    let config = SCStreamConfiguration()
    config.capturesAudio = true
    config.excludesCurrentProcessAudio = true
    config.sampleRate = 48_000
    config.channelCount = 2
    config.width = 2
    config.height = 2
    config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
    config.showsCursor = false
    let stream = SCStream(filter: filter, configuration: config, delegate: self)
    try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
    try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
    self.stream = stream
    try await stream.startCapture()
    if Task.isCancelled {
      try? await stream.stopCapture()
      throw CancellationError()
    }
    running = true
    result(["sampleRate": 48000, "channels": 2])
  }

  func stream(
    _ stream: SCStream,
    didOutputSampleBuffer sample: CMSampleBuffer,
    of type: SCStreamOutputType
  ) {
    guard type == .audio, CMSampleBufferDataIsReady(sample) else {
      return
    }
    guard CMSampleBufferGetNumSamples(sample) > 0 else { return }
    let pcm = interleavedS16(sample)
    DispatchQueue.main.async { [weak self] in
      guard let self, self.running, self.stream === stream else { return }
      if let pcm {
        self.eventSink?(FlutterStandardTypedData(bytes: pcm))
      } else {
        self.end(cause: "sourceLost")
      }
    }
  }

  func stream(_ stream: SCStream, didStopWithError error: Error) {
    DispatchQueue.main.async { [weak self] in
      guard let self, self.stream === stream else { return }
      if self.running {
        self.end(cause: "sourceLost")
      } else {
        self.stopCapture()
      }
    }
  }

  private func end(cause: String) {
    guard running else { return }
    eventSink?(["event": "ended", "cause": cause])
    stopCapture()
  }

  private func stopCapture() {
    startup?.cancel()
    let stream = self.stream
    self.stream = nil
    running = false
    stream?.stopCapture()
  }

  private func freeBytes(_ path: String?) -> Int? {
    let url = URL(fileURLWithPath: path ?? NSTemporaryDirectory(), isDirectory: true)
    let values = try? url.resourceValues(forKeys: [
      .volumeAvailableCapacityForImportantUsageKey
    ])
    if let bytes = values?.volumeAvailableCapacityForImportantUsage {
      return Int(bytes)
    }
    return nil
  }

  private func interleavedS16(_ sample: CMSampleBuffer) -> Data? {
    guard let format = CMSampleBufferGetFormatDescription(sample),
      let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(format)
    else { return nil }
    let desc = asbd.pointee
    let frames = CMSampleBufferGetNumSamples(sample)
    let channels = Int(desc.mChannelsPerFrame)
    guard frames > 0, channels == 2, desc.mSampleRate == 48_000,
      desc.mFormatID == kAudioFormatLinearPCM,
      desc.mFormatFlags & kAudioFormatFlagIsBigEndian == 0
    else { return nil }
    let flags = desc.mFormatFlags
    let planar = flags & kAudioFormatFlagIsNonInterleaved != 0
    let floats = flags & kAudioFormatFlagIsFloat != 0
    let bits = Int(desc.mBitsPerChannel)
    guard (floats && bits == 32)
      || (!floats && bits == 16 && flags & kAudioFormatFlagIsSignedInteger != 0)
    else { return nil }
    let stride = planar ? 1 : channels
    guard Int(desc.mBytesPerFrame) == stride * (bits / 8) else { return nil }

    return try? sample.withAudioBufferList { buffers, _ -> Data? in
      guard buffers.count == (planar ? channels : 1) else { return nil }
      var pcm = Data(count: frames * channels * MemoryLayout<Int16>.size)
      let valid = pcm.withUnsafeMutableBytes { raw -> Bool in
        let dst = raw.bindMemory(to: Int16.self)
        for channel in 0..<channels {
          let buffer = buffers[planar ? channel : 0]
          guard Int(buffer.mNumberChannels) == stride,
            Int(buffer.mDataByteSize) >= frames * Int(desc.mBytesPerFrame),
            let data = buffer.mData
          else { return false }
          let src = UnsafeRawPointer(data)
          let offset = planar ? 0 : channel
          for frame in 0..<frames {
            let index = frame * stride + offset
            if floats {
              let value = src.loadUnaligned(fromByteOffset: index * 4, as: Float.self)
              dst[frame * channels + channel] =
                value.isFinite ? Int16(max(-1, min(1, value)) * 32767) : 0
            } else {
              dst[frame * channels + channel] =
                src.loadUnaligned(fromByteOffset: index * 2, as: Int16.self)
            }
          }
        }
        return true
      }
      return valid ? pcm : nil
    }
  }
}
