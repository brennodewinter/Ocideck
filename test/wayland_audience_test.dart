import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/widgets/presentation/audience_window.dart';
import 'package:ocideck/widgets/presentation/wayland_audience.dart';
import 'package:ocideck/widgets/reader/document_markdown_view.dart';

const _native = MethodChannel('mixin.one/desktop_multi_window');
const _bridge = MethodChannel('mixin.one/desktop_multi_window/channels');
const _windowId = 'wayland-test-window';
const _controlChannel = 'mixin.one/window_controller/$_windowId';

Future<Object?> _control(
  WidgetTester tester,
  String method,
  Map<String, Object?> arguments,
) {
  final reply = Completer<ByteData?>();
  unawaited(
    tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _bridge.name,
      _bridge.codec.encodeMethodCall(
        MethodCall('methodCall', {
          'channel': _controlChannel,
          'method': method,
          'arguments': arguments,
        }),
      ),
      reply.complete,
    ),
  );
  return reply.future.then((data) => _bridge.codec.decodeEnvelope(data!));
}

void main() {
  testWidgets('Wayland audience resets content and channels between sessions', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final registered = <String>{};
    final ready = <String>[];
    messenger.setMockMethodCallHandler(_native, (call) async {
      expect(call.method, 'getWindowDefinition');
      return {'windowId': _windowId, 'windowArgument': '{}'};
    });
    messenger.setMockMethodCallHandler(_bridge, (call) async {
      final arguments = call.arguments as Map;
      final channel = arguments['channel'] as String;
      switch (call.method) {
        case 'registerMethodHandler':
          registered.add(channel);
        case 'unregisterMethodHandler':
          registered.remove(channel);
        case 'invokeMethod':
          if (arguments['method'] == 'ready') ready.add(channel);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(_native, null);
      messenger.setMockMethodCallHandler(_bridge, null);
    });
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const WaylandAudienceHost());
    await tester.pump();
    final audience = find.byType(AudienceWindowApp);

    void expectIdle() {
      expect(audience, findsNothing);
      expect(
        tester.widget<ColoredBox>(find.byType(ColoredBox)).color,
        Colors.black,
      );
      expect(registered, {_controlChannel});
    }

    expectIdle();
    expect(
      await _control(tester, 'preparePresentation', {
        'id': 'deck',
        'argument': jsonEncode({'markdown': '# Eerste dia\n', 'index': 0}),
      }),
      isTrue,
    );
    await tester.pump();
    expect(
      tester.widget<AudienceWindowApp>(audience).key,
      const ValueKey('deck'),
    );
    expect(find.text('Eerste dia'), findsOneWidget);
    expect(registered, {_controlChannel, 'ocideck/audience/deck'});
    expect(ready, ['ocideck/presenter/deck']);

    var cleared = false;
    final deckClear =
        _control(tester, 'clearPresentation', {
          'id': 'deck',
          'paint': true,
        }).then((reply) {
          cleared = true;
          return reply;
        });
    await tester.idle();
    expect(cleared, isFalse);
    await tester.pump();
    expect(await deckClear, isTrue);
    expectIdle();

    const document = '# Nieuwe documentpagina';
    expect(
      await _control(tester, 'preparePresentation', {
        'id': 'document',
        'argument': jsonEncode({'kind': 'document', 'markdown': document}),
      }),
      isTrue,
    );
    await tester.pump();
    expect(
      tester.widget<AudienceWindowApp>(audience).key,
      const ValueKey('document'),
    );
    expect(
      tester
          .widget<DocumentMarkdownView>(find.byType(DocumentMarkdownView))
          .markdown,
      document,
    );
    expect(find.text('Eerste dia'), findsNothing);
    expect(registered, {_controlChannel, 'ocideck/audience/document'});
    expect(ready, ['ocideck/presenter/deck', 'ocideck/presenter/document']);

    expect(
      await _control(tester, 'clearPresentation', {
        'id': 'deck',
        'paint': true,
      }),
      isFalse,
    );
    await tester.pump();
    expect(find.byType(DocumentMarkdownView), findsOneWidget);
    expect(
      await _control(tester, 'clearPresentation', {'id': 'document'}),
      isTrue,
    );
    await tester.pump();
    expectIdle();

    await tester.pumpWidget(const SizedBox());
    expect(registered, isEmpty);
  });
}
