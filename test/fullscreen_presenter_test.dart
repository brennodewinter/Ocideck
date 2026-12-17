import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/annotation.dart';
import 'package:ocideck/models/chart.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/models/timeline.dart';
import 'package:ocideck/platform/presenter_fullscreen.dart';
import 'package:ocideck/services/privacy/privacy_projection.dart';
import 'package:ocideck/widgets/presentation/display_info.dart';
import 'package:ocideck/services/split_run.dart';
import 'package:ocideck/widgets/presentation/annotation_overlay.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'support/pump_until.dart';
import 'package:ocideck/platform/audience_window_controller.dart';

Widget _host(
  List<Slide> slides, {
  Map<String, String> initialUserNotes = const {},
  void Function(Map<String, String>)? onUserNotesChanged,
  Duration? targetDuration,
}) {
  return MaterialApp(
    localizationsDelegates: const [
      ...GlobalMaterialLocalizations.delegates,
      FlutterQuillLocalizations.delegate,
    ],
    home: FullscreenPresenter(
      slides: slides,
      projectPath: null,
      themeProfile: const ThemeProfile(),
      initialIndex: 0,
      initialUserNotes: initialUserNotes,
      onUserNotesChanged: onUserNotesChanged,
      targetDuration: targetDuration,
    ),
  );
}

/// The presenter pushed over a launcher screen, so its exit (a `Navigator.pop`)
/// is observable: "open" being back on screen means the presentation closed.
Widget _presenterOverLauncher({
  bool showRehearsalSummary = false,
  AudienceWindowHandle? audience,
}) => MaterialApp(
  localizationsDelegates: const [
    ...GlobalMaterialLocalizations.delegates,
    FlutterQuillLocalizations.delegate,
  ],
  home: Scaffold(
    body: Builder(
      builder: (context) => TextButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => FullscreenPresenter(
              slides: [
                Slide.create(
                  SlideType.bullets,
                ).copyWith(title: 'Eerste', bullets: ['a']),
                Slide.create(
                  SlideType.bullets,
                ).copyWith(title: 'Tweede', bullets: ['b']),
              ],
              projectPath: null,
              themeProfile: const ThemeProfile(),
              initialIndex: 0,
              showRehearsalSummary: showRehearsalSummary,
              audience: audience,
            ),
          ),
        ),
        child: const Text('open'),
      ),
    ),
  ),
);

Future<void> sendControlKey(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
}

void main() {
  final slides = [
    Slide.create(
      SlideType.bullets,
    ).copyWith(title: 'Eerste', bullets: ['a'], notes: 'Mijn spiekbriefje'),
    Slide.create(SlideType.bullets).copyWith(title: 'Tweede', bullets: ['b']),
  ];

  test('dual-screen mode is available on every desktop platform', () {
    expect(shouldUseDualScreen(isDesktopNative: true, displayCount: 2), isTrue);
  });

  test('dual-screen mode is unavailable on web', () {
    expect(
      shouldUseDualScreen(isDesktopNative: false, displayCount: 2),
      isFalse,
    );
  });

  group('Wayland fallback for deck presentations (#3323)', () {
    const channel = MethodChannel('mixin.one/desktop_multi_window');
    const wakelockChannel = MethodChannel('wakelock_plus_macos');
    const html = 'HTML-bestand (werkt offline)';
    const notice = 'OciDeck ziet meerdere schermen.';
    const saveHint = 'Eerst opslaan. Daarna kun je exporteren.';
    const retry = 'Opnieuw proberen';
    final methods = <String>[];
    final fullscreen = <bool>[];
    final displayMoves = <int>[];

    Future<void> start(
      WidgetTester tester, {
      Future<void> Function()? onHtmlExport,
      bool htmlNeedsSave = false,
      Future<bool> Function()? check,
    }) async {
      methods.clear();
      fullscreen.clear();
      displayMoves.clear();
      debugCanCreateLinuxAudience = check ?? () async => false;
      debugSetPresenterFullscreen = (value) async => fullscreen.add(value);
      debugMoveToDisplay = (index, _) => displayMoves.add(index);
      debugGetAllDisplays = () => const [
        DisplayInfo(nativeId: 'laptop', x: 0, y: 0, width: 1280, height: 800),
        DisplayInfo(
          nativeId: 'beamer',
          x: 1280,
          y: 0,
          width: 1280,
          height: 800,
        ),
      ];
      debugGetCurrentWindowCenter = () => const Offset(640, 400);
      final messenger = tester.binding.defaultBinaryMessenger;
      // Use a mocked method-channel wakelock on every test host.
      final wakelock = wakelockPlusPlatformInstance;
      wakelockPlusPlatformInstance = WakelockPlusMacOSPlugin();
      messenger.setMockMethodCallHandler(
        wakelockChannel,
        (call) async => call.method == 'enabled' ? false : null,
      );
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        return null;
      });
      addTearDown(() {
        debugCanCreateLinuxAudience = null;
        debugSetPresenterFullscreen = null;
        debugMoveToDisplay = null;
        debugGetAllDisplays = null;
        debugGetCurrentWindowCenter = null;
        wakelockPlusPlatformInstance = wakelock;
        messenger.setMockMethodCallHandler(wakelockChannel, null);
        messenger.setMockMethodCallHandler(channel, null);
      });
      final audienceDeck = PrivacyProjection.forAudience(
        Deck(title: 'Proef', slides: slides),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => FullscreenPresenter.present(
                  context,
                  audienceDeck: audienceDeck,
                  initialIndex: 0,
                  showRehearsalSummary: false,
                  onHtmlExport: onHtmlExport,
                  htmlNeedsSave: htmlNeedsSave,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      if (check == null) {
        expect(find.textContaining(notice), findsOneWidget);
        expect(find.textContaining('X11 of XWayland'), findsOneWidget);
        expect(find.text(retry), findsNothing);
      }
      expect(find.byType(FullscreenPresenter), findsNothing);
    }

    tearDown(() {
      expect(methods.where((name) => name.startsWith('create')), isEmpty);
      expect(fullscreen, isEmpty);
      expect(displayMoves, isEmpty);
    });

    test('only show an installed launcher with an X11 display', () {
      const installed = '/usr/lib/ocideck/ocideck';
      expect(
        linuxAudienceCommand(executable: installed, display: ':0'),
        'GDK_BACKEND=x11 /usr/bin/ocideck',
      );
      for (final display in [null, '', '  ']) {
        expect(
          linuxAudienceCommand(executable: installed, display: display),
          isNull,
        );
      }
      for (final executable in ['/app/lib/ocideck/ocideck', '/tmp/ocideck']) {
        expect(
          linuxAudienceCommand(executable: executable, display: ':0'),
          isNull,
        );
      }
    });

    testWidgets('an edited deck explains how to unlock HTML and stays open', (
      tester,
    ) async {
      await start(tester, htmlNeedsSave: true);
      expect(find.text(saveHint), findsOneWidget);
      expect(find.text(html), findsNothing);
      final context = tester.element(find.byType(AlertDialog));
      await tester.tap(
        find.text(MaterialLocalizations.of(context).cancelButtonLabel),
      );
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(find.byType(FullscreenPresenter), findsNothing);
    });

    testWidgets('a failed GTK check can be retried without assuming Wayland', (
      tester,
    ) async {
      var calls = 0;
      await start(
        tester,
        check: () async {
          if (++calls == 1) throw MissingPluginException();
          return false;
        },
      );
      expect(find.textContaining('XWayland'), findsNothing);
      expect(find.text(retry), findsOneWidget);
      await tester.tap(find.text(retry));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text(retry), findsNothing);
      expect(find.textContaining(notice), findsOneWidget);
      expect(find.byType(FullscreenPresenter), findsNothing);
    });

    testWidgets('a late GTK reply cannot open a window behind the dialog', (
      tester,
    ) async {
      final result = Completer<bool>();
      await start(tester, check: () => result.future);
      await tester.pump(const Duration(milliseconds: 501));
      await tester.pumpAndSettle();
      expect(find.text(retry), findsOneWidget);
      result.complete(true);
      await tester.pumpAndSettle();
      expect(find.textContaining('XWayland'), findsNothing);
      expect(find.text(retry), findsOneWidget);
      expect(find.byType(FullscreenPresenter), findsNothing);
    });

    testWidgets('HTML export leaves the deck editor open', (tester) async {
      var exports = 0;
      await start(tester, onHtmlExport: () async => exports++);
      await tester.tap(find.text(html));
      await tester.pumpAndSettle();
      expect(exports, 1);
      expect(find.byType(FullscreenPresenter), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('Continue presents on one screen and Escape returns', (
      tester,
    ) async {
      await start(tester);
      expect(find.text(saveHint), findsNothing);
      expect(find.text(html), findsNothing);
      await tester.tap(find.text('Doorgaan'));
      final presenter = find.byType(FullscreenPresenter);
      await pumpUntil(tester, () => presenter.evaluate().isNotEmpty);
      await tester.pumpAndSettle();
      expect(tester.widget<FullscreenPresenter>(presenter).audience, isNull);
      expect(find.text('Eerste'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(presenter, findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('Cancel leaves the deck editor open without exporting', (
      tester,
    ) async {
      var exports = 0;
      await start(tester, onHtmlExport: () async => exports++);
      final dialog = tester.element(find.byType(AlertDialog));
      await tester.tap(
        find.text(MaterialLocalizations.of(dialog).cancelButtonLabel),
      );
      await tester.pumpAndSettle();
      expect(exports, 0);
      expect(find.byType(FullscreenPresenter), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });
  });

  test('AudienceWindowHandle closes only once', () async {
    var closeCount = 0;
    final handle = AudienceWindowHandle(
      InProcessAudienceController(WindowController.fromWindowId('test')),
      closeImpl: (_) async {
        closeCount++;
      },
    );

    await handle.close();
    await handle.close();

    expect(closeCount, 1);
    expect(handle.isClosed, isTrue);
  });

  test('AudienceWindowHandle close returns on a wedged channel (#3149)', () {
    fakeAsync((async) {
      // A wedged platform thread never answers the window_close channel call
      // (Wayland under Hyprland); the presenter exit must not hang on it.
      var finished = false;
      final handle = AudienceWindowHandle(
        InProcessAudienceController(WindowController.fromWindowId('test')),
        closeImpl: (_) => Completer<void>().future,
      );

      handle.close().then((_) => finished = true);
      async.elapse(const Duration(seconds: 3));

      expect(finished, isTrue);
      expect(handle.isClosed, isTrue);
    });
  });

  for (final (remove, lostAudience) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    testWidgets('S revalidates identity after audience await '
        '(remove=$remove, lostAudience=$lostAudience)', (tester) async {
      const laptop = DisplayInfo(
        nativeId: 'laptop',
        x: 0,
        y: 0,
        width: 1280,
        height: 800,
      );
      const beamer = DisplayInfo(
        nativeId: 'beamer',
        x: 1280,
        y: 0,
        width: 1280,
        height: 800,
      );
      const extra = DisplayInfo(
        nativeId: 'extra',
        x: 2560,
        y: 0,
        width: 1280,
        height: 800,
      );
      const resized = DisplayInfo(
        nativeId: 'beamer',
        x: -1920,
        y: 0,
        width: 1920,
        height: 1080,
      );
      var displays = [laptop, beamer, extra];
      final moved = <DisplayInfo>[];
      debugGetAllDisplays = () => displays;
      debugGetCurrentWindowCenter = () => const Offset(640, 400);
      debugMoveToDisplay = (index, live) => moved.add(live[index]);
      debugIsPresenterFullscreen = () => true;
      addTearDown(() {
        debugGetAllDisplays = null;
        debugGetCurrentWindowCenter = null;
        debugMoveToDisplay = null;
        debugIsPresenterFullscreen = null;
      });
      const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
      const windows = MethodChannel('mixin.one/desktop_multi_window');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(bridge, (_) async => null);
      var covers = 0;
      final coverTargets = <String>[];
      messenger.setMockMethodCallHandler(windows, (call) async {
        if (call.method == 'window_coverScreen') {
          coverTargets.add((call.arguments as Map)['targetDisplay'] as String);
        }
        if (call.method == 'window_coverScreen' && ++covers == 1) {
          // Topology changes while the native audience placement is pending.
          await Future<void>.delayed(Duration.zero);
          displays = lostAudience
              ? [laptop]
              : remove
              ? [laptop, extra]
              : [resized, laptop, extra];
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(bridge, null);
        messenger.setMockMethodCallHandler(windows, null);
      });
      var closed = 0;
      final audience = AudienceWindowHandle(
        InProcessAudienceController(WindowController.fromWindowId('test')),
        displayId: 'extra',
        closeImpl: (_) async {
          closed++;
        },
      );
      await tester.pumpWidget(_presenterOverLauncher(audience: audience));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(
        tester.element(find.byType(FullscreenPresenter)),
      ).removeCurrentSnackBar();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pumpAndSettle();
      expect(moved, remove ? isEmpty : [resized]);
      expect(coverTargets, ['laptop', if (remove && !lostAudience) 'extra']);
      expect(closed, lostAudience ? 1 : 0);
      expect(audience.isClosed, lostAudience);
      if (remove) {
        expect(
          find.text(
            'De schermen zijn niet gewisseld. De notities staan nog hier.',
          ),
          findsOneWidget,
        );
      }
      expect(find.text('Eerste'), findsWidgets);
      if (lostAudience) {
        expect(find.text('ander scherm: niet bereikbaar'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.chevron_right));
        await tester.pump();
        expect(find.text('Slide 2 / 2'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('open'), findsOneWidget);
        expect(closed, 1);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'exit cancels an in-flight native move without restoring a closed audience',
    (tester) async {
      debugGetAllDisplays = () => [
        const DisplayInfo(
          nativeId: 'laptop',
          x: 0,
          y: 0,
          width: 1280,
          height: 800,
        ),
        const DisplayInfo(
          nativeId: 'beamer',
          x: 1280,
          y: 0,
          width: 1280,
          height: 800,
        ),
      ];
      debugGetCurrentWindowCenter = () => const Offset(640, 400);
      debugIsPresenterFullscreen = () => true;
      addTearDown(() {
        debugGetAllDisplays = null;
        debugGetCurrentWindowCenter = null;
        debugIsPresenterFullscreen = null;
      });
      const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
      const windows = MethodChannel('mixin.one/desktop_multi_window');
      final messenger = tester.binding.defaultBinaryMessenger;
      final move = Completer<void>();
      final methods = <String>[];
      messenger.setMockMethodCallHandler(bridge, (_) async => null);
      messenger.setMockMethodCallHandler(windows, (call) async {
        methods.add(call.method);
        if (call.method == 'getWindowDefinition') {
          return {'windowId': 'presenter', 'windowArgument': ''};
        }
        if (call.method == 'window_moveToDisplay') {
          await move.future;
          return null;
        }
        if (call.method == 'window_cancelDisplayMove') {
          move.completeError(PlatformException(code: 'move-cancelled'));
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(bridge, null);
        messenger.setMockMethodCallHandler(windows, null);
      });
      await tester.pumpWidget(
        _presenterOverLauncher(
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            displayId: 'beamer',
            closeImpl: (_) async {},
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pumpAndSettle();
      expect(methods, contains('window_moveToDisplay'));
      expect(move.isCompleted, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(methods, contains('window_cancelDisplayMove'));
      expect(move.isCompleted, isTrue);
      expect(methods.where((m) => m == 'window_coverScreen'), hasLength(1));
      expect(find.text('open'), findsOneWidget);
      expect(
        find.text(
          'De schermen zijn niet gewisseld. De notities staan nog hier.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'document audience setup releases the hidden window after display loss',
    (tester) async {
      AudienceWindowHandle.debugClearParked();
      addTearDown(AudienceWindowHandle.debugClearParked);
      AudienceWindowHandle.debugForceInProcessAudience = true;
      addTearDown(() {
        AudienceWindowHandle.debugForceInProcessAudience = false;
      });
      debugGetAllDisplays = () => [];
      addTearDown(() => debugGetAllDisplays = null);
      const channel = MethodChannel('mixin.one/desktop_multi_window');
      final methods = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        methods.add(call.method);
        return switch (call.method) {
          'createWindow' || 'createLinuxAudience' => 'document-test',
          _ => null,
        };
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final audience = await openDocumentAudience(
        markdown: '# Test',
        projectPath: null,
        initialIndex: 0,
        themeProfile: null,
      );
      expect(audience, isNull);
      expect(
        methods,
        Platform.isLinux
            ? ['createLinuxAudience', 'window_hide']
            : ['createWindow', 'window_close'],
      );
    },
  );

  testWidgets(
    'Linux waits for S release before moving the focused presenter (#3695)',
    (tester) async {
      final moved = <int>[];
      debugGetAllDisplays = () => const [
        DisplayInfo(nativeId: 'desk', x: 0, y: 0, width: 1280, height: 800),
        DisplayInfo(nativeId: 'hall', x: 1280, y: 0, width: 1280, height: 800),
      ];
      debugGetCurrentWindowCenter = () =>
          Offset(moved.lastOrNull == 1 ? 1920 : 640, 400);
      debugMoveToDisplay = (index, _) => moved.add(index);
      debugIsPresenterFullscreen = () => true;
      addTearDown(() {
        debugGetAllDisplays = null;
        debugGetCurrentWindowCenter = null;
        debugMoveToDisplay = null;
        debugIsPresenterFullscreen = null;
      });
      await tester.pumpWidget(_host(slides));
      await tester.pumpAndSettle();
      const key = LogicalKeyboardKey.keyS;
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.pumpAndSettle();
      expect(moved, isEmpty);
      await tester.sendKeyUpEvent(key);
      await tester.pumpAndSettle();
      expect(moved, [1]);
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(moved, [1, 0]);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets('S swaps both windows without ending the presentation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final displays = [
      const DisplayInfo(
        nativeId: 'laptop',
        x: 0,
        y: 0,
        width: 1280,
        height: 800,
      ),
      const DisplayInfo(
        nativeId: 'beamer',
        x: 1280,
        y: 0,
        width: 1280,
        height: 800,
      ),
    ];
    var fullscreen = true;
    final moved = <int>[];
    debugGetAllDisplays = () => displays;
    debugGetCurrentWindowCenter = () => const Offset(640, 400);
    debugMoveToDisplay = (index, _) {
      moved.add(index);
    };
    debugIsPresenterFullscreen = () => fullscreen;
    addTearDown(() {
      debugGetAllDisplays = null;
      debugGetCurrentWindowCenter = null;
      debugMoveToDisplay = null;
      debugIsPresenterFullscreen = null;
    });

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    const windows = MethodChannel('mixin.one/desktop_multi_window');
    final covers = <Map<String, dynamic>>[];
    final audiencePlaced = Completer<void>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      bridge,
      (call) async => null,
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windows, (
      call,
    ) async {
      if (call.method == 'window_coverScreen') {
        covers.add(Map<String, dynamic>.from(call.arguments as Map));
        await audiencePlaced.future;
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        windows,
        null,
      ),
    );

    await tester.pumpWidget(
      _presenterOverLauncher(
        audience: AudienceWindowHandle(
          InProcessAudienceController(WindowController.fromWindowId('test')),
          closeImpl: (_) async {},
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.screen_share_outlined), findsOneWidget);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      bridge.name,
      bridge.codec.encodeMethodCall(
        MethodCall('methodCall', {
          'channel': 'ocideck/presenter',
          'method': 'key',
          'arguments': {
            'keyId': LogicalKeyboardKey.keyS.keyId,
            'meta': false,
            'control': false,
            'shift': false,
          },
        }),
      ),
      (_) {},
    );
    // On Sway the audience takes over the old workspace before the
    // presenter can move. A fullscreen poll during that gap must not exit.
    await tester.pump();
    expect(covers, hasLength(1));
    fullscreen = false;
    await tester.pump(const Duration(milliseconds: 600));
    expect(moved, isEmpty);
    expect(find.text('open'), findsNothing);
    fullscreen = true;
    audiencePlaced.complete();
    await tester.pumpAndSettle();
    expect(moved, [1]);
    expect(
      covers,
      contains(
        predicate<Map<String, dynamic>>(
          (args) =>
              args['presenterDisplay'] == 'beamer' &&
              args['targetDisplay'] == 'laptop',
        ),
      ),
    );
    // AppKit can still report true before its fullscreen Space starts moving.
    await tester.pump(const Duration(milliseconds: 300));
    fullscreen = false;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('open'), findsNothing);
    fullscreen = true;
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Eerste'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'S does nothing when the second display vanished mid-talk (#3162)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var displays = [
        const DisplayInfo(
          nativeId: 'laptop',
          x: 0,
          y: 0,
          width: 1280,
          height: 800,
        ),
        const DisplayInfo(
          nativeId: 'beamer',
          x: 1280,
          y: 0,
          width: 1280,
          height: 800,
        ),
      ];
      final moved = <int>[];
      debugGetAllDisplays = () => displays;
      debugGetCurrentWindowCenter = () => const Offset(640, 400);
      debugMoveToDisplay = (index, _) {
        moved.add(index);
      };
      debugIsPresenterFullscreen = () => true;
      addTearDown(() {
        debugGetAllDisplays = null;
        debugGetCurrentWindowCenter = null;
        debugMoveToDisplay = null;
        debugIsPresenterFullscreen = null;
      });

      const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
      const windows = MethodChannel('mixin.one/desktop_multi_window');
      final covers = <Map<String, dynamic>>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        (call) async => null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(windows, (
        call,
      ) async {
        if (call.method == 'window_coverScreen') {
          covers.add(Map<String, dynamic>.from(call.arguments as Map));
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          bridge,
          null,
        ),
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          windows,
          null,
        ),
      );

      await tester.pumpWidget(
        _presenterOverLauncher(
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byIcon(Icons.screen_share_outlined), findsOneWidget);

      // The beamer is unplugged after the display list was captured: the stale
      // list must not steer the move.
      displays = [
        const DisplayInfo(
          nativeId: 'laptop',
          x: 0,
          y: 0,
          width: 1280,
          height: 800,
        ),
      ];
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        bridge.name,
        bridge.codec.encodeMethodCall(
          MethodCall('methodCall', {
            'channel': 'ocideck/presenter',
            'method': 'key',
            'arguments': {
              'keyId': LogicalKeyboardKey.keyS.keyId,
              'meta': false,
              'control': false,
              'shift': false,
            },
          }),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
      expect(moved, isEmpty);
      expect(covers, isEmpty);
      expect(find.byIcon(Icons.screen_share_outlined), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a key forwarded from the beamer window drives the presenter', (
    tester,
  ) async {
    // Het beamervenster stuurt toetsen die het zelf niet afhandelt hierheen.
    // Zonder die brug is de presentatie onbestuurbaar zodra dat venster de
    // toetsenbordfocus heeft — dan doet Escape niets en zit je muurvast.
    // Dual-schermmodus toont de presenter view; die heeft laptopformaat nodig.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      bridge,
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      ),
    );
    // De handler registreert zich asynchroon over dezelfde brug.
    await tester.pumpAndSettle();

    Future<void> forward(LogicalKeyboardKey key) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          bridge.name,
          bridge.codec.encodeMethodCall(
            MethodCall('methodCall', {
              'channel': 'ocideck/presenter',
              'method': 'key',
              'arguments': {
                'keyId': key.keyId,
                'meta': false,
                'control': false,
                'shift': false,
              },
            }),
          ),
          (_) {},
        );

    await forward(LogicalKeyboardKey.keyG);
    await tester.pumpAndSettle();
    expect(find.text('Slide-overzicht'), findsOneWidget);

    // En de weg terug: Escape sluit het raster, precies wat op het
    // beamervenster vroeger niet aankwam.
    await forward(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Slide-overzicht'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('audience readiness retries the current slide after startup', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final updates = <Map<String, dynamic>>[];
    var audienceReady = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method != 'invokeMethod') return null;
      final args = Map<String, dynamic>.from(call.arguments as Map);
      if (args['method'] != 'update') return null;
      updates.add(Map<String, dynamic>.from(args['arguments'] as Map));
      if (!audienceReady) {
        throw PlatformException(
          code: 'CHANNEL_UNREGISTERED',
          message: 'audience handler is still starting',
        );
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(updates, isNotEmpty);

    final beforeNavigation = updates.length;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(updates.length, greaterThan(beforeNavigation));
    expect(updates.last['index'], 1);

    audienceReady = true;
    final beforeReady = updates.length;
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      bridge.name,
      bridge.codec.encodeMethodCall(
        const MethodCall('methodCall', {
          'channel': 'ocideck/presenter',
          'method': 'ready',
          'arguments': null,
        }),
      ),
      (_) {},
    );
    await tester.pump();

    expect(updates.length, greaterThan(beforeReady));
    expect(updates.last['index'], 1);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'bottom controls keep working when the audience stops answering (#3667)',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
      final messenger = tester.binding.defaultBinaryMessenger;
      final stalled = Completer<void>();
      final updates = <int>[];
      var fail = true;
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'invokeMethod') {
          final args = call.arguments as Map;
          if (args['method'] == 'update') {
            updates.add((args['arguments'] as Map)['index'] as int);
            if (fail) await stalled.future;
          }
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(bridge, null));
      var closes = 0;
      await tester.pumpWidget(
        _presenterOverLauncher(
          audience: AudienceWindowHandle(
            InProcessAudienceController(
              WindowController.fromWindowId('stalled'),
            ),
            closeImpl: (_) async {
              closes++;
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      const success = 'De zaal ziet deze dia op het andere scherm.';
      const failure = 'ander scherm: niet bereikbaar';
      expect(find.text(success), findsNothing);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      expect(find.text('Slide 2 / 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(failure), findsOneWidget);
      expect(updates, [0, 1, 1]);
      fail = false;
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      expect(find.text('Slide 1 / 2'), findsOneWidget);
      expect(find.text(success), findsOneWidget);
      expect(find.text(failure), findsNothing);
      fail = true;
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      expect(find.text(success), findsNothing);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(closes, 1);
      expect(find.text('open'), findsOneWidget);
      stalled.complete();
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a blackout update without an answer is retried', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final delivered = <Map<String, dynamic>>[];
    var failBlackoutOnce = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method != 'invokeMethod') return null;
      final args = Map<String, dynamic>.from(call.arguments as Map);
      if (args['method'] != 'update') return null;
      final update = Map<String, dynamic>.from(args['arguments'] as Map);
      if (update['blank'] == 1 && failBlackoutOnce) {
        failBlackoutOnce = false;
        return Completer<Object?>().future;
      }
      delivered.add(update);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      ),
    );
    await tester.pump();
    expect(delivered.single['blank'], 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(delivered.last['blank'], 0);

    // De eerste B-update raakte onderweg kwijt. Zonder automatische herkansing
    // blijft de beamer de dia tonen terwijl de laptop al zwart is.
    await tester.pump(const Duration(seconds: 2));
    expect(delivered.last['blank'], 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(delivered.last['blank'], 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(delivered.last['blank'], 0);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('chart hover mirrors both ways with the audience window', (
    tester,
  ) async {
    // Dual-screen: the presenter's slide preview and the beamer each render the
    // chart; a hover on one must show on the other. The channel carries the
    // hover exactly the way it carries a mermaid view.
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const chartSpec = ChartSpec(
      type: ChartType.bar,
      title: 'Omzet',
      x: ['Q1', 'Q2'],
      series: [
        ChartSeries(name: 'Noord', data: [10, 14]),
        ChartSeries(name: 'Zuid', data: [8, 12]),
      ],
    );
    final slides = [
      Slide.create(
        SlideType.chart,
      ).copyWith(customMarkdown: chartSpec.toBlock()),
    ];

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final sentHovers = <Map<String, dynamic>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        if (args['method'] == 'chartHover') {
          sentHovers.add(Map<String, dynamic>.from(args['arguments'] as Map));
        }
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> fromBeamer(Object? hover, {required int sequence}) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          bridge.name,
          bridge.codec.encodeMethodCall(
            MethodCall('methodCall', {
              'channel': 'ocideck/presenter',
              'method': 'chartHover',
              'arguments': {'seq': sequence, 'index': 0, 'hover': hover},
            }),
          ),
          (_) {},
        );

    // Receive: the beamer points at Q2 of the Noord series; the presenter shows
    // the same tooltip (exercises _applyBeamerChartHover).
    await fromBeamer({'s': 0, 'c': 1}, sequence: 1);
    await tester.pump();
    expect(find.byKey(const ValueKey('cell-hover-tooltip')), findsOneWidget);

    // And it clears when the beamer's pointer leaves the chart.
    await fromBeamer(null, sequence: 3);
    await tester.pump();
    expect(find.byKey(const ValueKey('cell-hover-tooltip')), findsNothing);

    // Een vertraagd ouder bericht mag de zojuist gewiste hover niet herstellen.
    await fromBeamer({'s': 1, 'c': 0}, sequence: 2);
    await tester.pump();
    expect(find.byKey(const ValueKey('cell-hover-tooltip')), findsNothing);

    // Send: hovering the presenter's legend broadcasts the series to the beamer
    // (exercises _broadcastChartHover → _sendChartHover).
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.text('Zuid')));
    await tester.pump();
    expect(sentHovers.any((h) => (h['hover'] as Map?)?['s'] == 1), isTrue);
    expect(sentHovers.every((h) => h['seq'] is int), isTrue);

    // Geen echo: een hover die binnenkomt verandert alleen `external`, dus de
    // listener draait met een ongewijzigde `local`. Kaatst die tóch terug, dan
    // ontstaat er een lus tussen de twee vensters.
    final sentSoFar = sentHovers.length;
    await fromBeamer({'s': 0, 'c': 0}, sequence: 4);
    await tester.pump();
    expect(
      sentHovers.length,
      sentSoFar,
      reason: 'een ontvangen hover werd teruggekaatst naar de beamer',
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('timeline scrolling is sent to the audience as a fraction', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final timeline = Slide.create(SlideType.timeline).copyWith(
      title: 'Lange tijdlijn',
      bullets: [for (var i = 1; i <= 18; i++) '$i :: Gebeurtenis $i'],
      timelineLayout: TimelineLayout.horizontal,
      timelineReveal: TimelineReveal.instant,
    );
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final sentViews = <Map<String, dynamic>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        if (args['method'] == 'timelineView') {
          sentViews.add(Map<String, dynamic>.from(args['arguments'] as Map));
        }
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: [timeline],
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final timelineScroll = find.descendant(
      of: find.byType(SlidePreviewWidget),
      matching: find.byType(Scrollable),
    );
    expect(timelineScroll, findsOneWidget);
    await tester.drag(timelineScroll, const Offset(-500, 0));
    await tester.pump();

    expect(sentViews, isNotEmpty);
    expect(sentViews.last['index'], 0);
    expect(sentViews.last['fraction'], isA<double>());
    expect(sentViews.last['fraction'] as double, inExclusiveRange(0, 1));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a different timeline starts at the beginning after navigation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Slide timeline(String title) => Slide.create(SlideType.timeline).copyWith(
      title: title,
      bullets: [for (var i = 1; i <= 18; i++) '$i :: Gebeurtenis $i'],
      timelineLayout: TimelineLayout.horizontal,
      timelineReveal: TimelineReveal.instant,
    );
    final deck = [
      timeline('Eerste tijdlijn'),
      Slide.create(
        SlideType.bullets,
      ).copyWith(title: 'Tussendia', bullets: const ['Punt']),
      timeline('Tweede tijdlijn'),
    ];
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final sentViews = <Map<String, dynamic>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        if (args['method'] == 'timelineView') {
          sentViews.add(Map<String, dynamic>.from(args['arguments'] as Map));
        }
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: deck,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder timelineScroll() => find.descendant(
      of: find.byType(SlidePreviewWidget),
      matching: find.byType(Scrollable),
    );
    await tester.drag(timelineScroll(), const Offset(-500, 0));
    await tester.pump();
    expect(
      tester.state<ScrollableState>(timelineScroll()).position.pixels,
      greaterThan(0),
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Tussendia'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    expect(find.text('Tweede tijdlijn'), findsOneWidget);
    expect(
      tester.state<ScrollableState>(timelineScroll()).position.pixels,
      0,
      reason: 'een kijkstand hoort bij de dia en mag niet doorlekken',
    );
    expect(
      sentViews,
      contains(
        predicate<Map<String, dynamic>>(
          (view) => view['index'] == 2 && view['fraction'] == 0,
          'tijdlijnstand 0 voor de nieuwe dia',
        ),
      ),
      reason: 'het beamerscherm moet tegelijk naar het begin springen',
    );

    await tester.pumpWidget(const SizedBox());
  });

  test('dual-screen mode requires a desktop platform and two displays', () {
    expect(
      shouldUseDualScreen(isDesktopNative: true, displayCount: 1),
      isFalse,
    );
    expect(
      shouldUseDualScreen(isDesktopNative: false, displayCount: 2),
      isFalse,
    );
  });

  test('autoplay audio or video takes precedence over slide timing', () {
    expect(
      autoAdvanceWaitsForMedia(
        Slide.create(SlideType.bullets).copyWith(
          advanceDuration: 3,
          audioPath: 'sound.mp3',
          audioAutoplay: true,
        ),
      ),
      isTrue,
    );
    expect(
      autoAdvanceWaitsForMedia(
        Slide.create(SlideType.video).copyWith(
          advanceDuration: 3,
          videoPath: 'movie.mp4',
          videoAutoplay: true,
        ),
      ),
      isTrue,
    );
    expect(
      autoAdvanceWaitsForMedia(
        Slide.create(SlideType.video).copyWith(
          advanceDuration: 3,
          videoPath: 'movie.mp4',
          videoAutoplay: false,
        ),
      ),
      isFalse,
    );
  });

  testWidgets('slide timer does not interrupt autoplay media', (tester) async {
    final mediaSlides = [
      Slide.create(SlideType.video).copyWith(
        title: 'Video blijft staan',
        videoPath: '/tmp/does-not-exist.mp4',
        videoAutoplay: true,
        advanceDuration: 3,
      ),
      Slide.create(SlideType.bullets).copyWith(title: 'Na video'),
    ];

    await tester.pumpWidget(_host(mediaSlides));
    await tester.pump(const Duration(seconds: 4));

    expect(find.text('Video blijft staan'), findsOneWidget);
    expect(find.text('Na video'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('de zoom-toetsen bladeren niet en breken de navigatie niet (#930)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host([
        Slide.create(
          SlideType.bullets,
        ).copyWith(title: 'Eerste dia', bullets: ['x']),
        Slide.create(
          SlideType.bullets,
        ).copyWith(title: 'Tweede dia', bullets: ['y']),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Eerste dia'), findsOneWidget);

    // '-' en '=/+' zijn zoom-toetsen voor een groot diagram (#930). Staat er geen
    // zoombaar diagram op de dia, dan doen ze niets — en ze mogen zéker niet
    // vooruit/terug bladeren.
    for (final key in const [
      LogicalKeyboardKey.minus,
      LogicalKeyboardKey.numpadSubtract,
      LogicalKeyboardKey.equal,
      LogicalKeyboardKey.numpadAdd,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(find.text('Eerste dia'), findsOneWidget);
    expect(find.text('Tweede dia'), findsNothing);

    // Pijl-rechts bladert nog wél: de nieuwe toetsen hebben de afhandeling niet
    // gebroken.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Tweede dia'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('checklist changes during presenting are persisted', (
    tester,
  ) async {
    Slide? updated;
    final checklistSlides = [
      Slide.create(SlideType.bullets).copyWith(
        title: 'Taken',
        bullets: ['[ ] Live afvinken'],
        listStyle: ListStyle.checklist,
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: checklistSlides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          onSessionEdit: (slide) => updated = slide,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(
      find.byKey(const ValueKey('checklist-preview-toggle-0-0')),
    );
    await tester.pump();

    expect(updated?.bullets, ['[x] Live afvinken']);
    expect(find.text('☑ '), findsOneWidget);
  });

  testWidgets(
    'table edit mode enters with E, persists changes, exits with Esc',
    (tester) async {
      Slide? updated;
      final tableSlides = [
        Slide.create(SlideType.table).copyWith(
          title: 'Cijfers',
          tableEditable: true,
          tableRows: [
            ['Kolom', 'Waarde'],
            ['Omzet', '100'],
          ],
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: FullscreenPresenter(
            slides: tableSlides,
            projectPath: null,
            themeProfile: const ThemeProfile(),
            initialIndex: 0,
            onSessionEdit: (slide) => updated = slide,
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      await tester.pump();
      expect(find.text('Tabel bewerken'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('table-edit-cell-1-1')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('table-edit-cell-1-1')),
        '250',
      );
      await tester.pump();

      expect(updated?.tableRows[1][1], '250');

      // Terwijl een cel in bewerking is mag 'e' geen sneltoets zijn: het typt in
      // de cel en sluit de bewerking niet af.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
      await tester.pump();
      expect(find.text('Tabel bewerken'), findsOneWidget);

      // Afsluiten doe je met Esc.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.text('Tabel bewerken'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('F lost een te volle dia live op door te splitsen (#914)', (
    tester,
  ) async {
    String? splitId;
    final slide = Slide.create(SlideType.bullets).copyWith(
      title: 'Te vol',
      bullets: [for (var i = 0; i < 20; i++) 'Punt ${i + 1}'],
    );
    // Groeibare lijst: de presenter voegt de vervolgpagina's er in-place bij.
    final slides = <Slide>[slide];
    const profile = ThemeProfile();
    final before = splitRunLayoutIndex(slides, profile, profile.fontFamily);
    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: profile,
          initialIndex: 0,
          onSlideSplit: (id) => splitId = id,
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();

    // De knip is op de bron doorgeschreven (via het id) en de dia is lokaal al
    // in pagina's gevallen — met alle bullets nog aanwezig.
    expect(splitId, slide.id);
    expect(slides.length, greaterThan(1));
    expect(slides.fold<int>(0, (sum, s) => sum + s.bullets.length), 20);
    expect(
      splitRunLayoutIndex(slides, profile, profile.fontFamily),
      isNot(same(before)),
      reason: 'de in-place live-fix moet de geprimeerde layoutindex vergeten',
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'F op een prima dia meldt dat er niets op te lossen valt (#914)',
    (tester) async {
      String? splitId;
      final slides = <Slide>[
        Slide.create(SlideType.bullets).copyWith(bullets: ['Kort', 'Bondig']),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: FullscreenPresenter(
            slides: slides,
            projectPath: null,
            themeProfile: const ThemeProfile(),
            initialIndex: 0,
            onSlideSplit: (id) => splitId = id,
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.pump();

      expect(splitId, isNull);
      expect(slides.length, 1);
      expect(find.text('Geen probleem om hier op te lossen.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('pencil toggle on a table slide turns edit mode on and off', (
    tester,
  ) async {
    final tableSlides = [
      Slide.create(SlideType.table).copyWith(
        title: 'Cijfers',
        tableEditable: true,
        tableRows: [
          ['Kolom', 'Waarde'],
          ['Omzet', '100'],
        ],
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: tableSlides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
        ),
      ),
    );
    await tester.pump();

    // Op een tabeldia is het potlood-icoon zichtbaar, maar bewerken staat uit.
    final toggle = find.byTooltip('Tabel bewerken (E)');
    expect(toggle, findsOneWidget);
    expect(find.text('Tabel bewerken'), findsNothing);

    // Klikken schakelt bewerken aan (net als de E-toets).
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('Tabel bewerken'), findsOneWidget);

    // Nogmaals klikken sluit het weer.
    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('Tabel bewerken'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('keys during table edit never navigate or exit', (tester) async {
    // Twee dia's: een tabeldia en een gewone dia erna. Navigeren reset de
    // tabelbewerking, dus zolang "Tabel bewerken" zichtbaar blijft is er noch
    // doorgebladerd noch uit de bewerking gesprongen.
    final tableSlides = [
      Slide.create(SlideType.table).copyWith(
        title: 'Cijfers',
        tableEditable: true,
        tableRows: [
          ['Kolom', 'Waarde'],
          ['Omzet', '100'],
        ],
      ),
      Slide.create(SlideType.bullets).copyWith(title: 'Tweede'),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: tableSlides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.text('Tabel bewerken'), findsOneWidget);

    // Letters (incl. 'e'), spatie en cijfers horen tijdens het bewerken naar de
    // cel te gaan: geen sneltoetsrol, dus geen doorbladeren of afsluiten. De
    // pijltjes sturen de tekstcursor in de cel en mogen evenmin navigeren.
    for (final key in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    expect(
      find.text('Tabel bewerken'),
      findsOneWidget,
      reason: 'noch doorbladeren noch uit de bewerking springen',
    );

    // Esc blijft de enige uitgang.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Tabel bewerken'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a read-only table offers no edit toggle and E acts as eraser', (
    tester,
  ) async {
    // Standaard staat een tabel op alleen-lezen (tableEditable == false): geen
    // potlood-icoon, en E valt terug op het gum-gereedschap.
    final tableSlides = [
      Slide.create(SlideType.table).copyWith(
        title: 'Cijfers',
        tableRows: [
          ['Kolom', 'Waarde'],
          ['Omzet', '100'],
        ],
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: FullscreenPresenter(
          slides: tableSlides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
        ),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('Tabel bewerken (E)'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.text('Tabel bewerken'), findsNothing);
    expect(find.byIcon(Icons.cleaning_services_outlined), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('E still selects eraser on non-table slides', (tester) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    expect(find.text('Tabel bewerken'), findsNothing);
    expect(find.byIcon(Icons.cleaning_services_outlined), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('starts in audience view without presenter chrome', (
    tester,
  ) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    expect(find.text('Eerste'), findsOneWidget);
    expect(find.byIcon(Icons.help_outline), findsNothing);
    expect(find.byIcon(Icons.grid_view_rounded), findsNothing);
    expect(find.byIcon(Icons.co_present_outlined), findsNothing);
    expect(find.text('NOTITIES'), findsNothing); // presenter-only
    expect(find.text('VOLGENDE'), findsNothing);

    // De bedieningsbalk zit sinds #607 wél in de boom, maar volledig
    // doorzichtig tot je de muis beweegt. Deze test zei eerder "geen
    // sluitknop"; dat is niet meer waar en het is ook niet meer wat hij hoort
    // te bewaken — wat telt is dat er niets te zíen is.
    expect(
      tester
          .widget<AnimatedOpacity>(
            find.ancestor(
              of: find.byIcon(Icons.close),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity,
      0,
    );

    await tester.pumpWidget(const SizedBox()); // dispose → cancel clock timer
  });

  testWidgets('P toggles presenter view with notes and next slide', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pump();

    expect(find.text('NOTITIES'), findsOneWidget);
    expect(find.text('Mijn spiekbriefje'), findsOneWidget);
    expect(find.text('VOLGENDE'), findsOneWidget);
    expect(find.text('Slide 1 / 2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('presenter view exposes a button for the slide overview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(slides));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pump();

    final overviewButton = find.byIcon(Icons.grid_view_rounded);
    expect(overviewButton, findsOneWidget);

    await tester.tap(overviewButton);
    await tester.pump();
    expect(find.text('Slide-overzicht'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('advancing updates the notes shown in presenter view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.pump();
    expect(find.text('Mijn spiekbriefje'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    // Slide 2 has no notes → placeholder, and we're on its end-of-deck next.
    expect(find.text('Geen notities voor deze slide.'), findsOneWidget);
    expect(find.text('Einde van de presentatie'), findsOneWidget);
    expect(find.text('Slide 2 / 2'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('B blanks the audience screen and toggles back', (tester) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    // Blank to black: the slide disappears.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(find.text('Eerste'), findsNothing);

    // Same key restores the slide.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a blanked screen resumes on the next navigation press', (
    tester,
  ) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    expect(find.text('Eerste'), findsNothing);

    // First arrow un-blanks without advancing (still on slide 1).
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('G opens the grid and tapping a tile jumps to that slide', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.pump();
    expect(find.text('Slide-overzicht'), findsOneWidget);

    // Tap the tile for slide 2.
    await tester.tap(find.text('2'));
    await tester.pump();

    // Grid closed and we jumped to slide 2.
    expect(find.text('Slide-overzicht'), findsNothing);
    expect(find.text('Tweede'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('End jumps to the last slide and Home back to the first', (
    tester,
  ) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pump();
    expect(find.text('Tweede'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('grid arrow keys move a cursor and Enter jumps to it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.pump();
    expect(find.text('Slide-overzicht'), findsOneWidget);

    // Move the cursor to slide 2 with the arrow key, then choose it.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(find.text('Slide-overzicht'), findsNothing);
    expect(find.text('Tweede'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('typing a number and Enter jumps to that slide', (tester) async {
    final three = [
      ...slides,
      Slide.create(SlideType.bullets).copyWith(title: 'Derde', bullets: ['c']),
    ];
    await tester.pumpWidget(_host(three));
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    // Type "3" → a badge appears, Enter jumps to slide 3.
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.pump();
    expect(find.text('3 / 3'), findsOneWidget); // badge "<typed> / <total>"

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    // Badge gone, now actually on slide 3.
    expect(find.text('Derde'), findsOneWidget);
    expect(find.text('3 / 3'), findsNothing);
    expect(find.byIcon(Icons.south_east), findsNothing); // badge icon gone

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('? toggles the shortcut cheatsheet', (tester) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();
    expect(find.text('Toetsenlegenda'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
    await tester.pump();
    expect(find.text('Toetsenlegenda'), findsOneWidget);
    expect(find.text('Zet de notities op het andere scherm'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Toetsenlegenda'), findsNothing);
    // Esc closed the help, not the presentation.
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Escape closes the grid before it would exit', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
    await tester.pump();
    expect(find.text('Slide-overzicht'), findsOneWidget);

    // Esc closes the grid and leaves us in the presentation (no exit).
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Slide-overzicht'), findsNothing);
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Escape closes the presentation when nothing is open', (
    tester,
  ) async {
    // The layered Escape (help, grid, user notes, table, tool, typed number,
    // blank) was covered layer by layer, but never the bottom of the stack:
    // nothing open, so Escape leaves the presentation. That gap is why a report
    // of "Escape does not exit" could not be checked against a test.
    //
    // Op macOS en in de browser onderschept het platform Escape om het volledig
    // scherm te verlaten — de toets bereikt Flutter niet. De presentator pollt
    // isPresenterFullscreen() en verlaat de presentatie zodra het volledig
    // scherm verdwijnt (#1862). In deze test is er geen native venster, dus
    // isPresenterFullscreen() is altijd false en de guard blijft stil — de
    // toets zelf doet het werk.
    await tester.pumpWidget(_presenterOverLauncher());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Eerste'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  test('isPresenterFullscreen returns false without a native window', () {
    // In de testomgeving is er geen native venster, dus de functie moet
    // false teruggeven zonder te crashen. Op macOS en in de browser is dit
    // de functie die de presentator pollt om een Escape-onderschepping door
    // het platform te detecteren (#1862).
    expect(isPresenterFullscreen(), isFalse);
  });

  testWidgets(
    'the fullscreen guard does not exit when fullscreen was never active',
    (tester) async {
      // De guard pollt isPresenterFullscreen() elke 300 ms. In de testomgeving
      // is dat altijd false, dus _wasFullscreen blijft false en de guard mag
      // de presentatie nooit verlaten. Dit is de regressietest voor het geval
      // "geen volledig scherm" — de guard moet transparant zijn.
      await tester.pumpWidget(_presenterOverLauncher());
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Eerste'), findsOneWidget);

      // Laat de guard een paar keer vuren (300 ms interval).
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.text('Eerste'), findsOneWidget);
      expect(find.text('open'), findsNothing);
    },
  );

  test('dual-screen entry also puts the presenter window in fullscreen', () {
    // `_runDualPresenter` draait op het hoofdvenster naast het beamervenster
    // en moet — net als `show()` — dat venster volledig scherm zetten (#2289).
    // De aanroep zelf kan niet in een widgettest: `WindowController.create`
    // heeft een echte desktop-engine nodig. Deze bron-scan bewaakt dat de
    // regel er staat.
    final source = File(
      'lib/widgets/presentation/parts/presenter_beamer_payload.dart',
    ).readAsStringSync();
    expect(source, contains('await setPresenterFullscreen(true);'));
  });

  testWidgets('a dual-screen exit restores the presenter window too', (
    tester,
  ) async {
    // Het presentatorvenster staat sinds #2289 ook in dubbelschermmodus
    // volledig scherm; het verlaten moet dat dus óók ongedaan maken —
    // anders blijft de app na afloop op een volledig scherm staan.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      bridge,
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    final fullscreenCalls = <bool>[];
    debugSetPresenterFullscreen = (f) async => fullscreenCalls.add(f);
    debugIsPresenterFullscreen = () => true;
    addTearDown(() => debugSetPresenterFullscreen = null);
    addTearDown(() => debugIsPresenterFullscreen = null);

    var audienceClosed = false;
    await tester.pumpWidget(
      _presenterOverLauncher(
        audience: AudienceWindowHandle(
          InProcessAudienceController(WindowController.fromWindowId('test')),
          closeImpl: (_) async => audienceClosed = true,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget);
    expect(audienceClosed, isTrue);
    expect(fullscreenCalls, contains(false));
  });

  testWidgets('the fullscreen guard leaves a dual-screen presentation too', (
    tester,
  ) async {
    // macOS onderschept Escape om volledig scherm te verlaten — de guard
    // detecteert dat en beëindigt de presentatie (#1862). Toen het
    // presentatorvenster in dubbelschermmodus óók volledig scherm ging
    // (#2289) moest de guard daar mee, anders bleef een via het platform
    // verlaten volledig scherm een draaiende presentatie achter.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      bridge,
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    var isFullscreen = true;
    debugIsPresenterFullscreen = () => isFullscreen;
    addTearDown(() => debugIsPresenterFullscreen = null);

    var audienceClosed = false;
    await tester.pumpWidget(
      _presenterOverLauncher(
        audience: AudienceWindowHandle(
          InProcessAudienceController(WindowController.fromWindowId('test')),
          closeImpl: (_) async => audienceClosed = true,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Eerste polsslag: het venster staat volledig scherm.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Eerste'), findsOneWidget);

    // Het platform verlaat volledig scherm zonder Flutter te bereiken.
    isFullscreen = false;
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget);
    expect(audienceClosed, isTrue);
  });

  testWidgets('with the rehearsal summary on, Escape shows it before leaving', (
    tester,
  ) async {
    // The summary is on by default, so this — not a straight exit — is what
    // most authors meet when they press Escape: the run appears, and closing it
    // ends the presentation. Worth pinning down, because "Escape did nothing"
    // is exactly how a summary that failed to appear would look.
    await tester.pumpWidget(_presenterOverLauncher(showRehearsalSummary: true));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    // Still presenting, with the run on top of it.
    expect(find.text('Oefenrun'), findsOneWidget);
    expect(find.text('open'), findsNothing);

    await tester.tap(find.text('Sluiten'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('Ctrl/Cmd + W closes the presentation', (tester) async {
    // Push the presenter over a launcher screen so its exit (Navigator.pop)
    // is observable; disable the rehearsal summary so exit goes straight through.
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...GlobalMaterialLocalizations.delegates,
          FlutterQuillLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FullscreenPresenter(
                    slides: slides,
                    projectPath: null,
                    themeProfile: const ThemeProfile(),
                    initialIndex: 0,
                    showRehearsalSummary: false,
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Eerste'), findsOneWidget);

    await sendControlKey(tester, LogicalKeyboardKey.keyW);
    await tester.pumpAndSettle();

    // Back on the launcher: the presentation closed.
    expect(find.text('Eerste'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('user notes panel is hidden by default', (tester) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();
    expect(find.text('Mijn notities'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Ctrl+N toggles user notes panel', (tester) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await sendControlKey(tester, LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('Mijn notities'), findsOneWidget);

    await sendControlKey(tester, LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('Mijn notities'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a plain N opens the user notes panel', (tester) async {
    // De legenda belooft "N": zonder modifier deed die toets vroeger niets,
    // waardoor de sneltoets in de praktijk onvindbaar was.
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('Mijn notities'), findsOneWidget);

    // Binnen het notitieveld typt een kale N een letter, dus daar sluit alleen
    // Ctrl+N (of Esc) het paneel weer.
    await sendControlKey(tester, LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('Mijn notities'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Escape closes user notes without exiting presentation', (
    tester,
  ) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await sendControlKey(tester, LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('Mijn notities'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Mijn notities'), findsNothing);
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an in-progress stroke commits to the old slide on navigation', (
    tester,
  ) async {
    Map<String, List<InkStroke>>? captured;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...GlobalMaterialLocalizations.delegates,
          FlutterQuillLocalizations.delegate,
        ],
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          onAnnotationsChanged: (ink) => captured = ink,
        ),
      ),
    );
    await tester.pump();

    // Pen aan en een streek beginnen zonder de muisknop los te laten.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pump();
    final center = tester.getCenter(find.byType(AnnotationLayer).first);
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(60, 20));
    await gesture.moveBy(const Offset(40, 30));
    await tester.pump();

    // Navigeren terwijl de streek nog bezig is: de streek hoort op de
    // oude slide te belanden in plaats van te verdwijnen.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await gesture.up();
    await tester.pump();

    expect(captured, isNotNull);
    final strokes = captured![annotationKey(slides.first.id, 0)];
    expect(strokes, isNotNull);
    expect(strokes, hasLength(1));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('PgUp/PgDn navigates slides while user notes stay open', (
    tester,
  ) async {
    await tester.pumpWidget(_host(slides));
    await tester.pump();

    await sendControlKey(tester, LogicalKeyboardKey.keyN);
    await tester.pump();
    expect(find.text('Mijn notities'), findsOneWidget);
    expect(find.text('Eerste'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(find.text('Tweede'), findsOneWidget);
    expect(find.text('Mijn notities'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);
    expect(find.text('Mijn notities'), findsOneWidget);

    // Pijltjestoetsen blijven bij het tekstveld: geen slidewissel.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(find.text('Eerste'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('typing in user notes does not change speaker notes', (
    tester,
  ) async {
    Map<String, String>? captured;
    await tester.pumpWidget(
      _host(slides, onUserNotesChanged: (notes) => captured = notes),
    );
    await tester.pump();

    await sendControlKey(tester, LogicalKeyboardKey.keyN);
    await tester.pumpAndSettle();

    final userField = find.descendant(
      of: find.byKey(const ValueKey('presenter-user-notes')),
      matching: find.byType(TextField),
    );
    await tester.enterText(userField, 'Cursusvraag');
    await tester.pump();

    expect(captured, isNotNull);
    expect(captured!.values, contains('Cursusvraag'));
    expect(slides.first.notes, 'Mijn spiekbriefje');

    await tester.pumpWidget(const SizedBox());
  });

  // #607: de publieksweergave had géén bediening — geen dianummer, geen
  // pijlen, geen sluitknop, en nergens stond dat Esc werkt. Wie voor het eerst
  // presenteert moest raden hoe hij eruit kwam, voor een zaal.
  group('bedieningsbalk in publieksweergave', () {
    List<Slide> tweeDias() => [
      Slide.create(SlideType.bullets).copyWith(title: 'Een', bullets: ['a']),
      Slide.create(SlideType.bullets).copyWith(title: 'Twee', bullets: ['b']),
    ];

    testWidgets('staat er niet zolang de muis stilstaat', (tester) async {
      await tester.pumpWidget(_host(tweeDias()));
      await tester.pump();

      // Aanwezig maar volledig doorzichtig: een projectiebeeld hoort geen
      // permanente knoppen te dragen — die staan straks op de foto van de zaal.
      final opacity = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_right),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity.opacity, 0);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('verschijnt bij muisbeweging en verdwijnt weer', (
      tester,
    ) async {
      await tester.pumpWidget(_host(tweeDias()));
      await tester.pump();

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(FullscreenPresenter))),
      );
      await tester.pump();

      expect(
        find.byIcon(Icons.close),
        findsWidgets,
        reason: 'hoe kom ik eruit',
      );
      final zichtbaar = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_right),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(zichtbaar.opacity, 1);

      // En weer weg, zodat de balk niet de rest van de presentatie blijft staan.
      await tester.pump(const Duration(seconds: 4));
      final verborgen = tester.widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byIcon(Icons.chevron_right),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(verborgen.opacity, 0);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('toont geen slidenummer op het projectiebeeld (#864)', (
      tester,
    ) async {
      await tester.pumpWidget(_host(tweeDias()));
      await tester.pump();

      // Balk volledig zichtbaar maken; zelfs dán hoort er geen "1 / 2" op de
      // zaal te staan. Het nummer leidt af en belandt op iedere foto — het
      // blijft in de presenter-cockpit, niet op het projectiebeeld.
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(FullscreenPresenter))),
      );
      await tester.pump();

      expect(find.textContaining(RegExp(r'\d\s*/\s*\d')), findsNothing);
      // De knoppen om verder te komen en eruit te stappen blijven wél (#607).
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byIcon(Icons.close), findsWidgets);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('de pijl brengt je naar de volgende dia', (tester) async {
      await tester.pumpWidget(_host(tweeDias()));
      await tester.pump();

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(FullscreenPresenter))),
      );
      await tester.pump();

      expect(find.text('Een'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pump();
      // Zonder teller bewijst de dia-inhoud zelf de sprong naar de volgende dia.
      expect(find.text('Twee'), findsOneWidget);
      expect(find.text('Een'), findsNothing);

      await tester.pumpWidget(const SizedBox());
    });
  });

  group('online-media-knop in presentatie (#865)', () {
    /// Dual-screen mode vereist een AudienceWindowHandle; we gebruiken de
    /// test-window-controller die ook de rest van deze suite gebruikt.
    Widget dualHost(List<Slide> slides, {bool allowRemoteMedia = false}) {
      return MaterialApp(
        localizationsDelegates: const [
          ...GlobalMaterialLocalizations.delegates,
          FlutterQuillLocalizations.delegate,
        ],
        home: FullscreenPresenter(
          slides: slides,
          projectPath: null,
          themeProfile: const ThemeProfile(),
          initialIndex: 0,
          allowRemoteMedia: allowRemoteMedia,
          audience: AudienceWindowHandle(
            InProcessAudienceController(WindowController.fromWindowId('test')),
            closeImpl: (_) async {},
          ),
        ),
      );
    }

    testWidgets(
      'dual-screen: toont hint bij remote afbeelding en allowRemoteMedia uit',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final slides = [
          Slide.create(
            SlideType.image,
          ).copyWith(imagePath: 'https://example.com/photo.jpg'),
        ];

        await tester.pumpWidget(dualHost(slides));
        await tester.pumpAndSettle();

        expect(find.textContaining('Online media staat uit'), findsWidgets);
      },
    );

    testWidgets(
      'dual-screen: toont geen hint wanneer allowRemoteMedia aan staat',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final slides = [
          Slide.create(
            SlideType.image,
          ).copyWith(imagePath: 'https://example.com/photo.jpg'),
        ];

        await tester.pumpWidget(dualHost(slides, allowRemoteMedia: true));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('Online media staat uit — aanzetten'),
          findsNothing,
        );
      },
    );

    testWidgets('dual-screen: toont geen hint bij lokale afbeelding', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final slides = [
        Slide.create(SlideType.image).copyWith(imagePath: 'media/local.jpg'),
      ];

      await tester.pumpWidget(dualHost(slides));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Online media staat uit — aanzetten'),
        findsNothing,
      );
    });

    testWidgets('een kloktik herbouwt de dia niet (#2683)', (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      debugPresenterViewBuilds = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            ...GlobalMaterialLocalizations.delegates,
            FlutterQuillLocalizations.delegate,
          ],
          home: FullscreenPresenter(
            slides: [
              Slide.create(
                SlideType.bullets,
              ).copyWith(title: 'Een', bullets: ['a']),
            ],
            projectPath: null,
            themeProfile: const ThemeProfile(),
            initialIndex: 0,
            rehearsalMode: true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final built = debugPresenterViewBuilds;
      expect(built, greaterThan(0));

      await tester.pump(const Duration(seconds: 3));

      expect(debugPresenterViewBuilds, built);
    });

    testWidgets(
      'Tab naar Sluiten in de notities blijft daar na een kloktik (#2683)',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          _host([
            Slide.create(
              SlideType.bullets,
            ).copyWith(title: 'Een', bullets: ['a']),
          ]),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await sendControlKey(tester, LogicalKeyboardKey.keyN);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final close = find.byTooltip('Sluiten');
        expect(close, findsOneWidget);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();

        expect(Focus.of(tester.element(close)).hasFocus, isTrue);

        await tester.pump(const Duration(seconds: 2));

        expect(Focus.of(tester.element(close)).hasFocus, isTrue);
      },
    );
  });

  testWidgets('doeltijd vult de voortgangsbalk onder de dia (#3146)', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host([
        Slide.create(SlideType.bullets).copyWith(title: 'Een', bullets: ['a']),
      ], targetDuration: const Duration(seconds: 10)),
    );
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsNothing);

    // `DateTime.now` loopt onder testWidgets op de echte klok, dus de
    // fractie zelf is niet deterministisch — wel dat de balk áán staat en
    // gevuld is: zonder doeltijd-bron zou `p == 0` hem verborgen houden.
    await tester.pump(const Duration(seconds: 5));
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, greaterThan(0));
    expect(bar.value, lessThan(1));
  });
}
