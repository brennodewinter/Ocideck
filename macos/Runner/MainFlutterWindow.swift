import Cocoa
import FlutterMacOS
import desktop_multi_window

class MainFlutterWindow: NSWindow {
  private var shortcutChannel: FlutterMethodChannel?
  private var shortcutMonitor: Any?

  override func awakeFromNib() {
    pointDartcvAtBundledFramework()
    isRestorable = false

    let project = FlutterDartProject()
    let launchArgs = Array(ProcessInfo.processInfo.arguments.dropFirst())
    // Het beamer-kindproces (#3653) krijgt `multi_window sock <poort> <token>`
    // mee — argv bereikt Dart alleen via dartEntrypointArguments; zonder dit
    // startte het kind een volledige tweede app in plaats van het
    // publieksvenster.
    if launchArgs.count > 1 && launchArgs[0] == "multi_window"
      && launchArgs[1] == "sock"
    {
      project.dartEntrypointArguments = launchArgs
    }
    let flutterViewController = FlutterViewController(project: project)
    // Keep hover events flowing while this window is not key (e.g. when a
    // dialog or the beamer window is in front): otherwise an element that was
    // hovered when the window lost key status keeps its hover styling because
    // the matching exit event is never delivered.
    flutterViewController.mouseTrackingMode = .inActiveApp
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Bridge macOS "open document" events to Flutter. Registered only on the
    // main window's engine, not on audience/beamer sub-windows.
    OpenFileHandler.shared.register(messenger: flutterViewController.engine.binaryMessenger)
    MicCapture.shared.register(messenger: flutterViewController.engine.binaryMessenger)
    if #available(macOS 13.0, *) {
      SystemCapture.shared.register(
        messenger: flutterViewController.engine.binaryMessenger)
    }
    ClipboardHtmlHandler.shared.register(
      messenger: flutterViewController.engine.binaryMessenger)
    let windowChannel = FlutterMethodChannel(
      name: "ocideck/window", binaryMessenger: flutterViewController.engine.binaryMessenger)
    windowChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "getPresentationDisplays" else {
        return result(FlutterMethodNotImplemented)
      }
      let screens = NSScreen.screens
      let screenNumber = NSDeviceDescriptionKey("NSScreenNumber")
      let top = screens.first?.frame.maxY ?? 0
      let displays: [[String: Any]] = screens.compactMap { screen in
        guard let id = screen.deviceDescription[screenNumber] as? NSNumber else { return nil }
        let frame = screen.frame
        return ["id": id.stringValue, "x": frame.minX, "y": top - frame.maxY,
                "width": frame.width, "height": frame.height]
      }
      let presenter = self?.screen?.deviceDescription[screenNumber] as? NSNumber
      result(["displays": displays, "presenter": presenter?.stringValue as Any? ?? NSNull()])
    }
    let trashChannel = FlutterMethodChannel(
      name: "ocideck/trash", binaryMessenger: flutterViewController.engine.binaryMessenger)
    trashChannel.setMethodCallHandler { call, result in
      guard call.method == "recycle" else {
        return result(FlutterMethodNotImplemented)
      }
      guard let path = (call.arguments as? [String: Any])?["path"] as? String,
        path.hasPrefix("/"), !path.contains("\0")
      else {
        return result(FlutterError(code: "invalid_path", message: nil, details: nil))
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let url = URL(fileURLWithPath: path)
        let moved = (try? FileManager.default.trashItem(at: url, resultingItemURL: nil)) != nil
        DispatchQueue.main.async { result(moved) }
      }
    }
    let buildChannel = FlutterMethodChannel(
      name: "ocideck/build", binaryMessenger: flutterViewController.engine.binaryMessenger)
    buildChannel.setMethodCallHandler { call, result in
      guard call.method == "sourceRevision" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let url = Bundle.main.url(forResource: "ocideck-source-revision", withExtension: "txt"),
        let stamp = try? String(contentsOf: url, encoding: .utf8)
      else {
        result(nil)
        return
      }
      let revision = stamp.trimmingCharacters(in: .whitespacesAndNewlines)
      result(revision.isEmpty ? nil : revision)
    }
    shortcutChannel = FlutterMethodChannel(
      name: "ocideck/shortcuts",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    // Een Flutter-tekstveld als first responder kan Ctrl+H al als Backspace
    // verwerken vóór NSWindow.sendEvent. De lokale monitor zit vóór die
    // responderketen en geldt alleen voor dit hoofdvenster.
    shortcutMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) {
      [weak self] event in
      guard let self, event.window === self, isFindReplaceShortcut(event) else {
        return event
      }
      self.shortcutChannel?.invokeMethod("findReplace", arguments: nil)
      return nil
    }

    // Register the app's plugins in every sub-window (e.g. the audience/beamer
    // window) too, so video_player, image loading, etc. work there as well.
    FlutterMultiWindowPlugin.setOnWindowCreatedCallback { controller in
      RegisterGeneratedPlugins(registry: controller)
    }

    super.awakeFromNib()
  }

  override func close() {
    if let shortcutMonitor {
      NSEvent.removeMonitor(shortcutMonitor)
      self.shortcutMonitor = nil
    }
    super.close()
    DispatchQueue.main.async {
      NSApp.terminate(nil)
    }
  }

  /// Tells `dartcv4` (behind `opencv_core`) where the OpenCV binary actually is.
  ///
  /// On macOS the OpenCV symbols ship as `DartCvMacOS.framework`, but the
  /// package first tries `dlopen("libdartcv.dylib")` — a file that does not
  /// exist in a Flutter bundle. That call fails, the package prints a long
  /// "Error loading libdartcv.dylib ... fallback to process" block, and only
  /// then falls back to `DynamicLibrary.process()`, which does work. The result
  /// is a scary-looking error on every run that means nothing, which is exactly
  /// the kind of noise that trains you to skim past real errors.
  ///
  /// `DARTCV_LIB_PATH` is the package's own override, read before the fallback
  /// path is built, so pointing it at the framework binary inside our bundle
  /// makes the first attempt succeed and the message never appear. Must run
  /// before the Flutter engine starts: Dart caches `Platform.environment` on
  /// first access, and the VM boots with the FlutterViewController below.
  private func pointDartcvAtBundledFramework() {
    guard let frameworks = Bundle.main.privateFrameworksPath,
      let framework = Bundle(path: "\(frameworks)/DartCvMacOS.framework"),
      let binary = framework.executablePath
    else { return }

    // Overwrite = 0: an externally set DARTCV_LIB_PATH stays authoritative, so
    // pointing the app at a custom OpenCV build keeps working.
    setenv("DARTCV_LIB_PATH", binary, 0)
  }
}

/// AppKit maakt van Ctrl+H een verwijderteken voordat Flutter de letter of de
/// modifier nog ziet. Op vensterniveau zijn de oorspronkelijke toetscode en
/// control-vlag er wel. Een gewone Backspace heeft `\u{7f}`, niet `\u{8}`.
func isFindReplaceShortcut(_ event: NSEvent) -> Bool {
  guard event.type == .keyDown else { return false }
  let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
  guard flags.contains(.control),
    !flags.contains(.command),
    !flags.contains(.option),
    !flags.contains(.shift)
  else { return false }
  return event.keyCode == 4 || event.characters == "\u{8}"
}
