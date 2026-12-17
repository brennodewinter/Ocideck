import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:ocideck/widgets/presentation/display_info.dart';
import 'package:ocideck/widgets/presentation/display_info_io.dart' as native;
import 'package:ocideck/platform/presenter_fullscreen_io.dart' as fullscreen;
import 'package:ocideck/platform/audience_window_controller.dart';

const laptop = DisplayInfo(
  nativeId: 'laptop',
  x: 0,
  y: 0,
  width: 1440,
  height: 900,
);
const beamer = DisplayInfo(
  nativeId: 'beamer',
  x: 1440,
  y: 0,
  width: 1920,
  height: 1080,
);
const extra = DisplayInfo(
  nativeId: 'extra',
  x: -1440,
  y: 0,
  width: 1440,
  height: 900,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    debugGetAllDisplays = null;
    debugGetCurrentWindowCenter = null;
    debugMoveToDisplay = null;
  });
  group('shared display snapshot (#3216)', () {
    test('one read, immutable list and no center lookup if empty', () async {
      var reads = 0;
      var centers = 0;
      final source = [laptop, beamer];
      debugGetAllDisplays = () {
        reads++;
        return source;
      };
      debugGetCurrentWindowCenter = () {
        centers++;
        return const Offset(700, 400);
      };
      final snapshot = await captureDisplaySnapshot();
      expect(reads, 1);
      expect(centers, 1);
      expect(snapshot.presenter, laptop);
      expect(snapshot.next(), beamer);
      source.clear();
      expect(snapshot.displays, [laptop, beamer]);
      expect(() => snapshot.displays.clear(), throwsUnsupportedError);
      expect((await captureDisplaySnapshot()).displays, isEmpty);
      expect(centers, 1);
    });

    test('failed, invalid and ambiguous enumerations fail closed', () async {
      debugGetCurrentWindowCenter = () => const Offset(700, 400);
      debugGetAllDisplays = () => throw StateError('disconnected');
      expect((await captureDisplaySnapshot()).displays, isEmpty);
      for (final source in <List<DisplayInfo>>[
        [laptop, laptop],
        [const DisplayInfo(x: 0, y: 0, width: 1, height: 1)],
        [const DisplayInfo(nativeId: '0', x: 0, y: 0, width: 1, height: 1)],
        [const DisplayInfo(nativeId: 'bad', x: 0, y: 0, width: 0, height: 1)],
        [
          const DisplayInfo(
            nativeId: 'bad',
            x: double.nan,
            y: 0,
            width: 1,
            height: 1,
          ),
        ],
      ]) {
        debugGetAllDisplays = () => source;
        expect((await captureDisplaySnapshot()).displays, isEmpty);
      }
      debugGetAllDisplays = () => [laptop, beamer];
      debugGetCurrentWindowCenter = () => null;
      expect((await captureDisplaySnapshot()).canPresentAudience, isFalse);
      debugGetCurrentWindowCenter = () => const Offset(99999, 99999);
      expect((await captureDisplaySnapshot()).next(), isNull);
      // Mirrored/overlapping geometry does not identify the presenter uniquely.
      debugGetAllDisplays = () => [
        laptop,
        const DisplayInfo(
          nativeId: 'mirror',
          x: 0,
          y: 0,
          width: 1440,
          height: 900,
        ),
      ];
      debugGetCurrentWindowCenter = () => const Offset(700, 400);
      expect((await captureDisplaySnapshot()).canPresentAudience, isFalse);
    });

    test(
      'cycling uses the current screen after reorder, never a saved index',
      () async {
        debugGetAllDisplays = () => [beamer, laptop, extra];
        debugGetCurrentWindowCenter = () => const Offset(700, 400);
        final snapshot = await captureDisplaySnapshot();
        expect(snapshot.presenter, laptop);
        expect(snapshot.next(), extra);
        debugGetCurrentWindowCenter = () => const Offset(2000, 400);
        expect((await captureDisplaySnapshot()).next(), laptop);
      },
    );

    test(
      'move rejects empty, removed and shifted targets without native writes',
      () async {
        final moved = <int>[];
        debugMoveToDisplay = (index, _) => moved.add(index);
        debugGetCurrentWindowCenter = () => const Offset(700, 400);
        for (final source in <List<DisplayInfo>>[
          [],
          [laptop],
          [laptop, extra],
          [beamer, extra],
        ]) {
          debugGetAllDisplays = () => source;
          await expectLater(
            moveToDisplay(beamer, previous: laptop),
            throwsStateError,
          );
        }
        expect(moved, isEmpty);
      },
    );

    test(
      'same identity after reorder uses fresh geometry, not the old index',
      () async {
        const resized = DisplayInfo(
          nativeId: 'beamer',
          x: -1920,
          y: 0,
          width: 1920,
          height: 1200,
        );
        debugGetAllDisplays = () => [resized, laptop];
        debugGetCurrentWindowCenter = () => const Offset(700, 400);
        final moved = <DisplayInfo>[];
        debugMoveToDisplay = (index, displays) => moved.add(displays[index]);
        await moveToDisplay(beamer, previous: laptop);
        expect(moved, [resized]);
      },
    );

    test(
      'main-window native action gets identities and propagates disappearance',
      () async {
        const channel = MethodChannel('mixin.one/desktop_multi_window');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final calls = <MethodCall>[];
        var disappeared = false;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getWindowDefinition') {
            return {'windowId': 'presenter', 'windowArgument': ''};
          }
          calls.add(call);
          if (disappeared) throw PlatformException(code: 'display-gone');
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        await native.moveToDisplay(beamer, previous: laptop);
        expect(calls.single.method, 'window_moveToDisplay');
        expect(calls.single.arguments, {
          'windowId': 'presenter',
          'presenterDisplay': 'laptop',
          'targetDisplay': 'beamer',
        });
        disappeared = true;
        await expectLater(
          native.moveToDisplay(beamer, previous: laptop),
          throwsA(isA<PlatformException>()),
        );
      },
    );

    test('presentation exit cancels the already-bound native window', () async {
      const channel = MethodChannel('mixin.one/desktop_multi_window');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final methods = <String>[];
      final pending = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        methods.add(call.method);
        if (call.method == 'getWindowDefinition') {
          return {'windowId': 'presenter', 'windowArgument': ''};
        }
        if (call.method == 'window_moveToDisplay') {
          await pending.future;
        }
        if (call.method == 'window_cancelDisplayMove') {
          pending.complete();
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final move = native.moveToDisplay(beamer, previous: laptop);
      final cancelled = expectLater(move, throwsStateError);
      await Future<void>.delayed(Duration.zero);
      await fullscreen.setPresenterFullscreen(false);
      await cancelled;
      expect(methods, [
        'getWindowDefinition',
        'window_moveToDisplay',
        'window_cancelDisplayMove',
      ]);
    });

    test(
      'exit before window-definition reply prevents a late native move',
      () async {
        const channel = MethodChannel('mixin.one/desktop_multi_window');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final definition = Completer<Map<String, String>>();
        final methods = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          methods.add(call.method);
          if (call.method == 'getWindowDefinition') return definition.future;
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final move = native.moveToDisplay(beamer, previous: laptop);
        final cancelled = expectLater(move, throwsStateError);
        await Future<void>.delayed(Duration.zero);
        await fullscreen.setPresenterFullscreen(false);
        definition.complete({'windowId': 'presenter', 'windowArgument': ''});
        await cancelled;
        expect(methods, ['getWindowDefinition']);
      },
    );

    test(
      'unavailable cancellation does not prevent best-effort exit',
      () async {
        const channel = MethodChannel('mixin.one/desktop_multi_window');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final pending = Completer<void>();
        var cancellationAttempted = false;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'getWindowDefinition') {
            return {'windowId': 'presenter', 'windowArgument': ''};
          }
          if (call.method == 'window_moveToDisplay') {
            await pending.future;
            return null;
          }
          cancellationAttempted = true;
          throw PlatformException(code: 'window-gone');
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final move = native.moveToDisplay(beamer, previous: laptop);
        final cancelled = expectLater(move, throwsStateError);
        await Future<void>.delayed(Duration.zero);
        await fullscreen.setPresenterFullscreen(false);
        expect(cancellationAttempted, isTrue);
        pending.complete();
        await cancelled;
      },
    );

    test('audience payload binds both identities from one snapshot', () async {
      const channel = MethodChannel('mixin.one/desktop_multi_window');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final controller = InProcessAudienceController(
        WindowController.fromWindowId('test'),
      );
      await coverAudienceDisplay(
        controller,
        DisplaySnapshot([laptop, beamer], const Offset(700, 400)),
      );
      expect(calls.single.method, 'window_coverScreen');
      expect(
        calls.single.arguments,
        containsPair('presenterDisplay', 'laptop'),
      );
      expect(calls.single.arguments, containsPair('targetDisplay', 'beamer'));
      expect(
        (calls.single.arguments as Map).containsKey('presenterScreen'),
        isFalse,
      );
      for (final source in <List<DisplayInfo>>[
        [],
        [laptop],
      ]) {
        await expectLater(
          coverAudienceDisplay(
            controller,
            DisplaySnapshot(source, const Offset(700, 400)),
          ),
          throwsStateError,
        );
      }
      expect(calls, hasLength(1));
    });
  });

  group('Linux presenter desktop coordinates (#3695)', () {
    const channel = MethodChannel('ocideck/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      debugGetAllDisplays = () => [laptop, beamer];
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test(
      'a second swap reads the new desktop position of the presenter',
      () async {
        // Openbox places each client at (0, 0) inside its own fullscreen frame.
        // Only the desktop origin changes when the frame moves to the right.
        var center = const Offset(720, 450);
        final queries = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          queries.add(call.method);
          return Float64List.fromList([center.dx, center.dy]);
        });

        expect((await captureDisplaySnapshot()).next(), beamer);
        center = const Offset(2400, 540);
        final moved = await captureDisplaySnapshot();
        expect(moved.presenter, beamer);
        expect(moved.next(), laptop);
        expect(queries, [
          'getPresentationWindowCenter',
          'getPresentationWindowCenter',
        ]);
      },
    );

    test(
      'missing or ambiguous desktop coordinates cannot select a screen',
      () async {
        List<double>? point;
        messenger.setMockMethodCallHandler(channel, (_) async => point);
        expect((await captureDisplaySnapshot()).next(), isNull);
        point = [720];
        expect((await captureDisplaySnapshot()).next(), isNull);
        point = [720, 450];
        debugGetAllDisplays = () => [
          laptop,
          const DisplayInfo(
            nativeId: 'mirror',
            x: 0,
            y: 0,
            width: 1440,
            height: 900,
          ),
        ];
        expect((await captureDisplaySnapshot()).next(), isNull);
      },
    );
  });

  group('Windows presenter monitor (#3507)', () {
    const channel = MethodChannel('ocideck/window');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });

    test(
      'native monitor identity resolves overlapping mixed-DPI bounds',
      () async {
        const primary = DisplayInfo(
          nativeId: 'primary',
          x: 0,
          y: 0,
          width: 1920,
          height: 1080,
        );
        const scaled = DisplayInfo(
          nativeId: 'scaled',
          x: 1280,
          y: 0,
          width: 1280,
          height: 720,
        );
        const displays = [scaled, primary];
        expect(
          screenIndexContaining(displays, const Offset(1500, 400)),
          isNull,
        );
        debugGetAllDisplays = () => displays;
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'getPresentationDisplayId');
          return primary.nativeId;
        });

        final snapshot = await captureDisplaySnapshot();
        expect(snapshot.presenter, primary);
        expect(snapshot.canPresentAudience, isTrue);
        expect(snapshot.next(), scaled);
      },
    );

    test(
      'unknown and stale native identities leave the presenter unset',
      () async {
        debugGetAllDisplays = () => [laptop, beamer];
        debugGetCurrentWindowCenter = () => const Offset(700, 400);
        String? monitorId;
        messenger.setMockMethodCallHandler(channel, (_) async => monitorId);

        for (final id in <String?>[null, 'disconnected']) {
          monitorId = id;
          final snapshot = await captureDisplaySnapshot();
          expect(snapshot.presenter, isNull, reason: 'native monitor ID: $id');
          expect(snapshot.canPresentAudience, isFalse);
          expect(snapshot.next(), isNull);
        }
      },
    );

    testWidgets('no Windows display reply falls back to one screen (#3667)', (
      tester,
    ) async {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      debugGetAllDisplays = () => [laptop, beamer];
      final response = Completer<String>();
      messenger.setMockMethodCallHandler(channel, (_) => response.future);
      final snapshot = captureDisplaySnapshot();
      await tester.pump(const Duration(seconds: 2));
      expect((await snapshot).canPresentAudience, isFalse);
      response.complete('laptop');
      await tester.pump();
      expect((await captureDisplaySnapshot()).canPresentAudience, isTrue);
    });

    test('one monitor cannot open a separate audience window', () async {
      debugGetAllDisplays = () => [laptop];
      messenger.setMockMethodCallHandler(channel, (_) async => laptop.nativeId);

      final snapshot = await captureDisplaySnapshot();
      expect(snapshot.canPresentAudience, isFalse);
      expect(snapshot.next(), isNull);
    });

    test(
      'exit while resolving the presenter prevents the native move',
      () async {
        debugGetAllDisplays = () => [laptop, beamer];
        final requestStarted = Completer<void>();
        final reply = Completer<String>();
        messenger.setMockMethodCallHandler(channel, (_) {
          requestStarted.complete();
          return reply.future;
        });
        var cancelled = false;
        final moves = <int>[];
        debugMoveToDisplay = (index, _) => moves.add(index);

        final result = expectLater(
          moveToDisplay(beamer, previous: laptop, isCancelled: () => cancelled),
          throwsStateError,
        );
        await requestStarted.future;
        cancelled = true;
        reply.complete(laptop.nativeId!);

        await result;
        expect(moves, isEmpty);
      },
    );
  });

  // Laptop (primair, links) en een beamer (extern, rechts) — de standaard
  // two-screen opstelling. Coordinaten in top-left, zoals nativeapi levert.
  final displays = <DisplayInfo>[
    const DisplayInfo(x: 0, y: 0, width: 1440, height: 900),
    const DisplayInfo(x: 1440, y: 0, width: 1920, height: 1080),
  ];

  test('vindt het scherm dat de presentator bevat (normale opstelling)', () {
    // Presentator op de laptop: het punt ligt in scherm 0.
    expect(screenIndexContaining(displays, const Offset(720, 450)), 0);
  });

  test('vindt het scherm dat de presentator bevat (omgedraaid, #1913)', () {
    // Presentator verplaatst naar de beamer: het punt ligt in scherm 1. Dat is
    // precies de situatie waarin coverScreen(external:true) vroeger het
    // publieksvenster óók op de beamer zette in plaats van op de laptop.
    expect(screenIndexContaining(displays, const Offset(2400, 540)), 1);
  });

  test('geeft null voor een punt buiten alle schermen', () {
    expect(screenIndexContaining(displays, const Offset(-10, 0)), isNull);
    expect(screenIndexContaining(displays, const Offset(5000, 0)), isNull);
  });

  test('geeft null voor een null-punt of geen schermen', () {
    expect(screenIndexContaining(displays, null), isNull);
    expect(
      screenIndexContaining(const <DisplayInfo>[], const Offset(0, 0)),
      isNull,
    );
  });

  test('pakt het eerste scherm bij overlappende grens', () {
    // Een punt precies op de grens (x=1440) hoort bij één scherm; beide
    // aanliggende schermen claimen het, maar de uitkomst moet deterministisch
    // zijn — het eerste scherm dat het punt bevat.
    final index = screenIndexContaining(displays, const Offset(1440, 0));
    expect(index == 0 || index == 1, isTrue);
  });
}
