// WindowServer observer for macos_audience_probe.py. Only sample a window
// owned by the probe's child, without saving any screen content to disk.
import AppKit
import ScreenCaptureKit

func sample(_ id: CGWindowID, pid: pid_t) async throws -> [Int] {
    guard #available(macOS 14, *), CGPreflightScreenCaptureAccess() else {
        fputs("Pixel checks require macOS 14 and Screen Recording access\n", stderr)
        exit(1)
    }
    let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
    guard let window = content.windows.first(where: {
        $0.windowID == id && $0.owningApplication?.processID == pid
    }) else { return [] }
    let filter = SCContentFilter(desktopIndependentWindow: window)
    let config = SCStreamConfiguration()
    config.showsCursor = false
    config.colorSpaceName = CGColorSpace.sRGB
    config.pixelFormat = kCVPixelFormatType_32BGRA
    config.width = 160
    config.height = 100
    let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
    let bitmap = NSBitmapImageRep(cgImage: image)
    // Sample the sRGB components directly. NSColor can apply a second
    // display-profile conversion, making the same frame fail on a P3 screen.
    var pixel = [Int](repeating: 0, count: bitmap.samplesPerPixel)
    bitmap.getPixel(&pixel, atX: image.width / 2, y: image.height * 2 / 3)
    return Array(pixel.dropFirst(bitmap.bitmapFormat.contains(.alphaFirst) ? 1 : 0).prefix(3))
}

guard CommandLine.arguments.count >= 2, let pid = pid_t(CommandLine.arguments[1]), pid > 0 else {
    fputs("Expected the process ID of the test child\n", stderr)
    exit(1)
}
let screens = NSScreen.screens.compactMap {
    ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
}
let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
var result: [String: Any] = ["screens": screens, "visible": false]
for window in windows {
    guard window[kCGWindowOwnerPID as String] as? pid_t == pid,
          let id = window[kCGWindowNumber as String] as? CGWindowID,
          let bounds = window[kCGWindowBounds as String] as? NSDictionary,
          let rect = CGRect(dictionaryRepresentation: bounds),
          rect.width > 1, rect.height > 1 else { continue }
    result["visible"] = true
    if let target = screens.first(where: { CGDisplayBounds($0) == rect }) {
        result["covered"] = target
        if CommandLine.arguments.contains("--pixels") {
            result["rgb"] = try await sample(id, pid: pid)
        }
        break
    }
}
print(String(decoding: try JSONSerialization.data(withJSONObject: result), as: UTF8.self))
