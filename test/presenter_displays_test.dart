import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/platform/presenter_fullscreen.dart';
import 'package:ocideck/widgets/presentation/display_info.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() {
  testWidgets(
    'stalled placement falls back, exits and restarts on two displays (#3667)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const windows = MethodChannel('mixin.one/desktop_multi_window');
      const monitor = MethodChannel('ocideck/window');
      const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
      const wake = MethodChannel('wakelock_plus_macos');
      final messenger = tester.binding.defaultBinaryMessenger;
      final original = wakelockPlusPlatformInstance;
      wakelockPlusPlatformInstance = WakelockPlusMacOSPlugin();
      messenger.setMockMethodCallHandler(
        wake,
        (call) async => call.method == 'enabled' ? false : null,
      );
      messenger.setMockMethodCallHandler(bridge, (_) async => null);
      messenger.setMockMethodCallHandler(monitor, (call) async {
        expect(call.method, 'getPresentationDisplayId');
        return 'desk';
      });
      debugGetAllDisplays = () => const [
        DisplayInfo(nativeId: 'desk', x: 0, y: 0, width: 1280, height: 800),
        DisplayInfo(
          nativeId: 'external',
          x: -1920,
          y: 0,
          width: 1920,
          height: 1080,
        ),
      ];
      debugGetCurrentWindowCenter = () => const Offset(640, 400);
      debugSetPresenterFullscreen = (_) async {};
      debugIsPresenterFullscreen = () => true;
      AudienceWindowHandle.debugForceInProcessAudience = true;
      addTearDown(() {
        for (final channel in [windows, monitor, bridge, wake]) {
          messenger.setMockMethodCallHandler(channel, null);
        }
        wakelockPlusPlatformInstance = original;
        debugGetAllDisplays = null;
        debugGetCurrentWindowCenter = null;
        debugSetPresenterFullscreen = null;
        debugIsPresenterFullscreen = null;
        AudienceWindowHandle.debugForceInProcessAudience = false;
        AudienceWindowHandle.debugClearParked();
      });

      final firstCover = Completer<void>();
      var covers = 0;
      var releases = 0;
      messenger.setMockMethodCallHandler(windows, (call) async {
        switch (call.method) {
          case 'createWindow':
          case 'createLinuxAudience':
            return 'test';
          case 'window_coverScreen':
            expect(call.arguments, containsPair('targetDisplay', 'external'));
            if (++covers == 1) await firstCover.future;
          case 'window_close':
          case 'window_hide':
            releases++;
        }
        return null;
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => FullscreenPresenter.showDualScreen(
                  context,
                  slides: [
                    Slide.create(
                      SlideType.bullets,
                    ).copyWith(title: 'Eerste dia', notes: 'Privé'),
                  ],
                  projectPath: null,
                  themeProfile: const ThemeProfile(),
                  initialIndex: 0,
                  showRehearsalSummary: false,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      final presenter = find.byType(FullscreenPresenter);
      await tester.tap(find.text('Open'));
      await tester.pump();
      expect(covers, 1);
      expect(presenter, findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(releases, 1);
      expect(tester.widget<FullscreenPresenter>(presenter).audience, isNull);
      expect(find.text('Privé'), findsNothing);
      expect(
        find.text(
          "Het andere scherm doet niet mee. De dia's staan op dit scherm.",
        ),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(presenter, findsNothing);
      firstCover.complete();
      await tester.pump();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(covers, 2);
      expect(
        tester.widget<FullscreenPresenter>(presenter).audience?.displayId,
        'external',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(presenter, findsNothing);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.macOS,
      TargetPlatform.linux,
    }),
  );
}
