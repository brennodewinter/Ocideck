// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../../../../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: implemented window_close, window_setFrame and window_coverScreen.
// Modification notice per Apache-2.0 section 4(b); see ../../../../MODIFICATIONS.md.

import Cocoa
import FlutterMacOS
import Foundation

#if SWIFT_PACKAGE
    import DesktopMultiWindowSupport
#endif

typealias WindowId = String

extension WindowId {
    static func generate() -> WindowId {
        return UUID().uuidString
    }
}

class CustomWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(configuration: WindowConfiguration) {
        super.init(
            contentRect: NSRect(x: 10, y: 10, width: 800, height: 600),
            styleMask: [.titled, .resizable], backing: .buffered,
            defer: false)

        self.isReleasedWhenClosed = false
        self.isRestorable = false
    }
}

class FlutterWindow: NSObject, NSWindowDelegate {
    let windowId: WindowId
    let windowArgument: String
    private(set) var window: NSWindow
    private var channel: FlutterMethodChannel?

    private var willBecomeActiveObserver: NSObjectProtocol?
    private var didResignActiveObserver: NSObjectProtocol?
    private var closeObserver: NSObjectProtocol?
    private var screenObserver: NSObjectProtocol?
    private var coveredDisplay: CGDirectDisplayID?
    private var pendingDisplayMove: ((FlutterError?) -> Void)?
    private var continueDisplayMove: (() -> Void)?
    private var fullscreenObservers: [NSObjectProtocol] = []
    private var fullscreenTransitioning = false

    init(windowId: WindowId, windowArgument: String, window: NSWindow) {
        self.windowId = windowId
        self.windowArgument = windowArgument
        self.window = window
        super.init()

        if window.delegate == nil { window.delegate = self }
        let notifications = NotificationCenter.default
        for name in [NSWindow.willEnterFullScreenNotification, NSWindow.willExitFullScreenNotification] {
            fullscreenObservers.append(notifications.addObserver(
                forName: name, object: window, queue: .main
            ) { [weak self] _ in
                self?.fullscreenTransitioning = true
            })
        }
        for name in [NSWindow.didEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            fullscreenObservers.append(notifications.addObserver(
                forName: name, object: window, queue: .main
            ) { [weak self] _ in
                self?.fullscreenTransitioning = false
                // Let AppKit finish dispatching the current Space change first.
                DispatchQueue.main.async { [weak self] in self?.continueDisplayMove?() }
            })
        }

        willBecomeActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.didChangeOcclusionState(notification)
        }

        didResignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.didChangeOcclusionState(notification)
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, let display = self.coveredDisplay else { return }
            if CGDisplayIsOnline(display) == 0 || !NSScreen.screens.contains(where: {
                ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
                    as? NSNumber)?.uint32Value == display
            }) {
                self.window.orderOut(nil)
                self.coveredDisplay = nil
            }
        }

        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [weak self, windowId] _ in
            self?.cancelPendingDisplayMove()
            MultiWindowManager.shared.removeWindow(windowId: windowId)
        }
    }

    deinit {
        cancelPendingDisplayMove()
        fullscreenObservers.forEach { NotificationCenter.default.removeObserver($0) }
        if let willBecomeActiveObserver = willBecomeActiveObserver {
            NotificationCenter.default.removeObserver(willBecomeActiveObserver)
        }
        if let didResignActiveObserver = didResignActiveObserver {
            NotificationCenter.default.removeObserver(didResignActiveObserver)
        }
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let closeObserver = closeObserver {
            NotificationCenter.default.removeObserver(closeObserver)
        }
    }

    @objc func didChangeOcclusionState(_ notification: Notification) {
        if let controller = window.contentViewController as? FlutterViewController {
            controller.engine.handleDidChangeOcclusionState(notification)
        }
    }

    func setChannel(_ channel: FlutterMethodChannel) {
        self.channel = channel
    }

    func notifyWindowEvent(_ event: String, data: [String: Any]) {
        if let channel = channel {
            channel.invokeMethod(event, arguments: data)
        } else {
            debugPrint("Channel not set for window \(windowId), cannot notify event \(event)")
        }
    }

    private func cancelPendingDisplayMove() {
        pendingDisplayMove?(FlutterError(code: "-1", message: "display move cancelled", details: nil))
    }

    func windowDidFailToEnterFullScreen(_ window: NSWindow) {
        fullscreenTransitionFailed()
    }

    func windowDidFailToExitFullScreen(_ window: NSWindow) {
        fullscreenTransitionFailed()
    }

    private func fullscreenTransitionFailed() {
        fullscreenTransitioning = false
        pendingDisplayMove?(FlutterError(code: "-1", message: "fullscreen transition failed", details: nil))
    }

    private func toggleFullscreenForMove() {
        fullscreenTransitioning = true
        window.toggleFullScreen(nil)
    }

    private func movePresenterDisplay(_ args: [String: Any?]?, result: @escaping FlutterResult) {
        cancelPendingDisplayMove()
        let screens = NSScreen.screens
        let identities = screens.map {
            ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?
                .stringValue ?? ""
        }
        guard let presenter = args?["presenterDisplay"] as? String,
            let target = args?["targetDisplay"] as? String,
            let index = audienceDisplayIndex(identities, presenter: presenter, target: target),
            let presenterIndex = identities.firstIndex(of: presenter),
            let targetID = screens[index].deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
            let presenterID = screens[presenterIndex].deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
            CGDisplayIsOnline(targetID) != 0, CGDisplayIsOnline(presenterID) != 0
        else {
            result(FlutterError(code: "-1", message: "display snapshot is stale", details: nil))
            return
        }
        // AppKit can replace NSScreen objects during the fullscreen transition.
        // Keep the already-validated hardware IDs for this native transaction.
        let completion = DisplayTransitionCompletion()
        let deadline = DispatchWorkItem { [weak self] in
            self?.pendingDisplayMove?(FlutterError(
                code: "-1", message: "fullscreen transition timed out", details: nil))
        }
        pendingDisplayMove = { [weak self] error in
            completion.finish {
                deadline.cancel()
                self?.pendingDisplayMove = nil
                self?.continueDisplayMove = nil
                result(error)
            }
        }
        var moved = false
        continueDisplayMove = { [weak self] in
            guard let self, !self.fullscreenTransitioning else { return }
            if moved {
                self.pendingDisplayMove?(self.window.styleMask.contains(.fullScreen) ? nil :
                    FlutterError(code: "-1", message: "presenter did not enter fullscreen", details: nil))
            } else if self.window.styleMask.contains(.fullScreen) {
                self.toggleFullscreenForMove()
            } else if let frame = self.liveMoveFrame(targetID: targetID, presenterID: presenterID) {
                self.window.setFrame(frame, display: true)
                moved = true
                self.toggleFullscreenForMove()
            } else {
                self.pendingDisplayMove?(FlutterError(
                    code: "-1", message: "display disappeared during move", details: nil))
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: deadline)
        continueDisplayMove?()
    }

    private func liveMoveFrame(targetID: CGDirectDisplayID, presenterID: CGDirectDisplayID) -> NSRect? {
        let live = NSScreen.screens
        guard CGDisplayIsOnline(targetID) != 0, CGDisplayIsOnline(presenterID) != 0,
            live.contains(where: { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) == presenterID }),
            let screen = live.first(where: { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID) == targetID })
        else { return nil }
        let frame = screen.frame
        guard frame.width > 0, frame.height > 0, frame.origin.x.isFinite, frame.origin.y.isFinite,
            frame.width.isFinite, frame.height.isFinite else { return nil }
        return frame
    }

    func handleWindowMethod(method: String, arguments: Any?, result: @escaping FlutterResult) {
        let args = arguments as? [String: Any?]
        switch method {
        case "window_show":
            if window is CustomWindow {
                window.orderFrontRegardless()
            } else {
                window.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
            result(nil)
        case "window_hide":
            coveredDisplay = nil
            window.orderOut(nil)
            result(nil)
        case "window_close":
            cancelPendingDisplayMove()
            window.close()
            result(nil)
        case "window_setFrame":
            if let x = args?["x"] as? Double,
                let y = args?["y"] as? Double,
                let w = args?["width"] as? Double,
                let h = args?["height"] as? Double
            {
                window.setFrame(NSRect(x: x, y: y, width: w, height: h), display: true)
            }
            result(nil)
        case "window_cancelDisplayMove":
            cancelPendingDisplayMove()
            result(nil)
        case "window_moveToDisplay":
            movePresenterDisplay(args, result: result)
        case "window_coverScreen":
            // Make this window a borderless surface that fills an entire screen —
            // used to show the audience slide fullscreen on the beamer while the
            // main (presenter) window stays on the laptop. We deliberately do not
            // make it the key window, so the keyboard stays with the presenter.
            let screens = NSScreen.screens
            let presenterIndex = args?["presenterScreen"] as? Int
            let external = (args?["external"] as? Bool) ?? true
            // Every caller asks for the screen the presenter is NOT on. With
            // one display left — the beamer unplugged between the Dart-side
            // display check and this call — covering would take over the
            // presenter's own screen; refuse so Dart can fall back to
            // single-screen (#3162).
            if screens.count < 2, external || presenterIndex != nil {
                result(
                    FlutterError(
                        code: "-1", message: "no other display available", details: nil))
                return
            }
            var target: NSScreen? = nil
            let presenterID = args?["presenterDisplay"] as? String
            let targetID = args?["targetDisplay"] as? String
            if presenterID != nil || targetID != nil {
                let identities = screens.map {
                    ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?
                .stringValue ?? ""
                }
                guard let presenterID = presenterID, let targetID = targetID,
                    let index = audienceDisplayIndex(identities, presenter: presenterID, target: targetID)
                else {
                    result(FlutterError(code: "-1", message: "display snapshot is stale", details: nil))
                    return
                }
                target = screens[index]
            }
            if let presenterIndex = presenterIndex,
                presenterIndex < 0 || presenterIndex >= screens.count {
                result(FlutterError(code: "-1", message: "invalid display index", details: nil))
                return
            }

            // Prefer the screen the presenter is NOT on, when told which one that
            // is. The `external` heuristic below picks the non-primary screen,
            // which is only right when the presenter sits on the primary screen;
            // in a reversed setup it would pile both windows on the external
            // display (#1913).
            if target == nil, let presenterIndex = presenterIndex,
                presenterIndex >= 0, presenterIndex < screens.count,
                screens.count > 1
            {
                let presenterScreen = screens[presenterIndex]
                target = screens.first(where: { $0 != presenterScreen })
            }
            if target == nil {
                target = NSScreen.main
                if external, let ext = screens.first(where: { $0 != NSScreen.main }) {
                    target = ext
                }
            }
            if let screen = target ?? screens.first {
                // A display can vanish between enumeration and use. A detached
                // NSScreen object persists but reports stale geometry, so the
                // window would land on a display that no longer exists while
                // this call reports success; verify it is still online
                // instead (#3161).
                guard let displayID = screen.deviceDescription[
                    NSDeviceDescriptionKey("NSScreenNumber")
                ] as? CGDirectDisplayID, CGDisplayIsOnline(displayID) != 0 else {
                    result(
                        FlutterError(
                            code: "-1", message: "display no longer available",
                            details: nil))
                    return
                }
                let frame = screen.frame
                guard frame.width > 0, frame.height > 0,
                    frame.origin.x.isFinite, frame.origin.y.isFinite,
                    frame.width.isFinite, frame.height.isFinite else {
                    result(FlutterError(code: "-1", message: "invalid display bounds", details: nil))
                    return
                }
                // AppKit raises NSGenericException (and aborts the process)
                // when code clears NSWindowStyleMaskFullScreen outside a
                // fullscreen transition. A newly created hidden audience
                // window should not carry that bit, but macOS can attach it
                // while restoring/organising Spaces. In that exceptional state
                // it already has a fullscreen surface, so preserve the mask
                // instead of asking AppKit to clear the protected bit.
                window.styleMask = coverScreenStyleMask(from: window.styleMask)
                // Raise above the menu bar (.mainMenu == 24) so the macOS menu
                // bar and notch area on the beamer are covered by the slide; a
                // plain .normal window would sit *under* the menu bar and leave
                // the Apple/Wi-Fi strip visible during the presentation. We stay
                // below .popUpMenu (101) so context menus still show on top.
                window.level = .statusBar
                // Keep the cover in place across Spaces/displays without ever
                // stealing keyboard focus from the presenter window.
                window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
                window.isOpaque = true
                coveredDisplay = displayID
                window.setFrame(frame, display: true)
                window.orderFrontRegardless()
                window.setIsVisible(true)
            } else {
                result(FlutterError(code: "-1", message: "no display available", details: nil))
                return
            }
            result(nil)
        default:
            result(FlutterError(code: "-1", message: "unknown method \(method)", details: nil))
        }
    }

}
