import 'dart:convert';

// Tests for JitsiMeetingProvider (#2533): host recognition (suffix-safe),
// and the preflight mapping — config fetch → deployment declaration → guest
// check → XEP-0030 discovery — with the network seams injected. Verifies the
// typed outcomes: providerUnavailable, meetingTypeUnsupported,
// accountRequired, and the honest "no join yet".

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/meetings/meeting_provider.dart';
import 'package:ocideck_jitsi/jitsi_localization.dart';
import 'package:ocideck_jitsi/meetings/meeting_provider_profile.dart';
import 'package:ocideck_jitsi/meetings/providers/jitsi/jitsi_config.dart';
import 'package:ocideck/meetings/providers/jitsi/jitsi_meeting_provider.dart';
import 'package:ocideck/xmpp/xmpp_frame_transport.dart';
import 'package:xml/xml.dart';

import '../xmpp/xmpp_session_test.dart' show FakeXmppTransport, happyServer;

const _config = '''
  var config = {
    hosts: { domain: 'meet.jitsi', anonymousdomain: 'guest.meet.jitsi' },
    websocket: 'wss://meet.example/xmpp-websocket'
  };
''';

JitsiMeetingProvider _provider({
  String? configSource = _config,
  JitsiSignallingResult? signalling,
  void Function(Uri)? onFetch,
}) => JitsiMeetingProvider(
  configFetcher: (url, {required allowPrivate, pinnedCertSha256 = ''}) {
    onFetch?.call(url);
    if (configSource == null) {
      throw const JitsiConfigFetchException('HTTP 404');
    }
    return Future.value(configSource);
  },
  signallingProbe: (settings, domain, preferredMuc) => Future.value(
    signalling ?? const JitsiSignallingResult.ok('muc.meet.jitsi'),
  ),
  nickFactory: () => 'ocideck_00000001',
);

MeetingLinkMatch _match(String url) =>
    MeetingLinkMatch(providerId: 'jitsi', invitation: Uri.parse(url));

void main() {
  group('match', () {
    test('recognises meet.jit.si rooms', () {
      final p = JitsiMeetingProvider();
      final m = p.match(Uri.parse('https://meet.jit.si/standup'));
      expect(m, isNotNull);
      expect(m!.providerId, 'jitsi');
    });

    test('suffix-safe: dotted subdomains yes, look-alikes no', () {
      final p = JitsiMeetingProvider();
      expect(p.match(Uri.parse('https://beta.meet.jit.si/r')), isNotNull);
      expect(p.match(Uri.parse('https://xmeet.jit.si/r')), isNull);
      expect(p.match(Uri.parse('https://meet.jit.si.evil/r')), isNull);
    });

    test('root is not a room', () {
      expect(
        JitsiMeetingProvider().match(Uri.parse('https://meet.jit.si/')),
        isNull,
      );
    });
  });

  group('preflight', () {
    test(
      'happy path: nativeClient, e2ee off, nick, egress disclosed',
      () async {
        Uri? fetched;
        final pre = await _provider(
          onFetch: (u) => fetched = u,
        ).preflight(_match('https://meet.jit.si/standup'));
        expect(pre.canJoin, isTrue);
        expect(pre.support, MeetingSupport.nativeClient);
        expect(pre.e2ee, MeetingE2eeStatus.off);
        expect(pre.identityLabel, 'ocideck_00000001');
        expect(pre.failureReason, isNull);
        // config.js resolved against the room's parent path.
        expect(fetched.toString(), 'https://meet.jit.si/config.js');
        // Web origin + websocket origin + discovered MUC component.
        expect(pre.egressOrigins, contains('https://meet.jit.si'));
        expect(pre.egressOrigins, contains('wss://meet.example'));
        expect(pre.egressOrigins, contains('xmpp:muc.meet.jitsi'));
      },
    );

    test('subpath deployments resolve config.js next to the room', () async {
      Uri? fetched;
      await _provider(
        onFetch: (u) => fetched = u,
      ).preflight(_match('https://meet.jit.si/jitsi/room'));
      expect(fetched.toString(), 'https://meet.jit.si/jitsi/config.js');
    });

    test('config.js unreachable → providerUnavailable with detail', () async {
      final pre = await _provider(
        configSource: null,
      ).preflight(_match('https://meet.jit.si/r'));
      expect(pre.canJoin, isFalse);
      expect(pre.failureReason, MeetingFailureReason.providerUnavailable);
      expect(pre.diagnosticsDetail, contains('config.js'));
    });

    test('no websocket declared → meetingTypeUnsupported', () async {
      final pre = await _provider(
        configSource: "var config = { bosh: 'https://h/http-bind' };",
      ).preflight(_match('https://meet.jit.si/r'));
      expect(pre.support, MeetingSupport.unsupported);
      expect(pre.failureReason, MeetingFailureReason.meetingTypeUnsupported);
    });

    test('no anonymousdomain → accountRequired without probing', () async {
      var probed = false;
      final p = JitsiMeetingProvider(
        configFetcher: (url, {required allowPrivate, pinnedCertSha256 = ''}) =>
            Future.value(
              "var config = { hosts: { domain: 'meet.jitsi' }, "
              "websocket: 'wss://h/ws' };",
            ),
        signallingProbe: (s, d, preferredMuc) {
          probed = true;
          return Future.value(const JitsiSignallingResult.ok('m'));
        },
      );
      final pre = await p.preflight(_match('https://meet.jit.si/r'));
      expect(pre.failureReason, MeetingFailureReason.accountRequired);
      expect(probed, isFalse);
    });

    test('signalling failure maps through typed', () async {
      final pre = await _provider(
        signalling: const JitsiSignallingResult.failed(
          MeetingFailureReason.accountRequired,
        ),
      ).preflight(_match('https://meet.jit.si/r'));
      expect(pre.canJoin, isFalse);
      expect(pre.failureReason, MeetingFailureReason.accountRequired);
    });
  });

  group('authenticated Jitsi rooms (#3339)', () {
    setUp(() {
      final previousTranslation = JitsiLocalization.translate;
      final previousLanguage = AppLocalizations.activeLanguageCode;
      AppLocalizations.setActiveLanguageCode('en');
      JitsiLocalization.translate = (message) =>
          AppLocalizations.active.d(message);
      addTearDown(() {
        JitsiLocalization.translate = previousTranslation;
        AppLocalizations.setActiveLanguageCode(previousLanguage);
      });
    });

    final origin = Uri.parse('https://exercise.example');
    final profile = MeetingProviderProfile(
      id: 'exercise',
      providerId: 'jitsi',
      origin: origin,
      trustedInternal: true,
    );
    const fixtureToken = 'header.payload.signature';
    final token = JitsiRoomToken(room: 'exercise_77', token: fixtureToken);
    MeetingLinkMatch match(Uri uri, {bool approved = true}) => MeetingLinkMatch(
      providerId: 'jitsi',
      invitation: uri,
      viaProfile: approved ? profile : null,
    );
    final room = origin.resolve('/exercise_77');

    test(
      'requires an exact approved room before requesting configuration',
      () async {
        for (final value in [
          match(room, approved: false),
          match(origin.resolve('/exercise_16')),
          match(origin.resolve('/tenant/exercise_77')),
          match(origin.resolve('/exercise_77?token=other')),
          match(Uri.parse('https://different.example/exercise_77')),
        ]) {
          final provider = JitsiMeetingProvider(
            roomToken: token,
            configFetcher:
                (_, {required allowPrivate, pinnedCertSha256 = ''}) =>
                    throw StateError('A wrong room must not send requests'),
          );
          final preflight = await provider.preflight(value);
          expect(preflight.canJoin, isFalse);
          expect(
            preflight.failureReason,
            MeetingFailureReason.meetingTypeUnsupported,
          );
          expect(preflight.diagnosticsDetail, 'invalid room for Jitsi access');
          await expectLater(
            provider.join(
              MeetingJoinRequest(link: value, displayName: 'Zendkat'),
            ),
            throwsA(isA<MeetingJoinException>()),
          );
        }
        for (final value in [
          '',
          'a.b',
          'a.b.c.d',
          'a.b.c?other=1',
          'a' * 8193,
        ]) {
          expect(
            () => JitsiRoomToken(room: 'exercise_77', token: value),
            throwsFormatException,
          );
        }
        expect(
          () => JitsiRoomToken(room: '*', token: fixtureToken),
          throwsFormatException,
        );
      },
    );

    test(
      'reaches only the approved WSS origin and never uses a guest fallback',
      () async {
        for (final endpoint in [
          'ws://exercise.example/xmpp',
          'wss://exercise.example:4443/xmpp',
          'wss://outside.example/xmpp',
          'wss://exercise.example/xmpp?token=from-config',
          'wss://exercise.example/xmpp#other',
          'wss://user@exercise.example/xmpp',
        ]) {
          final provider = JitsiMeetingProvider(
            roomToken: token,
            configFetcher:
                (_, {required allowPrivate, pinnedCertSha256 = ''}) async =>
                    "var config = { hosts: { domain: 'exercise.xmpp' }, websocket: '$endpoint' };",
            tokenTransportOpener: (_, _) =>
                throw StateError('Refused endpoint must not receive a token'),
          );
          final preflight = await provider.preflight(match(room));
          expect(preflight.canJoin, isFalse);
          expect(
            preflight.failureReason,
            MeetingFailureReason.meetingTypeUnsupported,
          );
          expect(
            preflight.diagnosticsDetail,
            'invalid signalling endpoint for Jitsi access',
          );
          await expectLater(
            provider.join(
              MeetingJoinRequest(link: match(room), displayName: 'Zendkat'),
            ),
            throwsA(isA<MeetingJoinException>()),
          );
        }
      },
    );

    test(
      'probes a deployment without guest access using the primary XMPP domain',
      () async {
        const primary = 'meet.exercise';
        const muc = 'muc.meet.exercise';
        final authenticated = happyServer(
          mechanisms: ['ANONYMOUS'],
          sasl: (_) => ['<success xmlns="urn:ietf:params:xml:ns:xmpp-sasl"/>'],
          jid: 'test@meet.exercise/fixture',
        );
        final transport = FakeXmppTransport((frame) {
          final xml = XmlDocument.parse(frame).rootElement;
          if (frame.contains('http://jabber.org/protocol/disco#items')) {
            return [
              '<iq type="result" id="${xml.getAttribute('id')}">'
                  '<query xmlns="http://jabber.org/protocol/disco#items">'
                  '<item jid="$muc"/></query></iq>',
            ];
          }
          if (frame.contains('http://jabber.org/protocol/disco#info')) {
            return [
              '<iq type="result" id="${xml.getAttribute('id')}">'
                  '<query xmlns="http://jabber.org/protocol/disco#info">'
                  '<feature var="http://jabber.org/protocol/muc"/></query></iq>',
            ];
          }
          return authenticated.respond(frame);
        });
        var opens = 0;
        final provider = JitsiMeetingProvider(
          roomToken: token,
          configFetcher:
              (uri, {required allowPrivate, pinnedCertSha256 = ''}) async {
                expect(uri, origin.resolve('/config.js'));
                return "var config = { hosts: { domain: '$primary' }, "
                    "websocket: 'wss://exercise.example/xmpp-websocket' };";
              },
          tokenTransportOpener: (settings, value) async {
            opens++;
            expect(settings.domain, primary);
            expect(settings.isAnonymous, isTrue);
            expect(settings.trustedInternal, isTrue);
            expect(value, fixtureToken);
            expect(
              jsonEncode(settings.toJson()),
              isNot(contains(fixtureToken)),
            );
            if (opens == 1) return transport;
            throw const XmppConnectException(fixtureToken);
          },
          transportOpener: (_) =>
              throw StateError('Guest access must not open'),
        );
        final preflight = await provider.preflight(match(room));
        expect(preflight.canJoin, isTrue);
        expect(preflight.egressOrigins, contains('xmpp:$muc'));
        expect(transport.closed, isTrue);
        await expectLater(
          provider.join(
            MeetingJoinRequest(link: match(room), displayName: 'Zendkat'),
          ),
          throwsA(
            isA<MeetingJoinException>().having(
              (error) => error.toString(),
              'redacted error',
              isNot(contains(fixtureToken)),
            ),
          ),
        );
        expect(opens, 2);
      },
    );
  });

  group('join (#2534)', () {
    MeetingJoinRequest req(String url) =>
        MeetingJoinRequest(link: _match(url), displayName: 'x');

    test('config.js onbereikbaar → providerUnavailable', () {
      expect(
        _provider(configSource: null).join(req('https://meet.jit.si/r')),
        throwsA(
          isA<MeetingJoinException>().having(
            (e) => e.reason,
            'reason',
            MeetingFailureReason.providerUnavailable,
          ),
        ),
      );
    });

    test('deployment zonder websocket → meetingTypeUnsupported', () {
      expect(
        _provider(
          configSource: "var config = { bosh: 'https://h/http-bind' };",
        ).join(req('https://meet.jit.si/r')),
        throwsA(
          isA<MeetingJoinException>().having(
            (e) => e.reason,
            'reason',
            MeetingFailureReason.meetingTypeUnsupported,
          ),
        ),
      );
    });

    test('geen anonymousdomain → accountRequired', () {
      expect(
        _provider(
          configSource:
              "var config = { hosts: { domain: 'm' }, websocket: 'wss://h/ws' };",
        ).join(req('https://meet.jit.si/r')),
        throwsA(
          isA<MeetingJoinException>().having(
            (e) => e.reason,
            'reason',
            MeetingFailureReason.accountRequired,
          ),
        ),
      );
    });

    test('transport-weigering → providerUnavailable', () {
      expect(
        JitsiMeetingProvider(
          configFetcher:
              (url, {required allowPrivate, pinnedCertSha256 = ''}) =>
                  Future.value(_config),
          transportOpener: (settings) =>
              throw const XmppConnectException('refused'),
        ).join(req('https://meet.jit.si/r')),
        throwsA(
          isA<MeetingJoinException>().having(
            (e) => e.reason,
            'reason',
            MeetingFailureReason.providerUnavailable,
          ),
        ),
      );
    });
  });
}
