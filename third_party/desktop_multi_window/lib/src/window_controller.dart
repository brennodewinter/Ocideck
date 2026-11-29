// NOTICE: This file was modified by the OciDeck project.
// Original: desktop_multi_window (c) 2021 Mixin, Apache License 2.0 (see
// ../../LICENSE), commit 0c9aa50455106503cacfdb54ef1acfd217af2614.
// Change: added the close(), setFrame() and coverScreen() window methods.
// Change: expose the retained Wayland audience engine and compositor close event.
// Modification notice per Apache-2.0 section 4(b); see ../../MODIFICATIONS.md.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'window_channel.dart';
import 'window_configuration.dart';

final _windowEvent = _windowEventAsStream();

/// A listenable that notifies when the windows list changes.
/// Listen to this to be notified when windows are created or destroyed.
Stream<void> get onWindowsChanged => _windowEvent.map((call) {
      if (call.method == 'onWindowsChanged') {
        return call.method;
      }
      return null;
    }).where((event) => event != null);

/// The compositor requested closing the retained Linux audience window.
Stream<void> get onReusableWaylandAudienceClose => _windowEvent
    .where((call) => call.method == 'onReusableAudienceClosed')
    .map<void>((_) {});

/// The [WindowController] instance that is used to control this window.
class WindowController {
  WindowController._(this.windowId, this.arguments)
      : _windowChannel = WindowMethodChannel(
          'mixin.one/window_controller/$windowId',
          mode: ChannelMode.unidirectional,
        );

  final String windowId;
  final String arguments;

  final WindowMethodChannel _windowChannel;

  factory WindowController.fromWindowId(String id) =>
      WindowController._(id, '');

  static Future<WindowController> create(
      WindowConfiguration configuration) async {
    final windowId = await _channel.invokeMethod<String>(
      'createWindow',
      configuration.toJson(),
    );
    assert(windowId != null, 'windowId is null');
    assert(windowId!.isNotEmpty, 'windowId is empty');
    return WindowController._(windowId!, configuration.arguments);
  }

  /// Opens or retrieves the hidden audience engine scoped to GTK Wayland.
  /// Returns null when GTK is using another backend.
  static Future<WindowController?> reusableWaylandAudience(
      String arguments) async {
    final windowId = await _channel.invokeMethod<String>(
      'createReusableWaylandWindow',
      WindowConfiguration(arguments: arguments, hiddenAtLaunch: true).toJson(),
    );
    return windowId == null ? null : WindowController._(windowId, arguments);
  }

  static Future<WindowController> fromCurrentEngine() async {
    final definition = await _channel
        .invokeMethod<Map<dynamic, dynamic>>('getWindowDefinition');
    if (definition == null) {
      throw Exception('Failed to get window definition');
    }
    final windowId = definition['windowId'] as String;
    final windowArgument = definition['windowArgument'] as String;
    return WindowController._(windowId, windowArgument);
  }

  static Future<List<WindowController>> getAll() async {
    final result = await _channel.invokeMethod<List<dynamic>>('getAllWindows');
    if (result == null) {
      return [];
    }
    return result.cast<Map<dynamic, dynamic>>().map((e) {
      final windowId = e['windowId'] as String;
      final windowArgument = e['windowArgument'] as String;
      return WindowController._(windowId, windowArgument);
    }).toList();
  }

  Future<void> _callWindowMethod(String method,
      [Map<String, dynamic>? arguments]) {
    assert(windowId.isNotEmpty, 'windowId is empty');
    assert(method.startsWith('window_'), 'method must start with "window_"');
    return _channel.invokeMethod(
      method,
      {
        'windowId': windowId,
        ...?arguments,
      },
    );
  }

  Future<void> show() => _callWindowMethod('window_show', {});

  Future<void> hide() => _callWindowMethod('window_hide', {});

  /// Close (destroy) this window. (macOS, Windows, Linux)
  Future<void> close() => _callWindowMethod('window_close', {});

  /// Position/size this window in screen coordinates. (macOS, Windows, Linux)
  Future<void> setFrame(Rect frame) => _callWindowMethod('window_setFrame', {
        'x': frame.left,
        'y': frame.top,
        'width': frame.width,
        'height': frame.height,
      });

  /// Make this window a borderless surface filling an entire screen. When
  /// [external] is true the first non-main screen (e.g. a beamer) is used,
  /// otherwise the main screen. The window does not become key, so keyboard
  /// focus stays with the window that had it. (macOS, Windows, Linux)
  ///
  /// Pass [presenterScreen] (the 0-based index of the screen the presenter
  /// window is on, in the same order the platform enumerates its screens) to
  /// place this cover on the screen the presenter is *not* on. This overrides
  /// the [external] heuristic, which picks the non-primary screen — correct
  /// only when the presenter itself is on the primary screen. In a reversed
  /// setup (presenter on the external display) the heuristic would put both
  /// windows on the same screen; [presenterScreen] fixes that (#1913).
  /// [presenterDisplay] and [targetDisplay] are opaque native display identities
  /// from one snapshot. When provided, missing/equal identities fail instead
  /// of falling back to an index or primary-screen heuristic.
  Future<void> coverScreen({
    bool external = true,
    int? presenterScreen,
    String? presenterDisplay,
    String? targetDisplay,
  }) =>
      _callWindowMethod('window_coverScreen', {
        'external': external,
        if (presenterDisplay != null) 'presenterDisplay': presenterDisplay,
        if (targetDisplay != null) 'targetDisplay': targetDisplay,
        if (presenterScreen != null) 'presenterScreen': presenterScreen,
      });

  /// Move the presenter on the native UI thread after validating both identities.
  Future<void> moveToDisplay({
    required String presenterDisplay,
    required String targetDisplay,
  }) =>
      _callWindowMethod('window_moveToDisplay', {
        'presenterDisplay': presenterDisplay,
        'targetDisplay': targetDisplay,
      });

  /// Cancel an unfinished presenter transition before leaving presentation mode.
  Future<void> cancelDisplayMove() =>
      _callWindowMethod('window_cancelDisplayMove');

  @optionalTypeArgs
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) =>
      _windowChannel.invokeMethod<T>(method, arguments);

  Future<void> setWindowMethodHandler(
      Future<dynamic> Function(MethodCall call)? handler) {
    assert(() {
      scheduleMicrotask(() async {
        final c = await WindowController.fromCurrentEngine();
        if (c.windowId != windowId) {
          throw FlutterError(
              'setWindowMethodHandler can only be called on the current window controller. '
              'Current windowId: ${c.windowId}, this windowId: $windowId');
        }
      });
      return true;
    }());
    return _windowChannel.setMethodCallHandler(handler);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    final WindowController otherController = other as WindowController;
    return windowId == otherController.windowId &&
        arguments == otherController.arguments;
  }

  @override
  int get hashCode => windowId.hashCode ^ arguments.hashCode;

  @override
  String toString() {
    return 'WindowController(windowId: $windowId, arguments: $arguments)';
  }
}

final _channel = MethodChannel('mixin.one/desktop_multi_window');

Stream<MethodCall> _windowEventAsStream() {
  late StreamController<MethodCall> controller;
  controller = StreamController<MethodCall>.broadcast(
    onListen: () {
      _channel.setMethodCallHandler((call) async {
        controller.add(call);
      });
    },
    onCancel: () {
      _channel.setMethodCallHandler(null);
    },
  );
  return controller.stream;
}
