import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../platform/platform_features.dart';
import '../../utils/json_depth_guard.dart';
import '../../utils/log.dart';
import '../../utils/ui_frame.dart';
import 'audience_protocol.dart';
import 'audience_window.dart';

const waylandAudienceBootstrap = 'retainedWaylandAudience';
const _prepare = 'preparePresentation';
const _clear = 'clearPresentation';
const _channelRetry = Duration(milliseconds: 50);
const _unavailableChannel = {
  'CHANNEL_NOT_FOUND',
  'CHANNEL_UNREGISTERED',
  'NO_HANDLER',
};

/// One active presentation at a time may use the retained GTK window (#3209).
class WaylandAudienceLease {
  WaylandAudienceLease._(this.controller, this._id)
    : channels = AudienceSessionChannels.forSession(_id);

  final WindowController controller;
  final String _id;
  final AudienceSessionChannels channels;
  static bool _leased = false;
  static bool _retired = false;

  static Future<WaylandAudienceLease?> open(String argument) async {
    if (!isLinuxDesktop) return null;
    if (_leased || _retired) {
      throw StateError('The retained audience window is not available');
    }
    _leased = true;
    final WindowController? controller;
    try {
      controller = await WindowController.reusableWaylandAudience(
        '{"$waylandAudienceBootstrap":true}',
      );
    } on Object {
      _leased = false;
      rethrow;
    }
    if (controller == null) {
      _leased = false;
      return null;
    }
    final lease = WaylandAudienceLease._(controller, const Uuid().v4());
    try {
      await lease._prepareSession(argument);
      return lease;
    } on Object {
      // A late answer may still have installed this session. Retire the hidden
      // window for this process before another presentation can obtain it.
      _retired = true;
      await lease.close(wasVisible: false);
      rethrow;
    }
  }

  Future<void> _prepareSession(String argument) async {
    final elapsed = Stopwatch()..start();
    while (true) {
      try {
        final accepted = await controller
            .invokeMethod<bool>(_prepare, {'id': _id, 'argument': argument})
            .timeout(const Duration(seconds: 1));
        if (accepted != true) {
          throw StateError('The retained audience rejected the session');
        }
        return;
      } on WindowChannelException catch (error) {
        if (elapsed.elapsed >= const Duration(seconds: 4) ||
            !_unavailableChannel.contains(error.code)) {
          rethrow;
        }
        await Future<void>.delayed(_channelRetry);
      }
    }
  }

  Future<void> close({required bool wasVisible}) async {
    try {
      final cleared = await controller
          .invokeMethod<bool>(_clear, {'id': _id, 'paint': wasVisible})
          .timeout(const Duration(seconds: 1));
      if (cleared != true) _retired = true;
    } on Object catch (error) {
      _retired = true;
      logWarning('WaylandAudienceLease: clearing the presentation', error);
    } finally {
      try {
        await controller.hide().timeout(const Duration(milliseconds: 500));
      } on Object {
        _retired = true;
        rethrow;
      } finally {
        _leased = false;
      }
    }
  }
}

/// Keeps the engine and its control channel alive while the GTK window is hidden.
class WaylandAudienceHost extends StatefulWidget {
  const WaylandAudienceHost({super.key});

  @override
  State<WaylandAudienceHost> createState() => _WaylandAudienceHostState();
}

class _WaylandAudienceHostState extends State<WaylandAudienceHost> {
  WindowController? _controller;
  StreamSubscription<void>? _closeRequests;
  ({String id, Map<String, Object?> args, AudienceSessionChannels channels})?
  _session;

  @override
  void initState() {
    super.initState();
    unawaited(_connect());
  }

  Future<void> _connect() async {
    try {
      final controller = await WindowController.fromCurrentEngine();
      if (!mounted) return;
      _controller = controller;
      _closeRequests = onReusableWaylandAudienceClose.listen((_) {
        final session = _session;
        if (session != null) unawaited(_requestClose(session.id));
      });
      await controller.setWindowMethodHandler(_handle);
    } catch (error) {
      logWarning('WaylandAudienceHost: registration', error);
    }
  }

  Future<void> _requestClose(String id) async {
    final elapsed = Stopwatch()..start();
    while (mounted && _session?.id == id) {
      try {
        await PresenterMethod.exit.send(null, _session!.channels.presenter);
        return;
      } on WindowChannelException catch (error) {
        if (!_unavailableChannel.contains(error.code) ||
            elapsed.elapsed >= const Duration(seconds: 1)) {
          logWarning('WaylandAudienceHost: window close', error);
          return;
        }
        await Future<void>.delayed(_channelRetry);
      } on Object catch (error) {
        logWarning('WaylandAudienceHost: window close', error);
        return;
      }
    }
  }

  Future<bool> _handle(MethodCall call) async {
    final data = call.arguments;
    if (!mounted || data is! Map || data['id'] is! String) return false;
    final id = data['id'] as String;
    if (call.method == _prepare && _session == null) {
      final raw = data['argument'];
      if (raw is! String) return false;
      final args = jsonDecodeGuarded(raw);
      if (args is! Map<String, Object?>) return false;
      setState(() {
        _session = (
          id: id,
          args: args,
          channels: AudienceSessionChannels.forSession(id),
        );
      });
      return true;
    }
    if (call.method != _clear || id != _session?.id) return false;
    setState(() => _session = null);
    // Commit a black Flutter frame before GTK unmaps the visible window.
    if (data['paint'] == true) {
      await waitForUiFrame(timeout: const Duration(milliseconds: 750));
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) return const ColoredBox(color: Colors.black);
    return AudienceWindowApp(
      key: ValueKey(session.id),
      args: session.args,
      channels: session.channels,
    );
  }

  @override
  void dispose() {
    unawaited(_closeRequests?.cancel());
    unawaited(_controller?.setWindowMethodHandler(null));
    super.dispose();
  }
}
