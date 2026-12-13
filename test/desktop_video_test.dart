import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/platform/desktop_video.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Linux video registration retries an incompatible libmpv', () async {
    const channel = MethodChannel('com.alexmercerind/media_kit_video');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = previousPlatform;
      messenger.setMockMethodCallHandler(channel, null);
    });

    var probes = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'Runtime.Check');
      probes++;
      throw PlatformException(
        code: 'libmpv-unavailable',
        message: 'undefined symbol: ass_configure_prune',
      );
    });

    final failure = isA<PlatformException>()
        .having((error) => error.code, 'code', 'libmpv-unavailable')
        .having(
          (error) => error.message,
          'message',
          contains('ass_configure_prune'),
        );
    await Future.wait([
      expectLater(registerDesktopVideo(), throwsA(failure)),
      expectLater(registerDesktopVideo(), throwsA(failure)),
    ]);
    expect(probes, 1);

    await expectLater(registerDesktopVideo(), throwsA(failure));
    expect(probes, 2);
  });
}
