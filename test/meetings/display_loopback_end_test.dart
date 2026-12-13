import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'loopback source loss ends its audio track even before stream reply',
    () async {
      const calls = MethodChannel('FlutterWebRTC.Method');
      const events = MethodChannel('FlutterWebRTC.Event');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final reply = Completer<Map<String, Object?>>();
      final requested = Completer<void>();
      messenger.setMockMethodCallHandler(events, (_) async => null);
      messenger.setMockMethodCallHandler(calls, (call) async {
        if (call.method != 'getDisplayMedia') return null;
        requested.complete();
        return reply.future;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(events, null);
        messenger.setMockMethodCallHandler(calls, null);
      });

      final pending = navigator.mediaDevices.getDisplayMedia({
        'audio': true,
        'video': true,
      });
      await requested.future;
      await messenger.handlePlatformMessage(
        events.name,
        events.codec.encodeSuccessEnvelope({
          'event': 'onDisplayCaptureEnded',
          'trackId': 'loopback',
          'reason': 'sourceLost',
        }),
        (_) {},
      );
      reply.complete({
        'streamId': 'display',
        'audioTracks': [
          {
            'id': 'loopback',
            'label': 'Loopback',
            'kind': 'audio',
            'enabled': true,
          },
        ],
        'videoTracks': [
          {'id': 'screen', 'label': 'Screen', 'kind': 'video', 'enabled': true},
        ],
      });
      final stream = await pending;
      final ended = <String?>[];
      for (final track in stream.getTracks()) {
        track.onEnded = () => ended.add(track.id);
      }
      await Future<void>.delayed(Duration.zero);
      expect(ended, ['loopback']);
      await stream.dispose();
    },
  );
}
