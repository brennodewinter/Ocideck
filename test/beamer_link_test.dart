import 'dart:async';

import 'package:desktop_multi_window/desktop_multi_window.dart'
    show WindowChannelException;
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/platform/beamer_link_io.dart';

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
  }) async {
    final parent = await BeamerLink.listen();
    parent.envelope = envelope;
    final child = await BeamerLink.connect(
      port: parent.port,
      token: parent.token,
    );
    await parent.accept();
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
