import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:ocideck/models/annotation.dart';
import 'package:ocideck/platform/audience_window_controller.dart';
import 'package:ocideck/models/chart.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/image_callout.dart';
import 'package:ocideck/models/improvement_y01.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/markdown_service.dart';
import 'package:ocideck/widgets/presentation/annotation_overlay.dart';
import 'package:ocideck/widgets/presentation/audience_window.dart';
import 'package:ocideck/widgets/presentation/cost_overlay.dart';
import 'package:ocideck/widgets/presentation/display_info.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';
import 'package:ocideck/widgets/slides/previews/slide_preview_support.dart';

/// A small but representative deck: a title slide plus a bullets slide, enough
/// to exercise the audience window's markdown parsing and slide rendering.
const String _deckMarkdown =
    '---\n'
    'title: Audience Demo\n'
    'theme: ocideck\n'
    'organization: ACME\n'
    '---\n'
    '# Welkom\n'
    '\n'
    '## Onderwerpen\n'
    '\n'
    '- Eerste punt\n'
    '- Tweede punt\n';

/// Pump the audience window with the given args on a generous surface so the
/// letterboxed 16:9 canvas never trips a RenderFlex overflow.
Future<void> _pumpAudience(
  WidgetTester tester,
  Map<String, dynamic> args,
) async {
  tester.view.physicalSize = const Size(1280, 720);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(AudienceWindowApp(args: args));
  await tester.pump();
}

/// Twee losse dia's, gescheiden door een `---`. Het deck hierboven is één dia
/// (kop, tussenkop en bullets horen daar bij elkaar), dus daarmee valt niet te
/// zien óf de beamer meebeweegt: elke index toont dezelfde tekst.
const String _twoSlideMarkdown =
    '---\n'
    'title: Audience Demo\n'
    'theme: ocideck\n'
    '---\n'
    '# Welkom\n'
    '\n'
    '---\n'
    '\n'
    '# Tweede dia\n'
    '\n'
    '- Eerste punt\n';

String get _longTimelineMarkdown =>
    '---\n'
    'title: Tijdlijn Demo\n'
    'theme: ocideck\n'
    '---\n'
    '<!-- _class: timeline timeline-horizontal timeline-static -->\n'
    '# Lange tijdlijn\n\n'
    '${[for (var i = 1; i <= 18; i++) '- $i :: Gebeurtenis $i'].join('\n')}\n';

const _bridge = MethodChannel('mixin.one/desktop_multi_window/channels');

/// Laat de presenter een bericht sturen zoals hij dat over de vensterbrug doet.
/// De brug moet ook uitgaand gemockt zijn, anders registreert de ontvanger
/// zijn handler niet en komt er niets aan.
Future<void> _fromPresenter(
  WidgetTester tester,
  String method, [
  Object? arguments,
]) => tester.binding.defaultBinaryMessenger.handlePlatformMessage(
  _bridge.name,
  _bridge.codec.encodeMethodCall(
    MethodCall('methodCall', {
      'channel': 'ocideck/audience',
      'method': method,
      'arguments': arguments,
    }),
  ),
  (_) {},
);

void _mockBridge(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    _bridge,
    (call) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _bridge,
      null,
    ),
  );
}

void main() {
  testWidgets('late X11 creation is parked and reused after timeout (#3667)', (
    tester,
  ) async {
    const channel = MethodChannel('mixin.one/desktop_multi_window');
    final messenger = tester.binding.defaultBinaryMessenger;
    final created = Completer<String>();
    var creates = 0;
    var hides = 0;
    final reopened = <Object?>[];
    messenger.setMockMethodCallHandler(_bridge, (call) async {
      if (call.method == 'invokeMethod' &&
          (call.arguments as Map)['method'] == 'reopen') {
        reopened.add(((call.arguments as Map)['arguments'] as Map)['envelope']);
      }
      return null;
    });
    AudienceWindowHandle.debugForceInProcessAudience = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method.startsWith('create')) {
        creates++;
        return created.future;
      }
      if (call.method == 'window_hide') hides++;
      return null;
    });
    addTearDown(() {
      AudienceWindowHandle.debugForceInProcessAudience = false;
      AudienceWindowHandle.debugClearParked();
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(_bridge, null);
    });
    final failed = expectLater(
      AudienceWindowHandle.open('{}', parkOnClose: true),
      throwsA(isA<TimeoutException>()),
    );
    await tester.pump(const Duration(seconds: 5));
    await failed;
    // De gebruiker begint opnieuw voordat de eerste engine is aangekomen.
    final retry = AudienceWindowHandle.open('{"index":1}', parkOnClose: true);
    await tester.pump();
    expect(creates, 1);
    expect(reopened, isEmpty);
    created.complete('late');
    await tester.pump();
    final next = await retry;
    expect(hides, 2);
    expect(next.controller.windowId, 'late');
    expect(creates, 1);
    expect(reopened, [
      {'index': 1},
    ]);
    await next.close();
  });

  testWidgets('a stalled X11 creation bounds retries until it fails (#3667)', (
    tester,
  ) async {
    const channel = MethodChannel('mixin.one/desktop_multi_window');
    final messenger = tester.binding.defaultBinaryMessenger;
    final created = Completer<String>();
    var creates = 0;
    AudienceWindowHandle.debugForceInProcessAudience = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (!call.method.startsWith('create')) return null;
      if (++creates == 1) return created.future;
      return 'new';
    });
    addTearDown(() {
      AudienceWindowHandle.debugForceInProcessAudience = false;
      AudienceWindowHandle.debugClearParked();
      messenger.setMockMethodCallHandler(channel, null);
    });
    Future<AudienceWindowHandle> open() =>
        AudienceWindowHandle.open('{}', parkOnClose: true);
    final first = expectLater(open(), throwsA(isA<TimeoutException>()));
    await tester.pump(const Duration(seconds: 5));
    await first;
    final retry = expectLater(open(), throwsA(isA<TimeoutException>()));
    await expectLater(open(), throwsStateError);
    await tester.pump(const Duration(seconds: 2));
    await retry;
    expect(creates, 1);
    created.completeError(PlatformException(code: 'CREATE_FAILED'));
    await tester.pump();
    final next = await open();
    expect(next.controller.windowId, 'new');
    expect(creates, 2);
    await next.close();
  });

  testWidgets('only loss of a chosen display ends the audience (#3667)', (
    tester,
  ) async {
    const channel = MethodChannel('mixin.one/desktop_multi_window');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    const desk = DisplayInfo(
      nativeId: 'desk',
      x: 0,
      y: 0,
      width: 900,
      height: 600,
    );
    const wall = DisplayInfo(
      nativeId: 'wall',
      x: 900,
      y: 0,
      width: 900,
      height: 600,
    );
    const spare = DisplayInfo(
      nativeId: 'spare',
      x: -900,
      y: 0,
      width: 900,
      height: 600,
    );
    final initial = DisplaySnapshot([desk, wall, spare], Offset.zero);
    var displays = initial.displays;
    debugGetAllDisplays = () => displays;
    debugGetCurrentWindowCenter = () => Offset.zero;
    addTearDown(() {
      debugGetAllDisplays = null;
      debugGetCurrentWindowCenter = null;
      messenger.setMockMethodCallHandler(channel, null);
    });
    const tick = Duration(seconds: 1);
    for (final remaining in [
      [desk],
      [desk, spare],
      [spare, wall],
    ]) {
      var lost = 0;
      var closed = 0;
      final handle = AudienceWindowHandle(
        InProcessAudienceController(WindowController.fromWindowId('display')),
        closeImpl: (_) async {
          closed++;
        },
      );
      await handle.cover(initial, target: wall);
      handle.onDisconnect(() => lost++);
      displays = [];
      await tester.pump(tick);
      displays = [desk, wall];
      await tester.pump(tick);
      expect(lost, 0);
      expect(closed, 0);
      await handle.cover(initial, presenter: wall, target: desk);
      await tester.pump(tick);
      expect(handle.isClosed, isFalse);
      displays = remaining;
      await tester.pump(tick);
      await tester.pump(tick);
      expect(lost, 1);
      expect(closed, 1);
      expect(handle.isClosed, isTrue);
    }
  });

  testWidgets('a late cover cannot overwrite the next placement (#3667)', (
    tester,
  ) async {
    const channel = MethodChannel('mixin.one/desktop_multi_window');
    final messenger = tester.binding.defaultBinaryMessenger;
    final stalled = Completer<void>();
    var covers = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'window_coverScreen' && ++covers == 1) {
        await stalled.future;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const laptop = DisplayInfo(
      nativeId: 'laptop',
      x: 0,
      y: 0,
      width: 900,
      height: 600,
    );
    const projector = DisplayInfo(
      nativeId: 'projector',
      x: -1200,
      y: 0,
      width: 1200,
      height: 900,
    );
    final screens = DisplaySnapshot([laptop, projector], Offset.zero);
    final handle = AudienceWindowHandle(
      InProcessAudienceController(WindowController.fromWindowId('late')),
      parkOnClose: false,
    );
    final failed = expectLater(
      handle.cover(screens),
      throwsA(isA<TimeoutException>()),
    );
    await tester.pump(const Duration(seconds: 5));
    await failed;
    expect(handle.displayId, isNull);
    await handle.cover(screens, presenter: projector);
    stalled.complete();
    await tester.pump();
    expect(handle.displayId, 'laptop');
    await handle.close();
  });

  testWidgets(
    'document does not poll absent presenter on open or reuse (#3667)',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      var ready = 0;
      messenger.setMockMethodCallHandler(_bridge, (call) async {
        if (call.method == 'invokeMethod' &&
            (call.arguments as Map)['method'] == 'ready') {
          ready++;
          throw PlatformException(code: 'CHANNEL_UNREGISTERED');
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_bridge, null));
      const document = {'kind': 'document', 'markdown': '# Document'};
      await _pumpAudience(tester, document);
      await tester.pump(const Duration(milliseconds: 100));
      expect(ready, 0);
      await _fromPresenter(tester, 'reopen', {
        'envelope': {'markdown': _twoSlideMarkdown},
      });
      await tester.pump();
      expect(ready, 1);
      await _fromPresenter(tester, 'reopen', {'envelope': document});
      await tester.pump(const Duration(milliseconds: 200));
      expect(ready, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final type in [SlideType.bullets, SlideType.bulletsImage]) {
    testWidgets('publiek volgt bulletstappen en terugstappen: $type', (
      tester,
    ) async {
      _mockBridge(tester);
      final markdown = MarkdownService().generateDeck(
        Deck(
          title: 'Stappen',
          slides: [
            Slide.create(type).copyWith(
              title: 'Onderwerpen',
              bullets: ['Eerste punt', '\tSubpunt', 'Tweede punt'],
              calloutReveal: BulletRevealMode.steps,
            ),
          ],
        ),
      );
      await _pumpAudience(tester, {'markdown': markdown, 'index': 0});
      await tester.pumpAndSettle();
      expect(find.text('Eerste punt').hitTestable(), findsNothing);
      await _fromPresenter(tester, 'update', {
        'index': 0,
        'stepIndex': 1,
        'seq': 1,
      });
      await tester.pump();
      expect(find.text('Eerste punt').hitTestable(), findsOneWidget);
      expect(find.text('Subpunt').hitTestable(), findsOneWidget);
      expect(find.text('Tweede punt').hitTestable(), findsNothing);
      await _fromPresenter(tester, 'update', {
        'index': 0,
        'stepIndex': 2,
        'seq': 2,
      });
      await tester.pump();
      expect(find.text('Tweede punt').hitTestable(), findsOneWidget);
      await _fromPresenter(tester, 'update', {
        'index': 0,
        'stepIndex': 0,
        'seq': 3,
      });
      await tester.pump();
      expect(find.text('Eerste punt').hitTestable(), findsNothing);
    });
  }

  testWidgets('remote image base survives a live deck update', (tester) async {
    _mockBridge(tester);
    const base = 'https://example.test/slides/deck.md';
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _deckMarkdown,
      'index': 0,
      'remoteAssetBase': base,
    });
    expect(
      tester.widget<DeckAssetScope>(find.byType(DeckAssetScope).first).deckUrl,
      base,
    );
    await _fromPresenter(tester, 'replaceDeck', {
      'markdown': _twoSlideMarkdown,
      'index': 1,
    });
    await tester.pump();
    expect(
      tester.widget<DeckAssetScope>(find.byType(DeckAssetScope).first).deckUrl,
      base,
    );
    expect(find.text('Tweede dia'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'renders a normal slide from the markdown args without throwing',
    (tester) async {
      await _pumpAudience(tester, <String, dynamic>{
        'markdown': _deckMarkdown,
        'index': 0,
      });

      expect(tester.takeException(), isNull);
      expect(find.byType(AudienceWindowApp), findsOneWidget);
      expect(find.text('Welkom'), findsOneWidget);

      // Dispose so the method-call handler is detached cleanly.
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('announces when the audience channel is ready', (tester) async {
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final sent = <String>[];
    var registrations = 0;
    var readyAttempts = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'registerMethodHandler') {
        registrations++;
        if (registrations == 1) {
          throw MissingPluginException('secondary engine is still starting');
        }
      }
      if (call.method == 'invokeMethod') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        final method = args['method'];
        if (method is String) sent.add(method);
        if (method == 'ready' && ++readyAttempts == 1) {
          throw PlatformException(
            code: 'CHANNEL_UNREGISTERED',
            message: 'presenter handler is still starting',
          );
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

    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _twoSlideMarkdown,
      'index': 0,
    });
    await tester.pump(const Duration(milliseconds: 60));

    await tester.tap(find.text('Welkom'));
    await tester.pump();
    expect(sent, isNot(contains('next')));

    await tester.pump(const Duration(milliseconds: 60));

    expect(registrations, 2);
    expect(readyAttempts, 2);
    expect(sent, contains('next'));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a permanent channel failure stops retrying and drops input', (
    tester,
  ) async {
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    var registrations = 0;
    var invocations = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'registerMethodHandler') {
        registrations++;
        throw PlatformException(
          code: 'CHANNEL_MODE_CONFLICT',
          message: 'channel has an incompatible owner',
        );
      }
      if (call.method == 'invokeMethod') invocations++;
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _twoSlideMarkdown,
      'index': 0,
    });
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('Welkom'));
    await tester.pump();

    expect(registrations, 1);
    expect(invocations, 0);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('honours the starting index from the args', (tester) async {
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _deckMarkdown,
      'index': 1,
    });

    expect(tester.takeException(), isNull);
    // The second slide carries the bullet content, not the title slide's text.
    expect(find.text('Eerste punt'), findsOneWidget);
    expect(find.text('Tweede punt'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'a chartHover from the presenter highlights the slice on the beamer',
    (tester) async {
      // The beamer follows the presenter's chart hover the way it follows a
      // mermaid view: a channel message, applied only when it is on that slide.
      const chartSpec = ChartSpec(
        type: ChartType.pie,
        title: 'Verdeling',
        x: ['Team A', 'Team B'],
        series: [
          ChartSeries(name: 'Gereed', data: [70, 40]),
        ],
      );
      final chartDeck =
          '---\n'
          'title: Chart Demo\n'
          'theme: ocideck\n'
          '---\n'
          '<!-- _class: chart -->\n'
          '```chart\n'
          '${chartSpec.toBlock()}\n'
          '```\n';

      _mockBridge(tester);
      await _pumpAudience(tester, <String, dynamic>{
        'markdown': chartDeck,
        'index': 0,
      });
      // The chart slide is on screen, and idle: no hover tooltip yet.
      expect(find.text('Verdeling'), findsOneWidget);
      expect(find.byKey(const ValueKey('pie-hover-tooltip')), findsNothing);

      // The presenter points at the first slice.
      await _fromPresenter(tester, 'chartHover', {
        'seq': 1,
        'index': 0,
        'hover': {'c': 0},
      });
      await tester.pump();
      expect(find.byKey(const ValueKey('pie-hover-tooltip')), findsOneWidget);

      // A hover meant for another slide is ignored — it must never land here.
      await _fromPresenter(tester, 'chartHover', {
        'seq': 2,
        'index': 1,
        'hover': {'c': 1},
      });
      await tester.pump();
      expect(find.byKey(const ValueKey('pie-hover-tooltip')), findsOneWidget);

      // The presenter's pointer leaves the chart: the highlight clears.
      await _fromPresenter(tester, 'chartHover', {
        'seq': 4,
        'index': 0,
        'hover': null,
      });
      await tester.pump();
      expect(find.byKey(const ValueKey('pie-hover-tooltip')), findsNothing);

      // Een ouder hoverbericht dat na de clear aankomt mag de markering niet
      // opnieuw aanzetten. Method-channel-aanroepen zijn niet geordend.
      await _fromPresenter(tester, 'chartHover', {
        'seq': 3,
        'index': 0,
        'hover': {'c': 1},
      });
      await tester.pump();
      expect(find.byKey(const ValueKey('pie-hover-tooltip')), findsNothing);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'a timelineView from the presenter moves only the current slide',
    (tester) async {
      _mockBridge(tester);
      await _pumpAudience(tester, <String, dynamic>{
        'markdown': _longTimelineMarkdown,
        'index': 0,
      });
      final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(scrollable.position.pixels, 0);

      await _fromPresenter(tester, 'timelineView', {
        'index': 0,
        'fraction': 0.75,
      });
      await tester.pump();
      expect(
        scrollable.position.pixels,
        closeTo(scrollable.position.maxScrollExtent * 0.75, 1),
      );

      final acceptedOffset = scrollable.position.pixels;
      await _fromPresenter(tester, 'timelineView', {
        'index': 1,
        'fraction': 0.1,
      });
      await tester.pump();
      expect(scrollable.position.pixels, acceptedOffset);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('renders an empty (no-slides) deck as a blank surface', (
    tester,
  ) async {
    await _pumpAudience(tester, <String, dynamic>{'markdown': ''});

    // An empty deck collapses to SizedBox.shrink; it must still build cleanly.
    expect(tester.takeException(), isNull);
    expect(find.byType(AudienceWindowApp), findsOneWidget);
    expect(find.text('Welkom'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'renders with classification watermark and remote media enabled',
    (tester) async {
      await _pumpAudience(tester, <String, dynamic>{
        'markdown': _deckMarkdown,
        'index': 0,
        'classificationWatermarkEnabled': true,
        'allowRemoteMedia': true,
      });

      expect(tester.takeException(), isNull);
      expect(find.byType(AudienceWindowApp), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('tolerates missing optional args and out-of-range index', (
    tester,
  ) async {
    // No index supplied (defaults to 0) and an absent projectPath/ink map: the
    // window should still parse the deck and render the first slide.
    await _pumpAudience(tester, <String, dynamic>{'markdown': _deckMarkdown});

    expect(tester.takeException(), isNull);
    expect(find.text('Welkom'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Windows forwards Escape without claiming native focus (#3667)', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final keys = <int>[];
    messenger.setMockMethodCallHandler(_bridge, (call) async {
      if (call.method != 'invokeMethod') return null;
      final message = call.arguments as Map;
      if (message['method'] == 'key') {
        keys.add((message['arguments'] as Map)['keyId'] as int);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_bridge, null));
    tester.platformDispatcher.resetFocusedViewTestValues();
    addTearDown(tester.platformDispatcher.resetFocusedViewTestValues);
    const app = AudienceWindowApp(args: {'markdown': _deckMarkdown});
    await tester.pumpWidget(
      windowsAudienceView(tester.view, app),
      wrapWithView: false,
    );
    await tester.pump();
    expect(tester.platformDispatcher.testFocusEvents, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(keys, [LogicalKeyboardKey.escape.keyId]);
    expect(tester.platformDispatcher.testFocusEvents, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Linux forwards S once on release and forgets it on reopen (#3695)',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      final keys = <int>[];
      messenger.setMockMethodCallHandler(_bridge, (call) async {
        if (call.method != 'invokeMethod') return null;
        final message = call.arguments as Map;
        if (message['method'] == 'key') {
          keys.add((message['arguments'] as Map)['keyId'] as int);
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(_bridge, null));
      const args = {'markdown': _deckMarkdown};
      await _pumpAudience(tester, args);
      const key = LogicalKeyboardKey.keyS;
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyRepeatEvent(key);
      await tester.pump();
      expect(keys, isEmpty);
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      expect(keys, [key.keyId]);
      await tester.sendKeyDownEvent(key);
      await _fromPresenter(tester, 'reopen', {'envelope': args});
      await tester.pump();
      await tester.sendKeyUpEvent(key);
      await tester.pump();
      expect(keys, [key.keyId]);
      await tester.sendKeyEvent(key);
      await tester.pump();
      expect(keys, [key.keyId, key.keyId]);
      await tester.pumpWidget(const SizedBox());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets('Ctrl/Cmd + W asks the presenter to close the presentation', (
    tester,
  ) async {
    // The beamer forwards navigation and exit over a desktop_multi_window
    // channel; intercept it to confirm an 'exit' request is sent.
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final sent = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        final method = args['method'];
        if (method is String) sent.add(method);
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );

    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _deckMarkdown,
      'index': 0,
    });

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyW);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(sent, contains('exit'));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('other keys travel to the presenter instead of dying here', (
    tester,
  ) async {
    // Het beamervenster is een eigen venster met een eigen engine: pakt het de
    // toetsenbordfocus, dan is dit de enige weg terug naar de sneltoetsen van
    // de presentatie. Vroeger slikte dit venster alles behalve Cmd+W op —
    // Escape kwam dus nooit aan, en wie in een tabel stond te typen zat vast.
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    final sent = <String, Object?>{};
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod') {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        if (args['method'] == 'key') {
          sent.addAll(Map<String, dynamic>.from(args['arguments'] as Map));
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

    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _deckMarkdown,
      'index': 0,
    });

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();

    // De modifiers reizen mee: de presenterkant draait op een eigen engine en
    // kan ze daar niet uitlezen.
    expect(sent['keyId'], LogicalKeyboardKey.escape.keyId);
    expect(sent['shift'], isTrue);
    expect(sent['meta'], isFalse);
    expect(sent['control'], isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the beamer follows the presenter and blanks on command', (
    tester,
  ) async {
    // De hele reden van bestaan van dit venster: in de pas blijven met de
    // laptop. Zonder deze toets is een beamer die op de vorige slide blijft
    // hangen pas in de zaal te merken.
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _twoSlideMarkdown,
      'index': 0,
    });
    // De ontvanger registreert zijn handler asynchroon over dezelfde brug.
    await tester.pumpAndSettle();
    expect(find.text('Welkom'), findsOneWidget);

    await _fromPresenter(tester, 'update', {'index': 1, 'seq': 1});
    await tester.pump();
    expect(find.text('Welkom'), findsNothing);
    expect(find.text('Tweede dia'), findsOneWidget);

    // Zwart scherm (B op de presenter): de zaal ziet niets van de dia.
    await _fromPresenter(tester, 'update', {'index': 1, 'seq': 2, 'blank': 1});
    await tester.pump();
    expect(find.text('Tweede dia'), findsNothing);

    // En terug.
    await _fromPresenter(tester, 'update', {'index': 1, 'seq': 3, 'blank': 0});
    await tester.pump();
    expect(find.text('Tweede dia'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a late update from an older slide never wins', (tester) async {
    // Berichten komen niet gegarandeerd in volgorde binnen. Bij snel doorklikken
    // mag een trage aanroep van slide 1 de al getoonde slide 2 niet terugzetten.
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _twoSlideMarkdown,
      'index': 0,
    });
    await tester.pumpAndSettle();

    await _fromPresenter(tester, 'update', {'index': 1, 'seq': 7});
    await tester.pump();
    expect(find.text('Tweede dia'), findsOneWidget);

    await _fromPresenter(tester, 'update', {'index': 0, 'seq': 6});
    await tester.pump();
    expect(find.text('Tweede dia'), findsOneWidget);
    expect(find.text('Welkom'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a live table edit on the laptop lands on the beamer', (
    tester,
  ) async {
    // De tabel die de spreker tijdens het presenteren bijwerkt, moet de zaal
    // ook zien. Zonder deze spiegeling praat de spreker over cijfers die op het
    // grote scherm nog de oude zijn — en dat merkt niemand op tijd.
    const tableDeck =
        '---\n'
        'title: Audience Demo\n'
        '---\n'
        '<!-- _class: table -->\n'
        '# Cijfers\n'
        '\n'
        '| Rol | Waarde |\n'
        '| --- | --- |\n'
        '| Bestuur | oud |\n';
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': tableDeck,
      'index': 0,
    });
    await tester.pumpAndSettle();
    expect(find.text('oud'), findsOneWidget);

    await _fromPresenter(tester, 'tableUpdate', {
      'slideIndex': 0,
      'tableRows': [
        ['Rol', 'Waarde'],
        ['Bestuur', 'nieuw'],
      ],
    });
    await tester.pump();

    expect(find.text('nieuw'), findsOneWidget);
    expect(find.text('oud'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a checklist ticked while presenting mirrors to the beamer', (
    tester,
  ) async {
    const checklistDeck =
        '---\n'
        'title: Audience Demo\n'
        '---\n'
        '# Af te vinken\n'
        '\n'
        '- [ ] Back-up getest\n';
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': checklistDeck,
      'index': 0,
    });
    await tester.pumpAndSettle();

    await _fromPresenter(tester, 'checklistUpdate', {
      'slideIndex': 0,
      'bullets': ['[x] Back-up getest'],
      'bullets2': <String>[],
    });
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Back-up getest'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an in-place audience update invalidates the split-run fit', (
    tester,
  ) async {
    final full = [
      for (var i = 0; i < 18; i++) '- Een lange volle bullet nummer $i',
    ].join('\n');
    final splitDeck =
        '---\n'
        'title: Split run\n'
        '---\n'
        '# Volle pagina\n\n'
        '$full\n\n'
        '---\n\n'
        '# Vervolg\n'
        '<!-- ocideck_continue_split: true -->\n\n'
        '- Kort\n';
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': splitDeck,
      'index': 0,
    });
    await tester.pumpAndSettle();
    final before = tester
        .widget<SlidePreviewWidget>(find.byType(SlidePreviewWidget))
        .fitScaleOverride;

    // Het venster bewaart dezelfde List<Slide>-identiteit. Zonder expliciete
    // invalidatie zou de al geprimeerde split-run-index dus de oude volle
    // eerste pagina blijven gebruiken.
    await _fromPresenter(tester, 'checklistUpdate', {
      'slideIndex': 0,
      'bullets': ['Nu kort'],
      'bullets2': <String>[],
    });
    await tester.pump();
    final after = tester
        .widget<SlidePreviewWidget>(find.byType(SlidePreviewWidget))
        .fitScaleOverride;

    expect(before, isNotNull);
    expect(after, greaterThan(before!));

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'replaceDeck vervangt de reeks en springt naar de meegestuurde positie (#914)',
    (tester) async {
      // Een live-fix tijdens presenteren kan een dia splitsen; de beamer krijgt
      // dan de verse markdown en moet vanaf de nieuwe positie herrenderen.
      _mockBridge(tester);
      await _pumpAudience(tester, <String, dynamic>{
        'markdown': _deckMarkdown,
        'index': 0,
      });
      await tester.pumpAndSettle();
      expect(find.text('Welkom'), findsOneWidget);

      await _fromPresenter(tester, 'replaceDeck', {
        'markdown': _twoSlideMarkdown,
        'index': 1,
      });
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Tweede dia'), findsOneWidget);
      expect(find.text('Eerste punt'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a live table edit carries its column alignment to the beamer', (
    tester,
  ) async {
    const tableDeck =
        '---\n'
        'title: Audience Demo\n'
        '---\n'
        '<!-- _class: table -->\n'
        '# Cijfers\n'
        '\n'
        '| Rol | Waarde |\n'
        '| --- | --- |\n'
        '| Bestuur | oud |\n';
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': tableDeck,
      'index': 0,
    });
    await tester.pumpAndSettle();

    await _fromPresenter(tester, 'tableUpdate', {
      'seq': 1,
      'slideIndex': 0,
      'tableRows': [
        ['Rol', 'Waarde'],
        ['Bestuur', 'nieuw'],
      ],
      'alignments': ['left', 'right'],
    });
    await tester.pump();

    expect(
      tester
          .widget<SlidePreviewWidget>(find.byType(SlidePreviewWidget))
          .slide
          .tableColumnAlignments,
      [TableAlign.left, TableAlign.right],
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a late snapshot never undoes a newer table or checklist edit', (
    tester,
  ) async {
    // Elk bericht bevat de hele tabel/lijst. Komt een oudere na een nieuwere
    // binnen, dan zou de zaal een waarde zien die de spreker allang verlaten
    // heeft — en die blijft staan, want er komt niets meer achteraan.
    const deck =
        '---\n'
        'title: Audience Demo\n'
        '---\n'
        '<!-- _class: table -->\n'
        '# Cijfers\n'
        '\n'
        '| Rol | Waarde |\n'
        '| --- | --- |\n'
        '| Bestuur | oud |\n';
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': deck,
      'index': 0,
    });
    await tester.pumpAndSettle();

    Future<void> table(int seq, String value) =>
        _fromPresenter(tester, 'tableUpdate', {
          'seq': seq,
          'slideIndex': 0,
          'tableRows': [
            ['Rol', 'Waarde'],
            ['Bestuur', value],
          ],
        });
    await table(2, 'nieuw');
    await table(1, 'ouder');
    await tester.pump();

    expect(find.text('nieuw'), findsOneWidget);
    expect(find.text('ouder'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('replaceDeck zet de annotaties op de verschoven indexen', (
    tester,
  ) async {
    // Na een live-splitsing schuiven dia's op. De beamer houdt streken per
    // index bij, dus zonder nieuwe toewijzing staat een tekening op de
    // verkeerde dia.
    final stroke = InkStroke(
      tool: InkTool.pen,
      color: 0xFFEF4444,
      width: 0.004,
      points: const [Offset(0.1, 0.1), Offset(0.4, 0.4)],
      id: 'a',
    );
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _twoSlideMarkdown,
      'index': 0,
      'ink': {
        '0': encodeStrokes([stroke]),
      },
    });
    await tester.pumpAndSettle();
    List<InkStroke> shown() =>
        tester.widget<AnnotationLayer>(find.byType(AnnotationLayer)).strokes;
    expect(shown(), hasLength(1));

    await _fromPresenter(tester, 'replaceDeck', {
      'markdown': _twoSlideMarkdown,
      'index': 0,
      'ink': {
        '1': encodeStrokes([stroke]),
      },
    });
    await tester.pump();

    expect(shown(), isEmpty);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sendDeckReplaceToAudience houdt Y-01 en annotaties bij', (
    tester,
  ) async {
    const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
    Map<String, dynamic>? sent;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
      call,
    ) async {
      if (call.method != 'invokeMethod') return null;
      final envelope = Map<String, dynamic>.from(call.arguments as Map);
      if (envelope['method'] == 'replaceDeck') {
        sent = Map<String, dynamic>.from(envelope['arguments'] as Map);
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bridge,
        null,
      ),
    );
    final slides = [
      Slide.create(SlideType.title).copyWith(title: 'Een'),
      Slide.create(SlideType.title).copyWith(title: 'Twee'),
    ];
    final stroke = InkStroke(
      tool: InkTool.pen,
      color: 0xFFEF4444,
      width: 0.004,
      points: const [Offset(0.1, 0.1), Offset(0.4, 0.4)],
      id: 'a',
    );

    sendDeckReplaceToAudience(
      AudienceWindowHandle(
        InProcessAudienceController(WindowController.fromWindowId('test')),
        closeImpl: (_) async {},
      ),
      slides: slides,
      projectPath: null,
      themeProfile: const ThemeProfile(),
      tlp: TlpLevel.none,
      organization: '',
      reportLanguage: '',
      index: 1,
      improvementY01: const ImprovementY01Metric(name: 'Doorlooptijd'),
      annotations: {
        slides[1].id: [stroke],
      },
    );
    await tester.pump();

    final payload = sent!;
    expect(
      MarkdownService()
          .parseDeck(payload['markdown'] as String)!
          .improvementY01Metric
          .name,
      'Doorlooptijd',
    );
    expect((payload['ink'] as Map).keys, ['1']);
  });

  testWidgets('an unknown message from the presenter is ignored, not fatal', (
    tester,
  ) async {
    // De twee vensters kunnen uit versie lopen (de een is bijgewerkt, de ander
    // nog niet). Een bericht dat dit venster niet kent hoort dan stil te
    // verdwijnen in plaats van de beamer om te trekken.
    _mockBridge(tester);
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _twoSlideMarkdown,
      'index': 0,
    });
    await tester.pumpAndSettle();

    await _fromPresenter(tester, 'ditBestaatNiet', {'wat': 'dan ook'});
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Welkom'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('de styling komt naast de markdown binnen, niet erin', (
    tester,
  ) async {
    // Het stijlprofiel reisde tot 0.1.0 als base64 in de front matter van deze
    // payload mee — het laatste stukje base64 dat de generator kon maken. Nu
    // zit het in de envelop. Vergeten dat veld te lezen valt in een test niet
    // op tenzij iemand er een schrijft: het venster toont dan gewoon het
    // standaardthema, en dat ziet alleen een zaal.
    await _pumpAudience(tester, <String, dynamic>{
      'markdown': _deckMarkdown,
      beamerStyleProfileKey: const ThemeProfile(
        name: 'Klant A',
        slideBackgroundColor: '#112233',
      ).toJson(),
    });

    expect(tester.takeException(), isNull);
    final getoond = tester
        .widget<SlidePreviewWidget>(find.byType(SlidePreviewWidget))
        .themeProfile;
    expect(getoond.name, 'Klant A');
    expect(getoond.slideBackgroundColor, '#112233');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'reopen vervangt de hele sessie en meldt opnieuw gereed (#3540)',
    (tester) async {
      const bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
      var readyCalls = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(bridge, (
        call,
      ) async {
        if (call.method == 'invokeMethod') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          if (args['method'] == 'ready') readyCalls++;
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          bridge,
          null,
        ),
      );

      await _pumpAudience(tester, <String, dynamic>{
        'markdown': _twoSlideMarkdown,
        'index': 0,
      });
      await tester.pumpAndSettle();
      expect(readyCalls, 1);

      // Sessietoestand opbouwen die de heropening moet wissen: een andere dia,
      // een blank-laag en een lopende kostenregel.
      await _fromPresenter(tester, 'update', {'index': 1, 'seq': 1});
      await _fromPresenter(tester, 'costTick', {
        'minor': 1234,
        'currency': 'EUR',
      });
      await tester.pump();
      expect(find.text('Tweede dia'), findsOneWidget);
      expect(find.byType(CostOverlay), findsOneWidget);
      await _fromPresenter(tester, 'update', {
        'index': 1,
        'seq': 2,
        'blank': 1,
      });
      await tester.pump();
      expect(find.text('Tweede dia'), findsNothing);

      await _fromPresenter(tester, 'reopen', {
        'envelope': {'markdown': _deckMarkdown, 'index': 0},
      });
      await tester.pump();

      // De nieuwe envelop toont meteen: blank, kostenregel en de oude dia's
      // zijn weg en het venster meldt zich opnieuw gereed.
      expect(find.text('Welkom'), findsOneWidget);
      expect(find.text('Tweede dia'), findsNothing);
      expect(find.byType(CostOverlay), findsNothing);
      expect(readyCalls, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Linux-sluiten parkeert het venster, openen hergebruikt het', (
    tester,
  ) async {
    const multiWindow = MethodChannel('mixin.one/desktop_multi_window');
    final nativeCalls = <MethodCall>[];
    var reopens = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      multiWindow,
      (call) async {
        nativeCalls.add(call);
        // createWindow op deze host; op Linux zelf is het createLinuxAudience.
        if (call.method == 'createWindow' ||
            call.method == 'createLinuxAudience') {
          return 'audience-1';
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod' &&
          (call.arguments as Map)['method'] == 'reopen') {
        reopens++;
      }
      return null;
    });
    AudienceWindowHandle.debugForceInProcessAudience = true;
    addTearDown(() {
      AudienceWindowHandle.debugForceInProcessAudience = false;
      AudienceWindowHandle.debugClearParked();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        multiWindow,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _bridge,
        null,
      );
    });

    final args = jsonEncode({'markdown': _twoSlideMarkdown, 'index': 0});
    final first = await AudienceWindowHandle.open(args, parkOnClose: true);
    expect(first.controller.windowId, 'audience-1');

    await first.close();
    // Verbergen, niet vernietigen: destroy van een tweede FlView kan het
    // proces op X11 met GLX BadAccess eindigen (flutter/flutter#196709).
    expect(nativeCalls.map((c) => c.method), contains('window_hide'));
    expect(nativeCalls.map((c) => c.method), isNot(contains('window_close')));

    final second = await AudienceWindowHandle.open(args, parkOnClose: true);
    // Zelfde engine, nieuwe envelop — geen tweede aanmaak.
    expect(second.controller.windowId, 'audience-1');
    expect(reopens, 1);
    expect(
      nativeCalls.where(
        (c) => c.method == 'createWindow' || c.method == 'createLinuxAudience',
      ),
      hasLength(1),
    );
    await second.close();
  });

  testWidgets('een onbereikbaar geparkeerd venster valt terug op aanmaken', (
    tester,
  ) async {
    const multiWindow = MethodChannel('mixin.one/desktop_multi_window');
    var creates = 0;
    var windowStillExists = true;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      multiWindow,
      (call) async {
        if (call.method == 'createWindow' ||
            call.method == 'createLinuxAudience') {
          creates++;
          return 'audience-$creates';
        }
        if (call.method == 'getAllWindows') {
          return [
            if (windowStillExists)
              {'windowId': 'audience-1', 'windowArgument': '{}'},
          ];
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_bridge, (
      call,
    ) async {
      if (call.method == 'invokeMethod' &&
          (call.arguments as Map)['method'] == 'reopen') {
        throw PlatformException(code: 'CHANNEL_UNREGISTERED');
      }
      return null;
    });
    AudienceWindowHandle.debugForceInProcessAudience = true;
    addTearDown(() {
      AudienceWindowHandle.debugForceInProcessAudience = false;
      AudienceWindowHandle.debugClearParked();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        multiWindow,
        null,
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        _bridge,
        null,
      );
    });

    final args = jsonEncode({'markdown': _twoSlideMarkdown, 'index': 0});
    final first = await AudienceWindowHandle.open(args, parkOnClose: true);
    await first.close();
    await expectLater(
      AudienceWindowHandle.open(args, parkOnClose: true),
      throwsA(isA<WindowChannelException>()),
    );
    expect(creates, 1);
    windowStillExists = false;
    final handle = await AudienceWindowHandle.open(args, parkOnClose: true);
    expect(handle.controller.windowId, 'audience-2');
    expect(creates, 2);
  });

  test('stale update sequence numbers are rejected, unnumbered accepted', () {
    // Nieuwere en gelijk-oplopende nummers verwerken.
    expect(isStaleUpdateSeq(5, 4), isFalse);
    expect(isStaleUpdateSeq(1, -1), isFalse);
    // Verouderd of duplicaat: negeren, zodat een trage aanroep een snellere
    // nooit overschrijft.
    expect(isStaleUpdateSeq(4, 5), isTrue);
    expect(isStaleUpdateSeq(5, 5), isTrue);
    // Berichten van een oudere presenter zonder nummer blijven werken.
    expect(isStaleUpdateSeq(null, 99), isFalse);
  });
}
