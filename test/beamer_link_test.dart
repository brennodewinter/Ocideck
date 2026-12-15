import 'dart:async';
import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart'
    show WindowChannelException;
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/platform/beamer_link_io.dart';

class _BeamerProcess extends Fake implements Process {
  final exit = Completer<int>();
  final signals = <ProcessSignal>[];

  @override
  Future<int> get exitCode => exit.future;

  @override
  bool kill([ProcessSignal signal = ProcessSignal.sigterm]) {
    signals.add(signal);
    if (exit.isCompleted) return false;
    exit.complete(-1);
    return true;
  }
}

/// Twee kanten van de beamerlink (#3648) over een echte loopback-socket.
/// Het kindproces komt hier niet aan te pas — `BeamerLink.connect` staat voor
/// wat dat proces doet — dus de test dekt de handdruk, de beide richtingen
/// van de protocolekanalen, het venstercommando-kanaal en het wegvallen van
/// de verbinding.
void main() {
  final links = <BeamerLink>[];

  tearDown(() async {
    for (final link in links) {
      await link.close();
    }
    links.clear();
  });

  Future<(BeamerLink, BeamerLink)> linked({
    Map<String, Object?> envelope = const {'kind': 'test'},
    Duration rpcTimeout = const Duration(seconds: 5),
    Future<int>? childExit,
  }) async {
    final parent = await BeamerLink.listen(rpcTimeout: rpcTimeout);
    parent.envelope = envelope;
    final child = await BeamerLink.connect(
      port: parent.port,
      token: parent.token,
    );
    await parent.accept(childExit: childExit);
    links.addAll([parent, child]);
    return (parent, child);
  }

  test('handdruk levert de openings-envelop bij het kind af', () async {
    final (_, child) = await linked(
      envelope: const {'markdown': '# t', 'index': 3},
    );
    expect(await child.envelopeReady, {'markdown': '# t', 'index': 3});
  });

  test('een verkeerd token laat de accept falen', () async {
    final parent = await BeamerLink.listen();
    links.add(parent);
    final imposter = await BeamerLink.connect(
      port: parent.port,
      token: 'onbekend',
    );
    links.add(imposter);
    await expectLater(parent.accept(), throwsStateError);
  });

  test('een vroege procesexit breekt de handdruk meteen af', () async {
    final parent = await BeamerLink.listen();
    links.add(parent);
    await expectLater(
      parent
          .accept(childExit: Future.value(23))
          .timeout(const Duration(seconds: 1)),
      throwsA(
        isA<StateError>().having((e) => e.message, 'message', contains('23')),
      ),
    );
    await parent.done.timeout(const Duration(seconds: 1));
    expect(parent.port, -1);
  });

  test('ook een verbonden kind zonder handdruk krijgt een deadline', () async {
    final parent = await BeamerLink.listen();
    links.add(parent);
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      parent.port,
    );
    addTearDown(socket.destroy);
    await expectLater(
      parent.accept(timeout: const Duration(milliseconds: 100)),
      throwsA(isA<TimeoutException>()),
    );
    await parent.done.timeout(const Duration(seconds: 1));
  });

  test('kanaal a (ouder→kind) en kanaal p (kind→ouder) leveren af', () async {
    final (parent, child) = await linked();
    await child
        .channel('a')
        .setMethodCallHandler(
          (call) async =>
              'echo:${call.method}:${(call.arguments as Map)['index']}',
        );
    expect(
      await parent.channel('a').invokeMethod<String>('update', {'index': 7}),
      'echo:update:7',
    );

    await parent
        .channel('p')
        .setMethodCallHandler((call) async => 'p:${call.method}');
    expect(await child.channel('p').invokeMethod<String>('ready'), 'p:ready');
  });

  test('een beroep zonder handler komt als kanaalfout terug', () async {
    final (parent, _) = await linked();
    await expectLater(
      parent
          .channel('a')
          .invokeMethod<Object?>('update', const <String, Object?>{}),
      throwsA(
        isA<WindowChannelException>().having(
          (e) => e.code,
          'code',
          'NO_HANDLER',
        ),
      ),
    );
  });

  test('venstercommando bereikt de handler van het kind, fout en al', () async {
    final (parent, child) = await linked();
    child.setWindowOpHandler((method, args) async {
      if (method != 'coverScreen') {
        throw WindowChannelException('UNKNOWN_OP', method);
      }
      return args['targetDisplay'];
    });
    expect(
      await parent.invokeWindowOp('coverScreen', {'targetDisplay': 'MON2'}),
      'MON2',
    );
    await expectLater(
      parent.invokeWindowOp('show', const {}),
      throwsA(
        isA<WindowChannelException>().having(
          (e) => e.code,
          'code',
          'UNKNOWN_OP',
        ),
      ),
    );
  });

  test('een laat antwoord raakt geen ander verzoek of kanaal', () async {
    final (parent, child) = await linked(
      rpcTimeout: const Duration(milliseconds: 250),
    );
    final lateReply = Completer<String>();
    child.setWindowOpHandler((method, args) async {
      if (method == 'coverScreen') return lateReply.future;
      return method;
    });
    await child.channel('a').setMethodCallHandler((call) async => call.method);
    await expectLater(
      parent.invokeWindowOp('coverScreen', const {}),
      throwsA(isA<TimeoutException>()),
    );
    lateReply.complete('verouderd');
    expect(await parent.channel('a').invokeMethod<String>('update'), 'update');
    expect(await parent.invokeWindowOp('show', const {}), 'show');
  });

  test('een vastgelopen update blokkeert het vensterkanaal niet', () async {
    final (parent, child) = await linked(
      rpcTimeout: const Duration(milliseconds: 250),
    );
    await child
        .channel('a')
        .setMethodCallHandler((_) => Completer<dynamic>().future);
    child.setWindowOpHandler((method, args) async => method);
    final expired = expectLater(
      parent.channel('a').invokeMethod<Object?>('update'),
      throwsA(isA<TimeoutException>()),
    );
    expect(await parent.invokeWindowOp('hide', const {}), 'hide');
    await expired;
  });

  for (final confirms in [false, true]) {
    test(
      'stop een hangend kind binnen de UI-grens (antwoord: $confirms)',
      () async {
        final process = _BeamerProcess();
        final (parent, child) = await linked(childExit: process.exitCode);
        final controller = SocketAudienceController(parent, process);
        final calls = <String>[];
        child.setWindowOpHandler((method, args) async {
          calls.add(method);
          if (!confirms) await Completer<void>().future;
          return null;
        });
        await controller.close().timeout(const Duration(seconds: 2));
        await controller.close();
        expect(calls, ['close']);
        expect(process.signals, [ProcessSignal.sigkill]);
        expect(controller.isGone, isTrue);
        await child.done.timeout(const Duration(seconds: 1));
      },
    );
  }

  test('exit vóór het antwoord op close sluit de link zonder kill', () async {
    final process = _BeamerProcess();
    final (parent, child) = await linked(childExit: process.exitCode);
    final controller = SocketAudienceController(parent, process);
    child.setWindowOpHandler((method, args) {
      process.exit.complete(0);
      return Completer<dynamic>().future;
    });
    await controller.close().timeout(const Duration(seconds: 1));
    expect(process.signals, isEmpty);
    expect(controller.isGone, isTrue);
    await child.done.timeout(const Duration(seconds: 1));
  });

  test('een dode verbinding maakt done waar en faalt lopende beroepen', () async {
    final (parent, child) = await linked();
    // Een handler die nooit antwoordt houdt het beroep open tot de link sterft.
    await child
        .channel('a')
        .setMethodCallHandler((call) => Completer<dynamic>().future);
    final pending = parent
        .channel('a')
        .invokeMethod<Object?>('update', const <String, Object?>{});
    unawaited(
      pending.catchError((_) => null), // voorkom onbehandelde-async-fout
    );
    await child.close();
    await parent.done;
    await expectLater(
      pending,
      throwsA(
        isA<WindowChannelException>().having(
          (e) => e.code,
          'code',
          'CHANNEL_CLOSED',
        ),
      ),
    );
  });
}
