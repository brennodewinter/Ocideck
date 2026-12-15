import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/platform/presenter_fullscreen.dart';
import 'package:ocideck/services/privacy/privacy_projection.dart';
import 'package:ocideck/widgets/presentation/display_info.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() {
  testWidgets('a double click can only start one audience session (#3667)', (
    tester,
  ) async {
    final opening = Completer<void>();
    final cleaning = Completer<void>();
    var covers = 0;
    var starts = 0;
    const windows = MethodChannel('mixin.one/desktop_multi_window');
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    const monitor = MethodChannel('ocideck/window');
    const wake = MethodChannel('wakelock_plus_macos');
    final messenger = tester.binding.defaultBinaryMessenger;
    final original = wakelockPlusPlatformInstance;
    wakelockPlusPlatformInstance = WakelockPlusMacOSPlugin();
    messenger.setMockMethodCallHandler(
      wake,
      (call) async => call.method == 'enabled' ? false : null,
    );
    messenger.setMockMethodCallHandler(bridge, (_) async => null);
    messenger.setMockMethodCallHandler(monitor, (_) async => 'desk');
    messenger.setMockMethodCallHandler(windows, (call) async {
      if (call.method.startsWith('create')) return 'test';
      if (call.method == 'window_coverScreen') {
        covers++;
        await opening.future;
      }
      return null;
    });
    debugGetAllDisplays = () => const [
      DisplayInfo(nativeId: 'desk', x: 0, y: 0, width: 1280, height: 800),
      DisplayInfo(
        nativeId: 'external',
        x: 1280,
        y: 0,
        width: 1280,
        height: 800,
      ),
    ];
    debugGetCurrentWindowCenter = () => const Offset(640, 400);
    debugCanCreateLinuxAudience = () async => true;
    debugIsPresenterFullscreen = () => true;
    debugSetPresenterFullscreen = (enabled) async {
      if (enabled) {
        starts++;
      } else if (starts == 2) {
        await cleaning.future;
      }
    };
    AudienceWindowHandle.debugForceInProcessAudience = true;
    addTearDown(() {
      for (final channel in [windows, bridge, monitor, wake]) {
        messenger.setMockMethodCallHandler(channel, null);
      }
      wakelockPlusPlatformInstance = original;
      debugGetAllDisplays = null;
      debugGetCurrentWindowCenter = null;
      debugCanCreateLinuxAudience = null;
      debugIsPresenterFullscreen = null;
      debugSetPresenterFullscreen = null;
      AudienceWindowHandle.debugForceInProcessAudience = false;
      AudienceWindowHandle.debugClearParked();
    });

    final deck = PrivacyProjection.forAudience(
      Deck(title: 'Proef', slides: [Slide.create(SlideType.bullets)]),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Row(
              children: [
                TextButton(
                  onPressed: () => FullscreenPresenter.present(
                    context,
                    audienceDeck: deck,
                    initialIndex: 0,
                    showRehearsalSummary: false,
                  ),
                  child: const Text('Dia'),
                ),
                TextButton(
                  onPressed: () => presentDocument(
                    context,
                    body: '# Document',
                    projectPath: null,
                    themeProfile: null,
                    editableTables: const {},
                    dualScreen: false,
                  ),
                  child: const Text('Document'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Dia'));
    await tester.pump();
    await tester.tap(find.text('Dia'));
    await tester.tap(find.text('Document'));
    await tester.pump();
    expect(covers, 1);
    expect(starts, 0);
    opening.complete();
    await tester.pumpAndSettle();
    expect(find.byType(FullscreenPresenter), findsOneWidget);
    expect(starts, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Document'));
    await tester.pumpAndSettle();
    expect(find.byType(DocumentPresenterScreen), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    // De route is terug, maar het venster is nog niet hersteld.
    await tester.tap(find.text('Dia'));
    await tester.pump();
    expect(covers, 1);
    cleaning.complete();
    await tester.pump();
    await tester.tap(find.text('Dia'));
    await tester.pumpAndSettle();
    expect(covers, 2);
    expect(starts, 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Dia'), findsOneWidget);
  });
}
