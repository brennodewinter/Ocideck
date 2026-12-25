import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/ociserve_models.dart';
import 'package:ocideck/models/ociserve_settings.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/services/ociserve/ociserve_step_up.dart';
import 'package:ocideck/services/ociserve/ociserve_web_session.dart';
import 'package:ocideck/state/ociserve_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/ociserve_fake_gateway.dart';

// #3755. Gebruik op de VM de PKCE-fixture en in Chrome een browsersessie.
// Geen externe aanmelding, netwerkverkeer of echte sleutelbos.
class _Browser implements OciServeWebSessionClient {
  bool restoreLogin = false;

  @override
  bool get available => kIsWeb;
  @override
  String get origin => ociserveTestSettings.baseUrl;
  @override
  void prepareLogin() {}
  @override
  void cancel() {}
  @override
  Future<OciServeBrowserSession?> restore(OciServeSettings settings) async =>
      restoreLogin ? await login(settings) : null;
  @override
  Future<OciServeBrowserSession> login(
    OciServeSettings settings, {
    OciServeStepUpRequired? stepUp,
    String? loginHint,
    bool forceLogin = false,
  }) async => OciServeBrowserSession(
    issuer: Uri.parse(settings.normalizedBaseUrl),
    expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    binding: '12345678-1234-4234-8234-123456789abc',
  );
  @override
  Future<void> logout(
    OciServeSettings settings, {
    String? sessionMarker,
  }) async {}
}

const _memberships = [
  OciServeMembership(organizationId: 'org'),
  OciServeMembership(organizationId: 'org-2'),
  OciServeMembership(organizationId: 'org-3', status: 'suspended'),
];
const _legacy = 'ociserve_calendar_sub_expires_https://learn.example_org';
const _prefix = 'ociserve_calendar_sub_expires_';
const _server = 'https://other.example';
const _a = 'persoon-a';
const _b = 'persoon-b';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeOciServeApi api;
  late _Browser browser;
  late ProviderContainer container;
  late OciServeNotifier notifier;
  late SharedPreferences prefs;
  late DateTime first, second;

  void start() {
    container = ProviderContainer(
      overrides: [
        ...ociserveTestOverrides(api),
        ociServeWebSessionClientProvider.overrideWithValue(browser),
      ],
    );
    addTearDown(container.dispose);
    notifier = container.read(ociServeProvider.notifier);
  }

  Future<void> signIn([
    String id = _a,
    String? server,
    bool remember = false,
  ]) async {
    final settings = ociserveTestSettings.copyWith(
      baseUrl: server,
      rememberLogin: remember,
    );
    api.handlers[#installation] = (_) async => OciServeInstallation(
      clientId: 'desktop',
      issuer: Uri.parse(settings.normalizedBaseUrl),
      webSession: kIsWeb,
    );
    api.handlers[#me] = (_) async =>
        OciServeAccount(id: id, memberships: _memberships);
    await notifier.saveSettings(settings);
    expect(await notifier.login(), isTrue);
    expect(container.read(ociServeProvider).account?.id, id);
  }

  Iterable<String> keys() =>
      prefs.getKeys().where((k) => k.startsWith(_prefix));
  Future<void> issue(DateTime expires, [String org = 'org']) async {
    api.handlers[#issueCalendarSubscription] = (_) async => (
      feedUrl: Uri.parse('https://learn.example/feed/eenmalig'),
      expiresAt: expires,
    );
    await notifier.issueCalendarSubscription(org);
  }

  final cancelled = throwsA(
    isA<OciServeException>().having((e) => e.code, 'code', 'cancelled'),
  );
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    api = newOciServeApi();
    browser = _Browser();
    first = DateTime.now().toUtc().add(const Duration(days: 30));
    second = first.add(const Duration(days: 10));
    start();
  });

  test(
    'dezelfde organisatie onthult geen datum van een ander account',
    () async {
      await signIn();
      await issue(first);
      expect(await notifier.calendarSubscriptionExpiry('org'), first);
      await notifier.logout();
      expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
      await signIn(_b);
      expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
      await issue(second);
      await notifier.logout();
      await signIn();
      expect(await notifier.calendarSubscriptionExpiry('org'), first);
      api.handlers[#revokeCalendarSubscription] = (_) async => null;
      await notifier.revokeCalendarSubscription('org');
      expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
      await notifier.logout();
      await signIn(_b);
      expect(await notifier.calendarSubscriptionExpiry('org'), second);
    },
  );

  test(
    'herstelde sessie toont de datum pas na het ophalen van de eigenaar',
    () async {
      await signIn(_a, null, true);
      await issue(first);
      await prefs.setString(_legacy, second.toIso8601String());
      await prefs.reload();
      browser.restoreLogin = true;
      final me = Completer<OciServeAccount>();
      api.handlers[#me] = (_) => me.future;
      start();
      final ready = Completer<void>();
      container.listen(ociServeProvider, (_, state) {
        if (state.authenticated && !ready.isCompleted) ready.complete();
      });
      expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
      me.complete(const OciServeAccount(id: _a, memberships: _memberships));
      await ready.future.timeout(const Duration(seconds: 3));
      expect(prefs.containsKey(_legacy), isFalse);
      expect(await notifier.calendarSubscriptionExpiry('org'), first);
    },
  );

  test(
    'afmelden tussen aanvraag en token kan geen verzoek meer uitsturen',
    () async {
      await signIn();
      await issue(first);
      final reading = notifier.calendarSubscriptionExpiry('org');
      final pending = expectLater(
        notifier.revokeCalendarSubscription('org'),
        cancelled,
      );
      await notifier.logout();
      expect(await reading, isNull);
      await pending;
      expect(api.calls, isNot(contains(#revokeCalendarSubscription)));
      await signIn();
      expect(await notifier.calendarSubscriptionExpiry('org'), first);
    },
  );

  test('herstart, aparte servers en organisaties, rotatie en reset', () async {
    await signIn();
    await issue(first);
    await issue(second);
    expect(keys(), hasLength(1));
    expect(
      keys().single,
      matches(RegExp(r'^ociserve_calendar_sub_expires_v2_[a-f0-9]{64}$')),
    );
    expect(prefs.get(keys().single), second.toIso8601String());
    expect(await notifier.calendarSubscriptionExpiry('org-2'), isNull);
    await issue(first, 'org-2');
    await notifier.logout();
    start();
    await signIn(_a, 'https://learn.example/');
    expect(await notifier.calendarSubscriptionExpiry('org'), second);
    expect(await notifier.calendarSubscriptionExpiry('org-2'), first);
    await signIn(_a, _server);
    expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
    await issue(first);
    await notifier.logout();
    await signIn(_b);
    await issue(first);
    expect(keys(), hasLength(4));
    await prefs.setString(_legacy, second.toIso8601String());
    await prefs.setString('other', 'ongemoeid');
    expect(await notifier.resetLocalData(), isTrue);
    expect(keys(), isEmpty);
    expect(prefs.get('other'), 'ongemoeid');
    await signIn();
    expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
  });

  test(
    'geen migratie, verlopen en ongeldige metadata worden opgeruimd',
    () async {
      await signIn();
      await prefs.setString(_legacy, first.toIso8601String());
      expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
      expect(keys(), isEmpty);
      await issue(first);
      final key = keys().single;
      for (final value in [
        '2001-01-01T00:00:00.000Z',
        '2099-02-31T12:00:00.000Z',
        'stuk',
      ]) {
        await prefs.setString(key, value);
        expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
        expect(keys(), isEmpty);
      }
      await prefs.setInt(key, 42);
      expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
      expect(keys(), isEmpty);
      await expectLater(
        issue(DateTime.utc(2001)),
        throwsA(isA<OciServeException>()),
      );
      expect(keys(), isEmpty);
    },
  );

  test('geen toegang zonder account of actief lidmaatschap', () async {
    await signIn();
    await issue(first);
    await expectLater(issue(first, 'org-3'), throwsA(isA<OciServeException>()));
    expect(await notifier.calendarSubscriptionExpiry('org-3'), isNull);
    await notifier.logout();
    await signIn(' ');
    await expectLater(issue(second), throwsA(isA<OciServeException>()));
    await expectLater(
      notifier.revokeCalendarSubscription('org'),
      throwsA(isA<OciServeException>()),
    );
    expect(await notifier.calendarSubscriptionExpiry('org'), isNull);
    expect(
      api.calls.where((name) => name == #issueCalendarSubscription),
      hasLength(1),
    );
    expect(api.calls, isNot(contains(#revokeCalendarSubscription)));
    expect(prefs.get(keys().single), first.toIso8601String());
  });

  for (final revoke in [false, true]) {
    for (final server in [false, true]) {
      test(
        'vertraagd ${revoke ? "intrekken" : "roteren"} bij ${server ? "serverwissel" : "accountwissel"}',
        () async {
          await signIn();
          await issue(first);
          final sent = Completer<void>();
          final resume = Completer<void>();
          Future<void> wait() {
            sent.complete();
            return resume.future;
          }

          api.handlers[#issueCalendarSubscription] = (_) async {
            await wait();
            return (
              feedUrl: Uri.parse('https://learn.example/feed/laat'),
              expiresAt: second,
            );
          };
          api.handlers[#revokeCalendarSubscription] = (_) => wait();
          final pending = expectLater(
            revoke
                ? notifier.revokeCalendarSubscription('org')
                : notifier.issueCalendarSubscription('org'),
            cancelled,
          );
          await sent.future;
          if (server) {
            await signIn(_a, _server);
          } else {
            await notifier.logout();
            await signIn(_b);
          }
          final own = second.add(const Duration(days: 10));
          await issue(own);
          resume.complete();
          await pending;
          expect(await notifier.calendarSubscriptionExpiry('org'), own);
          await notifier.logout();
          await signIn();
          expect(await notifier.calendarSubscriptionExpiry('org'), first);
        },
      );
    }
  }

  test('een trage rotatie herstelt geen al ingetrokken datum', () async {
    await signIn();
    await issue(first);
    final sent = Completer<void>();
    final resume = Completer<void>();
    api.handlers[#issueCalendarSubscription] = (_) async {
      sent.complete();
      await resume.future;
      return (
        feedUrl: Uri.parse('https://learn.example/feed/laat'),
        expiresAt: second,
      );
    };
    api.handlers[#revokeCalendarSubscription] = (_) async => null;
    final pending = expectLater(
      notifier.issueCalendarSubscription('org'),
      cancelled,
    );
    await sent.future;
    await notifier.revokeCalendarSubscription('org');
    resume.complete();
    await pending;
    expect(keys(), isEmpty);
  });
}
