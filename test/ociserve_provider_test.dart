import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/learning_session.dart';
import 'package:ocideck/models/ociserve_evidence.dart';
import 'package:ocideck/models/ociserve_evidence_item.dart';
import 'package:ocideck/models/ociserve_exam.dart';
import 'package:ocideck/models/ociserve_models.dart';
import 'package:ocideck/models/ociserve_settings.dart';
import 'package:ocideck/models/playback.dart';
import 'package:ocideck/models/rehearsal.dart';
import 'package:ocideck/services/ociserve/ociserve_auth.dart';
import 'package:ocideck/services/ociserve/ociserve_exam_outbox.dart';
import 'package:ocideck/services/ociserve/ociserve_gateway.dart';
import 'package:ocideck/services/ociserve/ociserve_http.dart';
import 'package:ocideck/services/ociserve/ociserve_step_up.dart';
import 'package:ocideck/services/ociserve/ociserve_web_session.dart';
import 'package:ocideck/state/ociserve_provider.dart';
import 'package:ocideck/state/secret_store_provider.dart';
import 'package:ocideck/services/secret_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _settings = OciServeSettings(
  enabled: true,
  baseUrl: 'https://learn.example',
  rememberLogin: true,
);
final _installation = OciServeInstallation(
  clientId: 'desktop',
  issuer: Uri.parse('https://learn.example'),
);
final _oidc = OciServeOidcConfiguration(
  issuer: Uri.parse('https://learn.example'),
  authorizationEndpoint: Uri.parse('https://learn.example/authorize'),
  tokenEndpoint: Uri.parse('https://learn.example/token'),
  jwksUri: Uri.parse('https://learn.example/jwks'),
  metadata: const {},
  signingAlgorithms: const ['RS256'],
);
const _account = OciServeAccount(
  id: 'user',
  memberships: [OciServeMembership(organizationId: 'org')],
);

class _FakeWebSession implements OciServeWebSessionClient {
  OciServeBrowserSession? restored;
  Completer<OciServeBrowserSession>? gate;
  int logins = 0, logouts = 0, cancellations = 0;
  @override
  bool get available => true;
  @override
  String get origin => 'https://learn.example';
  @override
  void prepareLogin() {}
  @override
  void cancel() {
    cancellations++;
  }

  @override
  Future<OciServeBrowserSession?> restore(OciServeSettings settings) async =>
      restored;
  @override
  Future<OciServeBrowserSession> login(
    OciServeSettings settings, {
    OciServeStepUpRequired? stepUp,
    String? loginHint,
    bool forceLogin = false,
  }) async {
    logins++;
    return gate?.future ??
        Future.value(
          OciServeBrowserSession(
            issuer: Uri.parse(origin),
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
            binding: '12345678-1234-4234-8234-123456789abc',
          ),
        );
  }

  @override
  Future<void> logout(
    OciServeSettings settings, {
    String? sessionMarker,
  }) async {
    logouts++;
    restored = null;
  }
}

class _AccountBrowser implements OciServeBrowserLauncher {
  final opened = <Uri>[];
  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

class _FakeAuth implements OciServeAuthenticator {
  Completer<OciServeTokens>? loginCompleter;
  int refreshes = 0;

  /// Laat elke refresh met deze fout falen, zoals een afgewezen token.
  Object? refreshError;

  /// Elke stap-omhoog-aanmelding die is gevraagd, met wat ze vroeg.
  final stepUps = <OciServeStepUpRequired>[];

  /// Houdt een stap-omhoog-aanmelding vast tot de test haar vrijgeeft.
  Completer<void>? stepUpGate;

  /// Laat een stap-omhoog-aanmelding mislukken, zoals een gesloten browser.
  Object? stepUpError;

  @override
  Future<OciServeTokens> login(
    OciServeInstallation installation,
    OciServeOidcConfiguration configuration, {
    bool forceLogin = false,
    String? loginHint,
    OciServeStepUpRequired? stepUp,
  }) async {
    if (stepUp != null) {
      stepUps.add(stepUp);
      await stepUpGate?.future;
      final error = stepUpError;
      if (error != null) throw error;
      return OciServeTokens(
        accessToken: 'stepped-up',
        refreshToken: 'refresh-2',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
    }
    return loginCompleter?.future ??
        OciServeTokens(
          accessToken: 'access',
          refreshToken: 'refresh',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );
  }

  @override
  Future<OciServeTokens> refresh(
    OciServeInstallation installation,
    OciServeOidcConfiguration configuration,
    String refreshToken,
  ) {
    refreshes++;
    final error = refreshError;
    if (error != null) return Future.error(error);
    return login(installation, configuration);
  }
}

/// Een bewaarde aanmelding zoals de provider die zelf wegschrijft.
String _storedLogin() => jsonEncode({
  'version': 1,
  'refresh_token': 'refresh',
  'issuer': _oidc.issuer.toString(),
  'client_id': _installation.clientId,
  'token_endpoint': _oidc.tokenEndpoint.toString(),
});

/// Doet na wat de echte gateway bij een uitdaging doet: een verzoek met het
/// oude token wordt uitgedaagd, de handler levert een nieuw token en het
/// verzoek wordt één keer herhaald. Het echte gedrag staat in
/// `ociserve_step_up_test.dart`; dit toetst de provider daaromheen.
class _StepUpApi extends _FakeApi implements OciServeStepUpAware {
  OciServeStepUpHandler? _handler;

  @override
  set stepUpHandler(OciServeStepUpHandler? handler) => _handler = handler;

  /// Wat de server op elk verzoek met het oude token antwoordt; null: niets.
  OciServeStepUpRequired? challenge = const OciServeStepUpRequired(
    acrValues: ['phr'],
    maxAge: Duration(minutes: 5),
  );

  /// Houdt een leesverzoek vast, nadat de gateway voor dat verzoek is gemaakt.
  Completer<void>? feedGate;

  /// Met welk token elk verzoek uiteindelijk werd afgehandeld.
  final served = <String>[];

  /// Welk account `/me` voor een bepaald token teruggeeft.
  final accountByToken = <String, OciServeAccount>{};

  @override
  Future<OciServeAccount> me(String accessToken) async =>
      accountByToken[accessToken] ?? await super.me(accessToken);

  Future<T> _serve<T>(
    String token,
    OciServeStepUpHandler? handler,
    T value,
  ) async {
    final need = challenge;
    if (token == 'access' && need != null) {
      if (handler == null) throw need;
      token = await handler(need);
    }
    served.add(token);
    return value;
  }

  @override
  Future<List<OciServeFeedItem>> learningFeed({
    required String accessToken,
    required String organizationId,
  }) async {
    final handler = _handler; // die van dit verzoek, vóór de eerste await
    await feedGate?.future;
    return _serve(accessToken, handler, const <OciServeFeedItem>[]);
  }

  @override
  Future<OciServeExamSessionList> examSessions({
    required String accessToken,
    required String organizationId,
  }) async => _serve(
    accessToken,
    _handler,
    OciServeExamSessionList(sessions: const [], serverTime: DateTime.utc(2026)),
  );

  @override
  Future<Uint8List> accountAvatar({
    required String accessToken,
    required String avatarHash,
  }) async => _serve(accessToken, _handler, Uint8List(0));

  @override
  Future<void> closeLessonSession({
    required String accessToken,
    required String organizationId,
    required String sessionId,
  }) async => _serve(accessToken, _handler, null);
}

class _FakeApi implements OciServeApi {
  // De provider oefent geen intake-routes; alles wat deze fake niet
  // expliciet implementeert (o.a. de Managed-Intake-methoden) gooit.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Completer<OciServeAccount>? meCompleter;
  Completer<void>? reportCompleter;
  final firstReport = Completer<void>();
  OciServeInstallation installationValue = _installation;
  Object? installationError;
  OciServeOidcConfiguration oidcValue = _oidc;
  OciServeAccount account = _account;
  bool failReports = false;
  int reports = 0;
  int discoveries = 0;
  int installationCalls = 0;
  final lessonLifecycle = <String>[];
  OciServePlaybackSnapshot? lastSnapshot;

  @override
  Future<OciServeInstallation> installation() async {
    installationCalls++;
    final error = installationError;
    if (error != null) throw error;
    return installationValue;
  }

  @override
  Future<OciServeOidcConfiguration> discoverOidc(
    OciServeInstallation installation,
  ) async {
    discoveries++;
    return oidcValue;
  }

  @override
  Future<OciServeAccount> me(String accessToken) =>
      meCompleter?.future ?? Future.value(account);

  @override
  Future<List<OciServeFeedItem>> learningFeed({
    required String accessToken,
    required String organizationId,
  }) async => const [];

  @override
  Future<OciServeLessonSessionGrant> startLessonSession({
    required String accessToken,
    required String organizationId,
    required String versionId,
    required String lessonId,
  }) async => OciServeLessonSessionGrant(
    id: 'lesson-session',
    packagePassword: 'password',
    packageProfile: 'ocideck-winzip-aes256-ae2-v1',
    packageUrl: Uri.parse(
      '/api/v1/organizations/org/me/lesson-playback-sessions/lesson-session/package',
    ),
    expiresAt: DateTime.utc(2099),
    digestSha256: '0' * 64,
  );

  @override
  Future<OciServePackage> lessonSessionPackage({
    required String accessToken,
    required String organizationId,
    required OciServeLessonSessionGrant grant,
  }) async => OciServePackage(
    bytes: Uint8List(0),
    sha256: '0' * 64,
    playbackPolicy: 'play-only',
    packageProfile: 'ocideck-winzip-aes256-ae2-v1',
  );

  Object? lessonOpenedError;
  Completer<void>? lessonOpenedGate;
  int lessonOpenedCalls = 0;
  final lessonOpenedKeys = <String>[];

  @override
  Future<void> markLessonOpened({
    required String accessToken,
    required String organizationId,
    required String versionId,
    required String lessonId,
    required String idempotencyKey,
  }) async {
    lessonOpenedCalls++;
    lessonOpenedKeys.add(idempotencyKey);
    if (lessonOpenedGate != null) await lessonOpenedGate!.future;
    final error = lessonOpenedError;
    if (error != null) throw error;
  }

  @override
  Future<void> closeLessonSession({
    required String accessToken,
    required String organizationId,
    required String sessionId,
  }) async => lessonLifecycle.add('server:$sessionId');

  @override
  Future<OciServeExamSessionList> examSessions({
    required String accessToken,
    required String organizationId,
  }) async => OciServeExamSessionList(
    sessions: const [],
    serverTime: DateTime.utc(2026, 9, 12),
  );

  final evidenceCalls = <String>[];

  @override
  Future<List<OciServeEvidenceType>> evidenceTypes({
    required String accessToken,
    required String organizationId,
  }) async {
    evidenceCalls.add('types:$organizationId');
    return const [
      OciServeEvidenceType(id: 'type-1', slug: 'bhv', title: 'BHV-certificaat'),
    ];
  }

  @override
  Future<OciServeEvidenceItem> createEvidenceItem({
    required String accessToken,
    required String organizationId,
    required String participantId,
    required String evidenceTypeId,
    required String uploadId,
    required String idempotencyKey,
    DateTime? declaredValidUntil,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    evidenceCalls.add('create:$participantId:$evidenceTypeId:$uploadId');
    return OciServeEvidenceItem(
      id: 'item-1',
      evidenceTypeId: evidenceTypeId,
      status: OciServeEvidenceContentStatus.ingediend,
      createdAt: DateTime.utc(2026, 9, 2),
      uploadId: uploadId,
      declaredValidUntil: declaredValidUntil,
    );
  }

  @override
  Future<List<OciServeEvidenceItem>> evidenceItems({
    required String accessToken,
    required String organizationId,
    required String participantId,
  }) async {
    evidenceCalls.add('items:$participantId');
    return const [];
  }

  OciServeExamAttempt attemptValue = OciServeExamAttempt(
    id: 'attempt',
    participantId: 'user',
    blueprintVersionId: 'blueprint',
    status: 'in_progress',
    startedAt: DateTime.utc(2026, 9, 12),
  );
  OciServeCurrentExamItem? currentItemValue;
  OciServeAcceptedExamAnswer? acceptedAnswerValue;
  String? lastIdempotencyKey;

  @override
  Future<OciServeExamAttempt> startExamAttempt({
    required String accessToken,
    required String organizationId,
    required String sessionId,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    return attemptValue;
  }

  @override
  Future<OciServeCurrentExamItem?> currentExamItem({
    required String accessToken,
    required String organizationId,
    required String attemptId,
  }) async => currentItemValue;

  @override
  Future<OciServeAcceptedExamAnswer> answerExamItem({
    required String accessToken,
    required OciServeExamAnswerMutation mutation,
  }) async =>
      acceptedAnswerValue ??
      OciServeAcceptedExamAnswer(
        attemptId: mutation.attemptId,
        attemptItemId: mutation.attemptItemId,
        revision: mutation.revision + 1,
        acceptedAt: DateTime.utc(2026, 9, 12),
      );

  @override
  Future<OciServeExamAttempt> submitExamAttempt({
    required String accessToken,
    required String organizationId,
    required String attemptId,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    return attemptValue;
  }

  @override
  Future<OciServeLearningState> learningState({
    required String accessToken,
    required String organizationId,
  }) async => const OciServeLearningState([]);

  @override
  Future<OciServePrivacyData> privacyData({
    required String accessToken,
    required String organizationId,
  }) async => OciServePrivacyData(
    participantId: 'participant',
    generatedAt: DateTime.utc(2026, 9, 9),
    data: const {},
  );

  @override
  Future<void> reportPlayback({
    required String accessToken,
    required String organizationId,
    required OciServePlaybackSnapshot snapshot,
  }) async {
    reports++;
    if (!firstReport.isCompleted) firstReport.complete();
    lastSnapshot = snapshot;
    if (failReports) throw StateError('offline');
    await reportCompleter?.future;
  }

  @override
  Future<Uint8List> courseImage({
    required String accessToken,
    required String organizationId,
    required String imageHash,
  }) async => Uint8List(0);

  @override
  Future<Uint8List> accountAvatar({
    required String accessToken,
    required String avatarHash,
  }) async => Uint8List(0);

  @override
  Future<List<EvidenceUpload>> listEvidence({
    required String accessToken,
    required String organizationId,
    required String participantId,
  }) async => const [];

  @override
  Future<List<OciServeQualification>> listQualifications({
    required String accessToken,
    required String organizationId,
    required String participantId,
  }) async => const [];

  @override
  Future<EvidenceUpload> requestEvidenceSlot({
    required String accessToken,
    required String organizationId,
    required EvidenceUploadRequest request,
  }) async => EvidenceUpload(
    id: 'slot-id',
    filename: request.filename,
    declaredType: request.declaredType,
    declaredSize: request.declaredSize,
    declaredHash: request.declaredHash,
    status: EvidenceUploadStatus.pending,
    createdAt: DateTime.utc(2026, 9, 9),
  );

  @override
  Future<EvidenceUpload> uploadEvidenceContent({
    required String accessToken,
    required String organizationId,
    required String evidenceId,
    required Uint8List bytes,
    required String contentType,
  }) async => EvidenceUpload(
    id: evidenceId,
    filename: '',
    declaredType: contentType,
    declaredSize: bytes.length,
    declaredHash: '',
    status: EvidenceUploadStatus.uploaded,
    createdAt: DateTime.utc(2026, 9, 9),
  );

  @override
  Future<EvidenceUpload> evidenceDetail({
    required String accessToken,
    required String organizationId,
    required String evidenceId,
  }) async => EvidenceUpload(
    id: evidenceId,
    filename: '',
    declaredType: '',
    declaredSize: 0,
    declaredHash: '',
    status: EvidenceUploadStatus.pending,
    createdAt: DateTime.utc(2026, 9, 9),
  );

  @override
  Future<Uint8List> downloadEvidence({
    required String accessToken,
    required String organizationId,
    required String evidenceId,
  }) async => Uint8List(0);

  @override
  Future<Uri> badgeAdministrationUrl({
    required String accessToken,
    required String organizationId,
  }) async => Uri.parse('https://badges.example.org');

  OciServeOfferingList offeringListValue = const OciServeOfferingList(
    offerings: [],
  );
  OciServeOfferingSummary? offeringValue;
  OciServeRegistration? registrationValue;
  OciServeBookingList bookingListValue = const OciServeBookingList(
    bookings: [],
  );
  OciServeSessionBooking? sessionBookingValue;
  Object? planningError;
  String? lastVoucherCode;
  bool? lastAllowWaitlist;
  List<String>? lastSessionIds;
  final bookingActionCalls = <String>[];

  @override
  Future<OciServeOfferingList> myCourseOfferings({
    required String accessToken,
    required String organizationId,
    String? cursor,
    DateTime? from,
    DateTime? to,
  }) async {
    if (planningError != null) throw planningError!;
    return offeringListValue;
  }

  @override
  Future<OciServeOfferingSummary> myCourseOffering({
    required String accessToken,
    required String organizationId,
    required String offeringId,
  }) async {
    if (planningError != null) throw planningError!;
    return offeringValue!;
  }

  @override
  Future<OciServeRegistration> registerForOffering({
    required String accessToken,
    required String organizationId,
    required String offeringId,
    required List<String> sessionIds,
    required bool allowWaitlist,
    String? voucherCode,
    required String idempotencyKey,
  }) async {
    lastIdempotencyKey = idempotencyKey;
    lastVoucherCode = voucherCode;
    lastAllowWaitlist = allowWaitlist;
    lastSessionIds = sessionIds;
    if (planningError != null) throw planningError!;
    return registrationValue!;
  }

  @override
  Future<OciServeBookingList> myBookings({
    required String accessToken,
    required String organizationId,
    String? cursor,
    bool includePast = false,
  }) async {
    if (planningError != null) throw planningError!;
    return bookingListValue;
  }

  @override
  Future<OciServeSessionBooking> cancelMyBooking({
    required String accessToken,
    required String organizationId,
    required String bookingId,
    required String idempotencyKey,
  }) async {
    bookingActionCalls.add('cancel:$bookingId');
    lastIdempotencyKey = idempotencyKey;
    if (planningError != null) throw planningError!;
    return sessionBookingValue!;
  }

  @override
  Future<OciServeSessionBooking> confirmMyBookingOffer({
    required String accessToken,
    required String organizationId,
    required String bookingId,
    required String idempotencyKey,
  }) async {
    bookingActionCalls.add('confirm:$bookingId');
    lastIdempotencyKey = idempotencyKey;
    if (planningError != null) throw planningError!;
    return sessionBookingValue!;
  }

  @override
  Future<OciServeSessionBooking> declineMyBooking({
    required String accessToken,
    required String organizationId,
    required String bookingId,
    required String idempotencyKey,
  }) async {
    bookingActionCalls.add('decline:$bookingId');
    lastIdempotencyKey = idempotencyKey;
    if (planningError != null) throw planningError!;
    return sessionBookingValue!;
  }
}

ProviderContainer _container(
  _FakeApi api,
  SecretStore secrets, {
  _FakeAuth? auth,
  OciServeGatewayFactory? gatewayFactory,
  OciServeBrowserLauncher? accountBrowser,
  OciServeWebSessionClient? webSession,
}) => ProviderContainer(
  overrides: [
    if (webSession != null)
      ociServeWebSessionClientProvider.overrideWithValue(webSession),
    if (accountBrowser != null)
      ociServeAccountBrowserProvider.overrideWithValue(accountBrowser),
    secretStoreProvider.overrideWithValue(secrets),
    ociServeGatewayFactoryProvider.overrideWithValue(
      gatewayFactory ?? (_) => api,
    ),
    ociServeAuthenticatorFactoryProvider.overrideWithValue(
      (_) => auth ?? _FakeAuth(),
    ),
  ],
);

LearningSessionRef _session({
  String server = 'https://learn.example',
  String account = 'user',
  String organization = 'org',
}) => LearningSessionRef(
  serverUrl: server,
  accountId: account,
  organizationId: organization,
  enrollmentId: 'enrollment',
  courseVersionId: 'v1',
  lessonId: 'l1',
  playbackSessionId: 'lesson-session',
  packageHash: 'hash',
  startedAt: DateTime.utc(2026, 9, 6),
  expiresAt: DateTime.utc(2026, 9, 6, 1),
);

const _report = PlaybackReport(
  run: RehearsalRun(
    total: Duration(milliseconds: 5),
    target: null,
    perSlide: [SlideTiming(index: 0, slideId: 'a', spent: Duration(hours: 13))],
  ),
  lastSlideId: 'a',
  completed: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SecretStore secrets;
  late _FakeApi api;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    secrets = SecretStore(
      storage: const FlutterSecureStorage(),
      canStore: true,
    );
    api = _FakeApi();
  });

  test(
    'web login uses a cookie session marker and never persists OAuth credentials',
    () async {
      final web = _FakeWebSession();
      api.installationValue = OciServeInstallation(
        clientId: '',
        issuer: _installation.issuer,
        webSession: true,
      );
      final container = _container(api, secrets, webSession: web);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), true);
      expect(container.read(ociServeProvider).authenticated, true);
      expect(web.logins, 1);
      expect(await secrets.readOciServeRefreshToken(_settings.baseUrl), isNull);
      expect(await notifier.logout(), true);
      expect(web.logouts, 1);
      expect(container.read(ociServeProvider).authenticated, false);
    },
  );
  test(
    'cancelled browser login cannot restore a session after its callback',
    () async {
      final web = _FakeWebSession()..gate = Completer<OciServeBrowserSession>();
      api.installationValue = OciServeInstallation(
        clientId: '',
        issuer: _installation.issuer,
        webSession: true,
      );
      final container = _container(api, secrets, webSession: web);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      final pending = notifier.login();
      await Future<void>.delayed(Duration.zero);
      notifier.cancelBrowserLogin();
      web.gate!.complete(
        OciServeBrowserSession(
          issuer: _installation.issuer,
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          binding: '12345678-1234-4234-8234-123456789abc',
        ),
      );
      expect(await pending, false);
      expect(container.read(ociServeProvider).authenticated, false);
    },
  );

  test(
    'passkey management only opens an announced HTTPS page on the bound issuer',
    () async {
      final browser = _AccountBrowser();
      final container = _container(api, secrets, accountBrowser: browser);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      for (final url in [
        'http://learn.example/account',
        'https://other.example/account',
        'https://u:p@learn.example/account',
        'https://learn.example/account#secret',
      ]) {
        api.account = OciServeAccount(
          id: 'user',
          memberships: _account.memberships,
          passwordlessEnrollable: true,
          passkeyManagementUrl: Uri.parse(url),
        );
        expect(await notifier.login(forceLogin: true), true);
        await expectLater(
          notifier.managePasskeys(),
          throwsA(isA<OciServeException>()),
        );
      }
      expect(browser.opened, isEmpty);
      api.account = OciServeAccount(
        id: 'user',
        memberships: _account.memberships,
        passwordlessEnrollable: true,
        passkeyManagementUrl: Uri.parse('https://learn.example/account'),
      );
      expect(await notifier.login(forceLogin: true), true);
      expect(await notifier.managePasskeys(), true);
      expect(browser.opened.single.toString(), 'https://learn.example/account');
      await notifier.logout();
      await expectLater(
        notifier.managePasskeys(),
        throwsA(isA<OciServeException>()),
      );
    },
  );

  test(
    'a file operation never delivers a response from a signed-out session',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), true);
      final started = Completer<void>();
      final response = Completer<String>();
      final request = notifier.fileOperation('org', (_, token) {
        started.complete();
        return response.future;
      });
      await started.future;
      final expectation = expectLater(
        request,
        throwsA(
          isA<OciServeException>().having((e) => e.code, 'code', 'cancelled'),
        ),
      );
      await notifier.logout();
      response.complete('tenant metadata');
      await expectation;
    },
  );

  test('exposes authenticated only after /me succeeds', () async {
    api.meCompleter = Completer<OciServeAccount>();
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);

    final login = notifier.login();
    await Future<void>.delayed(Duration.zero);
    expect(container.read(ociServeProvider).authenticating, isTrue);
    expect(container.read(ociServeProvider).authenticated, isFalse);

    api.meCompleter!.complete(_account);
    await login;
    final state = container.read(ociServeProvider);
    expect(state.authenticated, isTrue);
    expect(state.memberships.single.organizationId, 'org');
    expect(
      await secrets.readOciServeRefreshToken(_settings.baseUrl),
      contains('"refresh_token":"refresh"'),
    );
  });

  test('restores a remembered login from the keychain', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(_settings.toJson()),
    });
    await secrets.writeOciServeRefreshToken(
      _settings.baseUrl,
      jsonEncode({
        'version': 1,
        'refresh_token': 'refresh',
        'issuer': _oidc.issuer.toString(),
        'client_id': _installation.clientId,
        'token_endpoint': _oidc.tokenEndpoint.toString(),
      }),
    );
    final auth = _FakeAuth();
    final container = _container(api, secrets, auth: auth);
    addTearDown(container.dispose);

    container.read(ociServeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(container.read(ociServeProvider).authenticated, isTrue);
    expect(auth.refreshes, 1);
    expect(api.discoveries, 1);
  });

  test(
    'leest geen credentials en herstelt niets als eLearning volgen uit staat',
    () async {
      final uit = _settings.copyWith(enabled: false);
      SharedPreferences.setMockInitialValues({
        kOciServeSettingsKey: jsonEncode(uit.toJson()),
      });
      await secrets.writeOciServeRefreshToken(
        uit.baseUrl,
        jsonEncode({
          'version': 1,
          'refresh_token': 'refresh',
          'issuer': _oidc.issuer.toString(),
          'client_id': _installation.clientId,
          'token_endpoint': _oidc.tokenEndpoint.toString(),
        }),
      );
      final auth = _FakeAuth();
      final container = _container(api, secrets, auth: auth);
      addTearDown(container.dispose);

      container.read(ociServeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      // "eLearning volgen" staat uit: geen sleutelhanger-read
      // (hasStoredLogin blijft onwaar) en helemaal geen verbindingspoging —
      // ook geen anonieme bereikbaarheidstest.
      final state = container.read(ociServeProvider);
      expect(state.hasStoredLogin, isFalse);
      expect(state.status, OciServeStatus.signedOut);
      expect(auth.refreshes, 0);
      expect(api.discoveries, 0);
      expect(api.installationCalls, 0);
    },
  );

  test('volgen aan zonder maken-module herstelt de bewaarde login', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(_settings.toJson()),
    });
    await secrets.writeOciServeRefreshToken(
      _settings.baseUrl,
      jsonEncode({
        'version': 1,
        'refresh_token': 'refresh',
        'issuer': _oidc.issuer.toString(),
        'client_id': _installation.clientId,
        'token_endpoint': _oidc.tokenEndpoint.toString(),
      }),
    );
    final auth = _FakeAuth();
    // Geen override van elearningEnabledProvider: de maken-module staat uit.
    // "eLearning volgen" ís de dienst — de restore hangt daar aan, niet aan
    // de schrijfmodule.
    final container = _container(api, secrets, auth: auth);
    addTearDown(container.dispose);

    container.read(ociServeProvider);
    // _initialize: settings, sleutelhanger, connect, OIDC-discovery, refresh
    // en /me — een aaneenschakeling van async stappen, dus even wachten tot
    // de microtasks uitgespeeld zijn.
    for (
      var i = 0;
      i < 50 && !container.read(ociServeProvider).authenticated;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(container.read(ociServeProvider).authenticated, isTrue);
    expect(auth.refreshes, 1);
  });

  test('volgen aan zonder bewaarde login test de server anoniem', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(_settings.toJson()),
    });
    final auth = _FakeAuth();
    final container = _container(api, secrets, auth: auth);
    addTearDown(container.dispose);

    container.read(ociServeProvider);
    for (
      var i = 0;
      i < 50 && !container.read(ociServeProvider).serverReachable;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    // Er was niets te herstellen maar "volgen" staat aan: de bereikbaarheid
    // is dan wél getest — anoniem, zonder sleutelhanger of OIDC-discovery.
    final state = container.read(ociServeProvider);
    expect(state.serverReachable, isTrue);
    expect(state.errorCode, isNull);
    expect(api.installationCalls, greaterThan(0));
    expect(api.discoveries, 0);
    expect(auth.refreshes, 0);
  });

  test('een dode server kleurt rood zonder login-poging', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(_settings.toJson()),
    });
    api.installationError = const OciServeException('connection_failed');
    final container = _container(api, secrets);
    addTearDown(container.dispose);

    container.read(ociServeProvider);
    for (
      var i = 0;
      i < 50 && !container.read(ociServeProvider).serverUnavailable;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    final state = container.read(ociServeProvider);
    expect(state.serverUnavailable, isTrue);
    expect(state.errorCode, 'connection_failed');
    expect(state.serverReachable, isFalse);
  });

  test('aanzetten van volgen test de server meteen', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(
        _settings.copyWith(enabled: false).toJson(),
      ),
    });
    final container = _container(api, secrets);
    addTearDown(container.dispose);

    container.read(ociServeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(api.installationCalls, 0);

    await container.read(ociServeProvider.notifier).setEnabled(true);
    for (
      var i = 0;
      i < 50 && !container.read(ociServeProvider).serverReachable;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(api.installationCalls, greaterThan(0));
    expect(container.read(ociServeProvider).serverReachable, isTrue);
  });

  test('remembered login checks known ports before showing offline', () async {
    final settings = _settings.copyWith(baseUrl: 'https://localhost:9999');
    final installation = OciServeInstallation(
      clientId: 'desktop',
      issuer: Uri.parse('https://localhost'),
    );
    final oidc = OciServeOidcConfiguration(
      issuer: Uri.parse('https://localhost'),
      authorizationEndpoint: Uri.parse('https://localhost/authorize'),
      tokenEndpoint: Uri.parse('https://localhost/token'),
      jwksUri: Uri.parse('https://localhost/jwks'),
      metadata: const {},
      signingAlgorithms: const ['RS256'],
    );
    api.installationValue = installation;
    api.oidcValue = oidc;
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(settings.toJson()),
    });
    await secrets.writeOciServeRefreshToken(
      settings.baseUrl,
      jsonEncode({
        'version': 1,
        'refresh_token': 'refresh',
        'issuer': oidc.issuer.toString(),
        'client_id': installation.clientId,
        'token_endpoint': oidc.tokenEndpoint.toString(),
      }),
    );
    final attempts = <String>[];
    final container = _container(
      api,
      secrets,
      gatewayFactory: (candidate) {
        attempts.add(candidate.normalizedBaseUrl);
        if (candidate.normalizedBaseUrl != 'https://localhost') {
          throw const OciServeException('connection_failed');
        }
        return api;
      },
    );
    addTearDown(container.dispose);

    container.read(ociServeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(attempts, [
      'https://localhost:9999',
      'https://localhost:8443',
      'https://localhost:1428',
      'https://localhost:8080',
      'https://localhost',
    ]);
    expect(container.read(ociServeProvider).authenticated, isTrue);
    expect(container.read(ociServeProvider).serverUnavailable, isFalse);
  });

  test('login tries known ports and stores the working address', () async {
    // "Volgen" staat al aan maar is niet ingericht: geen opstartprobe en
    // saveSettings is geen uit→aan-transitie — anders test de provider de
    // kandidaten al vooraf en staat de telling van login-attempts op tilt.
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(
        const OciServeSettings(enabled: true).toJson(),
      ),
    });
    final attempts = <String>[];
    api.installationValue = OciServeInstallation(
      clientId: 'desktop',
      issuer: Uri.parse('https://localhost:8444'),
    );
    api.oidcValue = OciServeOidcConfiguration(
      issuer: Uri.parse('https://localhost:8444'),
      authorizationEndpoint: Uri.parse('https://localhost:8444/authorize'),
      tokenEndpoint: Uri.parse('https://localhost:8444/token'),
      jwksUri: Uri.parse('https://localhost:8444/jwks'),
      metadata: const {},
      signingAlgorithms: const ['RS256'],
    );
    final container = _container(
      api,
      secrets,
      gatewayFactory: (settings) {
        attempts.add(settings.normalizedBaseUrl);
        if (settings.normalizedBaseUrl != 'https://localhost:8443') {
          throw const OciServeException('connection_failed');
        }
        return api;
      },
    );
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    // Eerst _initialize laten landen: anders leest saveSettings de
    // uit→aan-transitie anders af en test de provider de kandidaten al
    // vooraf, wat de telling hieronder op tilt brengt.
    for (var i = 0; i < 50; i++) {
      if (container.read(ociServeProvider).settings.enabled) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await notifier.saveSettings(
      _settings.copyWith(baseUrl: 'https://localhost:9999'),
    );

    expect(await notifier.login(), isTrue);
    expect(attempts, ['https://localhost:9999', 'https://localhost:8443']);
    expect(
      container.read(ociServeProvider).settings.normalizedBaseUrl,
      'https://localhost:8443',
    );
    final prefs = await SharedPreferences.getInstance();
    expect(
      jsonDecode(prefs.getString(kOciServeSettingsKey)!)['baseUrl'],
      'https://localhost:8443',
    );
  });

  test('login tries every known port before reporting no connection', () async {
    // Zelfde afspraak als hierboven: aan maar niet ingericht — geen
    // opstartprobe, geen uit→aan-transitie in saveSettings.
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(
        const OciServeSettings(enabled: true).toJson(),
      ),
    });
    final attempts = <String>[];
    final container = _container(
      api,
      secrets,
      gatewayFactory: (settings) {
        attempts.add(settings.normalizedBaseUrl);
        throw const OciServeException('connection_failed');
      },
    );
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    for (var i = 0; i < 50; i++) {
      if (container.read(ociServeProvider).settings.enabled) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await notifier.saveSettings(
      _settings.copyWith(baseUrl: 'https://localhost:9999'),
    );

    expect(await notifier.login(), isFalse);
    expect(attempts, [
      'https://localhost:9999',
      'https://localhost:8443',
      'https://localhost:1428',
      'https://localhost:8080',
      'https://localhost',
    ]);
    expect(container.read(ociServeProvider).serverUnavailable, isTrue);
  });

  test('the last known port can recover a wrong configured port', () async {
    final attempts = <String>[];
    api.installationValue = OciServeInstallation(
      clientId: 'desktop',
      issuer: Uri.parse('https://localhost'),
    );
    api.oidcValue = OciServeOidcConfiguration(
      issuer: Uri.parse('https://localhost'),
      authorizationEndpoint: Uri.parse('https://localhost/authorize'),
      tokenEndpoint: Uri.parse('https://localhost/token'),
      jwksUri: Uri.parse('https://localhost/jwks'),
      metadata: const {},
      signingAlgorithms: const ['RS256'],
    );
    final container = _container(
      api,
      secrets,
      gatewayFactory: (settings) {
        attempts.add(settings.normalizedBaseUrl);
        if (settings.normalizedBaseUrl != 'https://localhost') {
          throw const OciServeException('connection_failed');
        }
        return api;
      },
    );
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(
      _settings.copyWith(baseUrl: 'https://localhost:9999'),
    );

    expect(await notifier.login(), isTrue);
    expect(attempts.last, 'https://localhost');
    expect(container.read(ociServeProvider).serverUnavailable, isFalse);
  });

  test(
    'failed playback is encrypted in the pending outbox and retried',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      await notifier.login();
      api.failReports = true;
      final startedAt = DateTime.now().toUtc().subtract(
        const Duration(hours: 25),
      );

      await notifier.reportPlayback(
        session: _session(),
        report: _report,
        startedAt: startedAt,
      );
      expect(container.read(ociServeProvider).pendingSync, 1);
      expect(
        await secrets.readOciServeOutbox(_settings.baseUrl),
        contains('"account_id":"user"'),
      );

      api.failReports = false;
      await notifier.flushPendingReports();
      expect(container.read(ociServeProvider).pendingSync, 0);
      expect(await secrets.readOciServeOutbox(_settings.baseUrl), isNull);
      expect(
        api.lastSnapshot!.slideTimeMs['a'],
        const Duration(hours: 12).inMilliseconds,
      );
      expect(
        api.lastSnapshot!.endedAt!.difference(api.lastSnapshot!.startedAt),
        lessThanOrEqualTo(const Duration(hours: 24)),
      );
    },
  );

  test(
    'rememberLogin false leaves refresh credential out of keychain',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings.copyWith(rememberLogin: false));
      await notifier.login();

      expect(container.read(ociServeProvider).authenticated, isTrue);
      expect(await secrets.readOciServeRefreshToken(_settings.baseUrl), isNull);
    },
  );

  test('rememberLogin is on by default for new and legacy settings', () {
    expect(const OciServeSettings().rememberLogin, isTrue);
    expect(OciServeSettings.fromJson(const {}).rememberLogin, isTrue);
    // Oudere versies bewaarden `false` ook als niemand het vinkje aanraakte;
    // dat is geen keuze en mag het gemak niet blijven blokkeren.
    expect(
      OciServeSettings.fromJson(const {'rememberLogin': false}).rememberLogin,
      isTrue,
    );
    expect(
      OciServeSettings.fromJson(const {'rememberLogin': true}).rememberLogin,
      isTrue,
    );
  });

  test(
    'an explicit choice survives a round trip, an untouched one stays open',
    () {
      final off = OciServeSettings.fromJson(
        const OciServeSettings(rememberLogin: false).toJson(),
      );
      expect(off.rememberLogin, isFalse);
      expect(off.rememberLoginChoice, isFalse);

      final untouched = OciServeSettings.fromJson(
        const OciServeSettings(enabled: true).toJson(),
      );
      expect(untouched.rememberLogin, isTrue);
      expect(untouched.rememberLoginChoice, isNull);
      // Wie nooit koos, laat niets in de opslag achter dat later voor een
      // keuze kan doorgaan.
      expect(
        const OciServeSettings().toJson().keys,
        isNot(contains('rememberLoginChoice')),
      );
      expect(
        const OciServeSettings(rememberLogin: false).toJson(),
        containsPair('rememberLoginChoice', false),
      );

      // Een ander veld wijzigen mag de keuze niet wissen of vastleggen.
      expect(off.copyWith(enabled: true).rememberLogin, isFalse);
      expect(untouched.copyWith(enabled: true).rememberLoginChoice, isNull);
      expect(untouched.copyWith(rememberLogin: false).rememberLogin, isFalse);
    },
  );

  test(
    'a fresh login is remembered without the user ever ticking the box',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(
        const OciServeSettings(enabled: true, baseUrl: 'https://learn.example'),
      );
      expect(await notifier.login(), isTrue);

      expect(container.read(ociServeProvider).hasStoredLogin, isTrue);
      expect(
        await secrets.readOciServeRefreshToken(_settings.baseUrl),
        isNotNull,
      );
    },
  );

  test(
    'a stored login signs in again after a restart for default settings',
    () async {
      SharedPreferences.setMockInitialValues({
        kOciServeSettingsKey:
            '{"enabled":true,"baseUrl":"https://learn.example","rememberLogin":false}',
      });
      await secrets.writeOciServeRefreshToken(
        _settings.baseUrl,
        jsonEncode({
          'version': 1,
          'refresh_token': 'refresh',
          'issuer': _oidc.issuer.toString(),
          'client_id': _installation.clientId,
          'token_endpoint': _oidc.tokenEndpoint.toString(),
        }),
      );
      final auth = _FakeAuth();
      final container = _container(api, secrets, auth: auth);
      addTearDown(container.dispose);
      container.read(ociServeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(auth.refreshes, 1);
      expect(container.read(ociServeProvider).authenticated, isTrue);
    },
  );

  test(
    'cached login can recover after the server was offline at startup',
    () async {
      SharedPreferences.setMockInitialValues({
        kOciServeSettingsKey: jsonEncode(_settings.toJson()),
      });
      await secrets.writeOciServeRefreshToken(
        _settings.baseUrl,
        jsonEncode({
          'version': 1,
          'refresh_token': 'refresh',
          'issuer': _oidc.issuer.toString(),
          'client_id': _installation.clientId,
          'token_endpoint': _oidc.tokenEndpoint.toString(),
        }),
      );
      var online = false;
      final auth = _FakeAuth();
      final container = _container(
        api,
        secrets,
        auth: auth,
        gatewayFactory: (_) {
          if (!online) throw const OciServeException('connection_failed');
          return api;
        },
      );
      addTearDown(container.dispose);
      container.read(ociServeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(container.read(ociServeProvider).errorCode, 'connection_failed');
      expect(container.read(ociServeProvider).serverUnavailable, isTrue);
      online = true;

      expect(await container.read(ociServeProvider.notifier).login(), isTrue);
      expect(auth.refreshes, 1);
      expect(container.read(ociServeProvider).authenticated, isTrue);
    },
  );

  test(
    'an expired remembered login is forgotten and offers a plain sign-in',
    () async {
      SharedPreferences.setMockInitialValues({
        kOciServeSettingsKey: jsonEncode(_settings.toJson()),
      });
      await secrets.writeOciServeRefreshToken(
        _settings.baseUrl,
        _storedLogin(),
      );
      final auth = _FakeAuth()
        ..refreshError = const OciServeException('session_expired');
      final container = _container(api, secrets, auth: auth);
      addTearDown(container.dispose);
      container.read(ociServeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(ociServeProvider);
      expect(auth.refreshes, 1);
      expect(state.authenticated, isFalse);
      // Een verlopen sessie is het einde van de login, geen storing.
      expect(state.errorCode, isNull);
      expect(state.serverUnavailable, isFalse);
      expect(state.hasStoredLogin, isFalse);
      expect(await secrets.readOciServeRefreshToken(_settings.baseUrl), isNull);

      // Het dode token staat niet meer in de weg: dit is gewoon inloggen.
      expect(await container.read(ociServeProvider.notifier).login(), isTrue);
      expect(auth.refreshes, 1);
      expect(container.read(ociServeProvider).authenticated, isTrue);
    },
  );

  test(
    'a refresh that fails for another reason keeps the remembered login',
    () async {
      SharedPreferences.setMockInitialValues({
        kOciServeSettingsKey: jsonEncode(_settings.toJson()),
      });
      await secrets.writeOciServeRefreshToken(
        _settings.baseUrl,
        _storedLogin(),
      );
      final auth = _FakeAuth()
        ..refreshError = const OciServeException('refresh_refused');
      final container = _container(api, secrets, auth: auth);
      addTearDown(container.dispose);
      container.read(ociServeProvider);
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final state = container.read(ociServeProvider);
      expect(state.authenticated, isFalse);
      expect(state.errorCode, 'restore_failed');
      expect(state.hasStoredLogin, isTrue);
      expect(
        await secrets.readOciServeRefreshToken(_settings.baseUrl),
        _storedLogin(),
      );
    },
  );

  test(
    'a cross-host identity provider is disclosed before discovery',
    () async {
      api.installationValue = OciServeInstallation(
        clientId: 'desktop',
        issuer: Uri.parse('https://login.example'),
      );
      api.oidcValue = OciServeOidcConfiguration(
        issuer: Uri.parse('https://login.example'),
        authorizationEndpoint: Uri.parse('https://login.example/authorize'),
        tokenEndpoint: Uri.parse('https://login.example/token'),
        jwksUri: Uri.parse('https://login.example/jwks'),
        metadata: const {},
        signingAlgorithms: const ['RS256'],
      );
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);

      expect(await notifier.login(), isFalse);
      expect(api.discoveries, 0);
      expect(
        container.read(ociServeProvider).errorCode,
        'identity_provider_confirmation_required',
      );
      expect(
        container.read(ociServeProvider).identityProviderHost,
        'login.example',
      );

      await notifier.acceptIdentityProvider('login.example');
      expect(await notifier.login(), isTrue);
      expect(api.discoveries, 1);
    },
  );

  test('playback stays bound to its original server and account', () async {
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    await notifier.login();

    for (final session in [
      _session(server: 'https://other.example'),
      _session(account: 'other'),
    ]) {
      await expectLater(
        notifier.reportPlayback(
          session: session,
          report: _report,
          startedAt: DateTime.now(),
        ),
        throwsA(
          isA<OciServeException>().having(
            (error) => error.code,
            'code',
            'playback_session_refused',
          ),
        ),
      );
    }
  });

  for (final web in [false, true]) {
    const other = OciServeAccount(
      id: 'other',
      memberships: [OciServeMembership(organizationId: 'org')],
    );
    test(
      'pending reports follow the active account on ${web ? "web" : "native"}',
      () async {
        if (web) {
          api.installationValue = OciServeInstallation(
            clientId: '',
            issuer: _installation.issuer,
            webSession: true,
          );
        }
        final container = _container(
          api,
          secrets,
          webSession: web ? _FakeWebSession() : null,
        );
        addTearDown(container.dispose);
        final notifier = container.read(ociServeProvider.notifier);
        OciServeState current() => container.read(ociServeProvider);
        Future<void> queue() => notifier.reportPlayback(
          session: _session(account: current().account!.id),
          report: _report,
          startedAt: DateTime.now(),
        );
        Future<void> checkServerChangeBlocked() async {
          await expectLater(
            notifier.saveSettings(
              _settings.copyWith(baseUrl: 'https://other.example'),
            ),
            throwsA(
              isA<OciServeException>().having(
                (error) => error.code,
                'code',
                'pending_reports_not_discarded',
              ),
            ),
          );
          expect(current().settings.baseUrl, _settings.baseUrl);
          expect(current().pendingReports, 0);
        }

        await notifier.saveSettings(_settings);
        expect(await notifier.login(), isTrue);
        await notifier.flushPendingReports();
        await queue();
        api.failReports = true;
        await notifier.flushPendingReports();
        final first = api.lastSnapshot!.sessionId;
        expect(current().pendingReports, 1);

        // Ook vóór de achtergrondcontrole mag geen oude telling oplichten.
        final visible = <int>[];
        container.listen(ociServeProvider, (_, next) {
          if (!next.authenticated || next.account?.id == other.id) {
            visible.add(next.pendingReports);
          }
        });
        expect(await notifier.logout(), isTrue);
        expect(current().pendingSync, 0);
        expect(current().warningCode, isNull);
        await checkServerChangeBlocked();
        api.account = other;
        expect(await notifier.login(), isTrue);
        await notifier.flushPendingReports();
        expect(visible, isNotEmpty);
        expect(visible, everyElement(0));
        expect(current().warningCode, isNull);
        expect(api.reports, 1);

        await queue();
        expect(current().pendingReports, 1);
        await queue();
        await notifier.flushPendingReports();
        expect(current().pendingReports, 2);
        expect(api.lastSnapshot!.sessionId, isNot(first));
        api.failReports = false;
        await notifier.flushPendingReports();
        expect(current().pendingReports, 0);
        expect(api.reports, 5);

        await checkServerChangeBlocked();

        // Alleen het rapport van het eerste account moet nog bestaan.
        api.account = _account;
        api.failReports = true;
        expect(await notifier.login(forceLogin: true), isTrue);
        await notifier.flushPendingReports();
        expect(current().pendingReports, 1);
        expect(api.lastSnapshot!.sessionId, first);
        api.failReports = false;
        await notifier.flushPendingReports();
        expect(api.lastSnapshot!.sessionId, first);
        expect(current().pendingReports, 0);
        expect(await secrets.readOciServeOutbox(_settings.baseUrl), isNull);
      },
    );

    test(
      'reloading the provider restores only own durable reports on ${web ? "web" : "native"}',
      () async {
        final browser = web ? _FakeWebSession() : null;
        if (browser != null) {
          api.installationValue = OciServeInstallation(
            clientId: '',
            issuer: _installation.issuer,
            webSession: true,
          );
          browser.restored = await browser.login(_settings);
        }
        final first = _container(api, secrets, webSession: browser);
        final notifier = first.read(ociServeProvider.notifier);
        await notifier.saveSettings(_settings);
        expect(await notifier.login(forceLogin: true), isTrue);
        await notifier.flushPendingReports();
        await notifier.reportPlayback(
          session: _session(),
          report: _report,
          startedAt: DateTime.now(),
        );
        first.dispose();

        api.failReports = true;
        for (final account in [other, _account]) {
          api.account = account;
          final fresh = _container(api, secrets, webSession: browser);
          addTearDown(fresh.dispose);
          final ready = Completer<void>();
          fresh.listen(ociServeProvider, (_, next) {
            if (next.authenticated && !ready.isCompleted) ready.complete();
          });
          await ready.future;
          await fresh.read(ociServeProvider.notifier).flushPendingReports();
          expect(fresh.read(ociServeProvider).account?.id, account.id);
          expect(
            fresh.read(ociServeProvider).pendingReports,
            !web && account.id == _account.id ? 1 : 0,
          );
        }
      },
    );
  }

  test(
    'a delayed enqueue updates the same account after remember-login changes',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);
      await notifier.flushPendingReports();

      final gate = Completer<void>();
      final blocked = OciServeOutboxMutex.serialized(
        _settings.baseUrl,
        () => gate.future,
      );
      final enqueue = notifier.reportPlayback(
        session: _session(),
        report: _report,
        startedAt: DateTime.now(),
      );
      await notifier.saveSettings(_settings.copyWith(rememberLogin: false));
      gate.complete();
      await blocked;
      await enqueue;
      expect(container.read(ociServeProvider).pendingReports, 1);
    },
  );

  test(
    'a delayed enqueue cannot move to another server or restore a signed-out count',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);
      await notifier.flushPendingReports();

      final gate = Completer<void>();
      final blocked = OciServeOutboxMutex.serialized(
        _settings.baseUrl,
        () => gate.future,
      );
      final enqueue = notifier.reportPlayback(
        session: _session(),
        report: _report,
        startedAt: DateTime.now(),
      );
      await notifier.logout();
      const otherServer = 'https://other.example';
      final change = expectLater(
        notifier.saveSettings(_settings.copyWith(baseUrl: otherServer)),
        throwsA(
          isA<OciServeException>().having(
            (error) => error.code,
            'code',
            'pending_reports_not_discarded',
          ),
        ),
      );
      gate.complete();
      await blocked;
      await enqueue;
      await change;
      expect(container.read(ociServeProvider).pendingSync, 0);
      expect(
        await secrets.readOciServeOutbox(_settings.baseUrl),
        contains('"account_id":"user"'),
      );
      expect(await secrets.readOciServeOutbox(otherServer), isNull);
    },
  );

  test(
    'progress counts all own reports, including legacy, but leaves exam answers alone',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);
      await notifier.flushPendingReports();
      const exam = {
        'account_id': 'user',
        'organization_id': 'org',
        'kind': 'exam_answer_v1',
      };
      await secrets.writeOciServeOutbox(
        _settings.baseUrl,
        jsonEncode([
          exam,
          for (var i = 0; i < 6; i++)
            {
              'account_id': 'user',
              'organization_id': 'org',
              'snapshot': {
                'session_id': 'legacy-$i',
                'course_version_id': 'v1',
                'lesson_id': 'l1',
                'started_at': '2026-09-06T00:00:00.000Z',
                'ended_at': '2026-09-06T00:01:00.000Z',
                'last_slide_anchor': 'a',
                'completed': false,
                'slide_time_ms': {'a': 1},
              },
            },
        ]),
      );
      api.reportCompleter = Completer<void>();
      final flushing = notifier.flushPendingReports();
      await api.firstReport.future;
      expect(container.read(ociServeProvider).pendingReports, 6);
      api.reportCompleter!.complete();
      await flushing;
      expect(api.reports, 5);
      expect(container.read(ociServeProvider).pendingReports, 1);
      await notifier.flushPendingReports();
      expect(api.reports, 6);
      expect(container.read(ociServeProvider).pendingReports, 0);
      expect(
        jsonDecode((await secrets.readOciServeOutbox(_settings.baseUrl))!),
        [exam],
      );
    },
  );

  test('queued playback rechecks active membership before sending', () async {
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    await notifier.login();
    await notifier.reportPlayback(
      session: _session(),
      report: _report,
      startedAt: DateTime.now(),
    );
    api.account = const OciServeAccount(
      id: 'user',
      memberships: [OciServeMembership(organizationId: 'other')],
    );

    await notifier.flushPendingReports();

    expect(api.reports, 0);
    expect(container.read(ociServeProvider).pendingReports, 1);
  });

  test('login does not wait for the bounded outbox flush', () async {
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    await notifier.login();
    await notifier.reportPlayback(
      session: _session(),
      report: _report,
      startedAt: DateTime.now(),
    );
    await notifier.logout();
    api.reportCompleter = Completer<void>();

    expect(
      await notifier.login().timeout(const Duration(milliseconds: 200)),
      isTrue,
    );
    // Aanmelden wacht niet op de opslag of de server. Controleer de nieuwe
    // telling zodra de achtergrondcontrole de eigen wachtrij heeft gelezen.
    await api.firstReport.future;
    expect(container.read(ociServeProvider).pendingReports, 1);
    api.reportCompleter!.complete();
    await notifier.flushPendingReports();
  });

  test('logout wins over a stale login completion', () async {
    final auth = _FakeAuth()..loginCompleter = Completer<OciServeTokens>();
    final container = _container(api, secrets, auth: auth);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);

    final login = notifier.login();
    await Future<void>.delayed(Duration.zero);
    await notifier.logout();
    auth.loginCompleter!.complete(
      OciServeTokens(
        accessToken: 'late',
        refreshToken: 'late',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      ),
    );

    expect(await login, isFalse);
    expect(container.read(ociServeProvider).authenticated, isFalse);
  });

  test(
    'logout deletes lesson tabs before closing their server sessions',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      await notifier.login();
      notifier.closeLearningTabsLocally = () {
        api.lessonLifecycle.add('local');
        return [_session()];
      };

      await notifier.logout();

      expect(api.lessonLifecycle, ['local', 'server:lesson-session']);
      expect(container.read(ociServeProvider).authenticated, isFalse);
    },
  );

  test(
    'disabling OciServe closes lessons before account state is cleared',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      await notifier.login();
      notifier.closeLearningTabsLocally = () {
        api.lessonLifecycle.add('local');
        return [_session()];
      };

      await notifier.setEnabled(false);

      expect(api.lessonLifecycle, ['local', 'server:lesson-session']);
    },
  );

  test('server changes never silently discard pending playback', () async {
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    await notifier.login();
    await notifier.reportPlayback(
      session: _session(),
      report: _report,
      startedAt: DateTime.now(),
    );

    await expectLater(
      notifier.saveSettings(
        _settings.copyWith(baseUrl: 'https://other.example'),
      ),
      throwsA(
        isA<OciServeException>().having(
          (error) => error.code,
          'code',
          'pending_reports_not_discarded',
        ),
      ),
    );
    expect(
      container.read(ociServeProvider).settings.baseUrl,
      _settings.baseUrl,
    );
    expect(await secrets.readOciServeOutbox(_settings.baseUrl), isNotNull);
  });

  test('a server change invalidates the authenticated session', () async {
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    await notifier.login();

    await notifier.saveSettings(
      _settings.copyWith(baseUrl: 'https://other.example'),
    );

    expect(container.read(ociServeProvider).authenticated, isFalse);
    expect(container.read(ociServeProvider).account, isNull);
  });

  test(
    'a full outbox reports a machine-readable warning without loss',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      await notifier.login();
      await notifier.flushPendingReports();
      final item = {
        'account_id': 'user',
        'organization_id': 'org',
        'snapshot': {
          'session_id': 'session',
          'course_version_id': 'v1',
          'lesson_id': 'l1',
          'started_at': '2026-09-06T00:00:00.000Z',
          'ended_at': '2026-09-06T00:01:00.000Z',
          'last_slide_anchor': 'a',
          'completed': false,
          'slide_time_ms': {'a': 1},
        },
      };
      await secrets.writeOciServeOutbox(
        _settings.baseUrl,
        jsonEncode(List.filled(100, item)),
      );

      await expectLater(
        notifier.reportPlayback(
          session: _session(),
          report: _report,
          startedAt: DateTime.now(),
        ),
        throwsA(
          isA<OciServeException>().having(
            (error) => error.code,
            'code',
            'outbox_full',
          ),
        ),
      );
      expect(container.read(ociServeProvider).warningCode, 'outbox_full');
      expect(
        (jsonDecode((await secrets.readOciServeOutbox(_settings.baseUrl))!)
            as List),
        hasLength(100),
      );
    },
  );

  test('a stored refresh token is bound to issuer, client and endpoint', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey:
          '{"enabled":true,"baseUrl":"https://learn.example","rememberLogin":true}',
    });
    await secrets.writeOciServeRefreshToken(
      _settings.baseUrl,
      '{"version":1,"refresh_token":"refresh","issuer":"https://wrong.example","client_id":"desktop","token_endpoint":"https://learn.example/token"}',
    );
    final auth = _FakeAuth();
    final container = _container(api, secrets, auth: auth);
    addTearDown(container.dispose);
    container.read(ociServeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(auth.refreshes, 0);
    expect(container.read(ociServeProvider).errorCode, 'restore_failed');
    expect(container.read(ociServeProvider).serverUnavailable, isFalse);
    expect(container.read(ociServeProvider).authenticated, isFalse);
  });

  test('the OciServe owner resets settings, credential and outbox', () async {
    SharedPreferences.setMockInitialValues({
      kOciServeSettingsKey: jsonEncode(_settings.toJson()),
    });
    await secrets.writeOciServeRefreshToken(_settings.baseUrl, 'refresh');
    await secrets.writeOciServeOutbox(_settings.baseUrl, '[{"pending":true}]');
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    container.read(ociServeProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(
      await container.read(ociServeProvider.notifier).resetLocalData(),
      isTrue,
    );

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(kOciServeSettingsKey), isNull);
    expect(await secrets.readOciServeRefreshToken(_settings.baseUrl), isNull);
    expect(await secrets.readOciServeOutbox(_settings.baseUrl), isNull);
  });

  group('planning self-service', () {
    Future<OciServeNotifier> signedIn(ProviderContainer container) async {
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);
      return notifier;
    }

    test('leest aanbod en boekingen door naar de gateway', () async {
      final offering = OciServeOfferingSummary(
        id: 'off-1',
        courseVersionId: 'cv-1',
        name: 'Rijopleiding',
        status: 'open',
        selfEnrollmentEnabled: true,
        voucherRequired: false,
        maxSelfEnrollmentsPerParticipant: 2,
      );
      api.offeringListValue = OciServeOfferingList(offerings: [offering]);
      api.offeringValue = offering;
      api.bookingListValue = OciServeBookingList(
        bookings: [
          OciServeBooking(
            id: 'bk-1',
            sessionId: 'ses-1',
            enrollmentId: 'enr-1',
            status: OciServeBookingStatus.booked,
            participantId: 'user',
            sessionTitle: 'Ochtend',
            startsAt: DateTime.utc(2099, 1, 10, 9),
            endsAt: DateTime.utc(2099, 1, 10, 11),
            timezone: 'Europe/Amsterdam',
            offeringId: 'off-1',
            offeringName: 'Rijopleiding',
          ),
        ],
      );
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = await signedIn(container);

      final list = await notifier.courseOfferings('org');
      expect(list.offerings.single.id, 'off-1');
      final detail = await notifier.courseOffering(
        organizationId: 'org',
        offeringId: 'off-1',
      );
      expect(detail.name, 'Rijopleiding');
      final bookings = await notifier.myBookings('org', includePast: true);
      expect(bookings.bookings.single.id, 'bk-1');
    });

    test(
      'inschrijven en boekingsacties geven de idempotency-sleutel door',
      () async {
        api.registrationValue = const OciServeRegistration(
          enrollmentId: 'enr-1',
          bookings: [
            OciServeSessionBooking(
              id: 'bk-1',
              sessionId: 'ses-1',
              status: OciServeBookingStatus.booked,
            ),
          ],
        );
        api.sessionBookingValue = const OciServeSessionBooking(
          id: 'bk-1',
          sessionId: 'ses-1',
          status: OciServeBookingStatus.cancelled,
        );
        final container = _container(api, secrets);
        addTearDown(container.dispose);
        final notifier = await signedIn(container);

        final registration = await notifier.registerForOffering(
          organizationId: 'org',
          offeringId: 'off-1',
          sessionIds: const ['ses-1'],
          allowWaitlist: true,
          voucherCode: 'OCVO-AAAA-BBBB',
          idempotencyKey: 'key-register',
        );
        expect(registration.enrollmentId, 'enr-1');
        expect(api.lastIdempotencyKey, 'key-register');
        expect(api.lastVoucherCode, 'OCVO-AAAA-BBBB');
        expect(api.lastAllowWaitlist, isTrue);
        expect(api.lastSessionIds, ['ses-1']);

        await notifier.cancelBooking(
          organizationId: 'org',
          bookingId: 'bk-1',
          idempotencyKey: 'key-cancel',
        );
        await notifier.confirmBookingOffer(
          organizationId: 'org',
          bookingId: 'bk-1',
          idempotencyKey: 'key-confirm',
        );
        await notifier.declineBooking(
          organizationId: 'org',
          bookingId: 'bk-1',
          idempotencyKey: 'key-decline',
        );
        expect(api.bookingActionCalls, [
          'cancel:bk-1',
          'confirm:bk-1',
          'decline:bk-1',
        ]);
        expect(api.lastIdempotencyKey, 'key-decline');
      },
    );

    test('weigert een organisatie zonder lidmaatschap', () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = await signedIn(container);

      expect(
        () => notifier.myBookings('other-org'),
        throwsA(isA<OciServeException>()),
      );
      expect(
        () => notifier.registerForOffering(
          organizationId: 'other-org',
          offeringId: 'off-1',
          sessionIds: const ['ses-1'],
          allowWaitlist: false,
          idempotencyKey: 'key',
        ),
        throwsA(isA<OciServeException>()),
      );
    });
  });

  group('examens', () {
    test('examensessies en -pogingen gaan via de gateway', () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);

      final sessions = await notifier.examSessions('org');
      expect(sessions.sessions, isEmpty);

      final attempt = await notifier.startExamAttempt(
        organizationId: 'org',
        sessionId: 'session-1',
        idempotencyKey: 'key-start',
      );
      expect(attempt.id, 'attempt');
      expect(api.lastIdempotencyKey, 'key-start');

      expect(
        await notifier.currentExamItem(
          organizationId: 'org',
          attemptId: 'attempt',
        ),
        isNull,
      );

      const mutation = OciServeExamAnswerMutation(
        organizationId: 'org',
        attemptId: 'attempt',
        attemptItemId: 'item',
        answerData: {'text': 'antwoord'},
        challenge: 'abcdefghijklmnopqrstuv',
        revision: 0,
        idempotencyKey: 'key-answer',
      );
      final accepted = await notifier.answerExamItem(mutation: mutation);
      expect(accepted.revision, 1);

      final submitted = await notifier.submitExamAttempt(
        organizationId: 'org',
        attemptId: 'attempt',
        idempotencyKey: 'key-submit',
      );
      expect(submitted.id, 'attempt');
      expect(api.lastIdempotencyKey, 'key-submit');
    });
  });

  group('bewijs aanleveren', () {
    Future<OciServeNotifier> signedIn(ProviderContainer container) async {
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);
      return notifier;
    }

    test('bewijssoorten en bewijsstukken gaan via de gateway', () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = await signedIn(container);

      final types = await notifier.evidenceTypes('org');
      expect(types.single.title, 'BHV-certificaat');

      final item = await notifier.createEvidenceItem(
        organizationId: 'org',
        participantId: 'participant-1',
        evidenceTypeId: 'type-1',
        uploadId: 'upload-1',
        idempotencyKey: 'key-item',
        declaredValidUntil: DateTime.utc(2028, 1, 31),
      );
      expect(item.uploadId, 'upload-1');
      expect(item.declaredValidUntil, DateTime.utc(2028, 1, 31));
      expect(api.lastIdempotencyKey, 'key-item');

      expect(
        await notifier.evidenceItems(
          organizationId: 'org',
          participantId: 'participant-1',
        ),
        isEmpty,
      );
      expect(api.evidenceCalls, [
        'types:org',
        'create:participant-1:type-1:upload-1',
        'items:participant-1',
      ]);
    });

    test('weigert een organisatie zonder lidmaatschap', () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = await signedIn(container);

      expect(
        () => notifier.evidenceTypes('other-org'),
        throwsA(isA<OciServeException>()),
      );
      expect(
        () => notifier.createEvidenceItem(
          organizationId: 'other-org',
          participantId: 'participant-1',
          evidenceTypeId: 'type-1',
          uploadId: 'upload-1',
          idempotencyKey: 'key',
        ),
        throwsA(isA<OciServeException>()),
      );
      expect(
        () => notifier.evidenceItems(
          organizationId: 'other-org',
          participantId: 'participant-1',
        ),
        throwsA(isA<OciServeException>()),
      );
      expect(api.evidenceCalls, isEmpty);
    });
  });

  group('a server challenge for a stronger or more recent sign-in', () {
    late _StepUpApi stepApi;
    late _FakeAuth auth;
    late ProviderContainer container;
    late OciServeNotifier notifier;

    Future<void> signIn([OciServeSettings settings = _settings]) async {
      stepApi = _StepUpApi();
      auth = _FakeAuth();
      container = _container(stepApi, secrets, auth: auth);
      addTearDown(container.dispose);
      notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(settings);
      expect(await notifier.login(), isTrue);
    }

    test(
      'starts one sign-in that asks for what the server asked, then serves the call',
      () async {
        await signIn();

        await notifier.learningFeed('org');

        expect(auth.stepUps, hasLength(1));
        expect(auth.stepUps.single.acrValues, ['phr']);
        expect(auth.stepUps.single.maxAge, const Duration(minutes: 5));
        expect(stepApi.served, ['stepped-up']);
        // De nieuwe aanmelding blijft gelden voor wat erna komt.
        await notifier.learningFeed('org');
        expect(auth.stepUps, hasLength(1));
        expect(stepApi.served, ['stepped-up', 'stepped-up']);
        expect(container.read(ociServeProvider).authenticated, isTrue);
      },
    );

    test('keeps the remembered login in step with the new sign-in', () async {
      await signIn();
      await notifier.learningFeed('org');
      expect(
        await secrets.readOciServeRefreshToken(_settings.baseUrl),
        contains('"refresh_token":"refresh-2"'),
      );
    });

    test('stores nothing when the user chose not to stay signed in', () async {
      await signIn(_settings.copyWith(rememberLogin: false));
      await notifier.learningFeed('org');
      expect(auth.stepUps, hasLength(1));
      expect(await secrets.readOciServeRefreshToken(_settings.baseUrl), isNull);
    });

    test('lets simultaneous calls share one sign-in', () async {
      await signIn();
      auth.stepUpGate = Completer<void>();

      final calls = Future.wait([
        notifier.learningFeed('org'),
        notifier.examSessions('org'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(auth.stepUps, hasLength(1), reason: 'één browser, niet twee');

      auth.stepUpGate!.complete();
      await calls;
      expect(auth.stepUps, hasLength(1));
      expect(stepApi.served, ['stepped-up', 'stepped-up']);
    });

    test(
      'lets a call that was built before the sign-in use its result',
      () async {
        await signIn();
        stepApi.feedGate = Completer<void>();
        final early = notifier.learningFeed(
          'org',
        ); // gebouwd met het oude token
        await Future<void>.delayed(const Duration(milliseconds: 20));

        await notifier.examSessions('org'); // dit doet de aanmelding
        expect(auth.stepUps, hasLength(1));

        stepApi.feedGate!
            .complete(); // nu pas wordt het oude verzoek uitgedaagd
        await early;
        expect(auth.stepUps, hasLength(1), reason: 'geen tweede browser');
        expect(stepApi.served, ['stepped-up', 'stepped-up']);
      },
    );

    test(
      'refuses a sign-in by someone else and keeps the old session',
      () async {
        await signIn();
        stepApi.accountByToken['stepped-up'] = const OciServeAccount(
          id: 'someone-else',
          memberships: [OciServeMembership(organizationId: 'org')],
        );

        await expectLater(
          notifier.learningFeed('org'),
          throwsA(
            isA<OciServeException>().having(
              (e) => e.code,
              'code',
              'step_up_account_mismatch',
            ),
          ),
        );

        // Het token van de ander is nergens terechtgekomen.
        expect(
          await secrets.readOciServeRefreshToken(_settings.baseUrl),
          contains('"refresh_token":"refresh"'),
        );
        expect(container.read(ociServeProvider).account?.id, 'user');
        stepApi.challenge = null;
        await notifier.learningFeed('org');
        expect(stepApi.served.last, 'access');
      },
    );

    test('is not poisoned by a sign-in that failed', () async {
      await signIn();
      auth.stepUpError = const OciServeException('authorization_timeout');

      await expectLater(
        notifier.learningFeed('org'),
        throwsA(
          isA<OciServeException>().having(
            (e) => e.code,
            'code',
            'authorization_timeout',
          ),
        ),
      );
      expect(container.read(ociServeProvider).authenticated, isTrue);

      auth.stepUpError = null;
      await notifier.learningFeed('org');
      expect(
        auth.stepUps,
        hasLength(2),
        reason: 'de tweede poging mag opnieuw',
      );
      expect(stepApi.served, ['stepped-up']);
    });

    test('never opens a browser for work the user did not ask for', () async {
      await signIn();

      await expectLater(
        notifier.accountAvatar('hash'),
        throwsA(isA<OciServeStepUpRequired>()),
      );
      expect(auth.stepUps, isEmpty);
    });

    test('never opens a browser to close a lesson or to sign out', () async {
      await signIn();

      // Een lessessie sluiten na afloop is geen reden voor een nieuwe login...
      await notifier.closeLessonSession(_session());
      expect(auth.stepUps, isEmpty);

      // ...en uitloggen al helemaal niet, ook niet als de server het laatste
      // sluiten van een open les weigert.
      notifier.closeLearningTabsLocally = () => [_session()];
      expect(await notifier.logout(), isTrue);
      expect(auth.stepUps, isEmpty);
      expect(container.read(ociServeProvider).authenticated, isFalse);
    });

    for (final remember in [true, false]) {
      test('does not bring a session back that was signed out meanwhile '
          '(stay signed in: $remember)', () async {
        await signIn(_settings.copyWith(rememberLogin: remember));
        auth.stepUpGate = Completer<void>();

        final call = expectLater(
          notifier.learningFeed('org'),
          throwsA(
            isA<OciServeException>().having(
              (e) => e.code,
              'code',
              'not_authenticated',
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await notifier.logout();
        auth.stepUpGate!.complete();
        await call;

        final state = container.read(ociServeProvider);
        expect(state.authenticated, isFalse);
        // Ook het account van de uitgelogde sessie komt niet terug.
        expect(state.account, isNull);
        expect(
          await secrets.readOciServeRefreshToken(_settings.baseUrl),
          isNull,
        );
      });
    }
  });

  test(
    'a late lesson-open failure cannot add a report to a new account',
    () async {
      final container = _container(api, secrets);
      addTearDown(container.dispose);
      final notifier = container.read(ociServeProvider.notifier);
      await notifier.saveSettings(_settings);
      expect(await notifier.login(), isTrue);
      api.lessonOpenedError = const OciServeException('network');
      api.lessonOpenedGate = Completer<void>();
      await notifier.openLessonPackage(
        organizationId: 'org',
        lesson: const OciServeFeedItem(
          versionId: 'v1',
          lessonId: 'l1',
          title: 'Les',
        ),
        open: (bytes, password, profile, session) async => true,
      );
      expect(api.lessonOpenedCalls, 1);
      api.account = const OciServeAccount(
        id: 'other',
        memberships: [OciServeMembership(organizationId: 'org')],
      );
      expect(await notifier.login(forceLogin: true), isTrue);
      await notifier.flushPendingReports();

      api.lessonOpenedGate!.complete();
      await Future<void>.delayed(Duration.zero);
      await notifier.flushPendingReports();
      expect(container.read(ociServeProvider).pendingReports, 0);
      expect(api.lessonOpenedCalls, 1);
    },
  );

  test('een mislukte les-open-audit herhaalt met dezelfde sleutel', () async {
    api.lessonOpenedError = const OciServeException('network');
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    expect(await notifier.login(), isTrue);

    expect(
      await notifier.openLessonPackage(
        organizationId: 'org',
        lesson: const OciServeFeedItem(
          versionId: 'v1',
          lessonId: 'l1',
          title: 'Les',
        ),
        open: (bytes, password, profile, session) async => true,
      ),
      isTrue,
    );
    final queued = await _lessonOpenKey(secrets);
    expect(api.lessonOpenedKeys, [queued]);

    api.lessonOpenedError = null;
    await notifier.flushPendingReports();
    expect(api.lessonOpenedKeys, [queued, queued]);
  });

  test('een afgewezen les-open komt niet in de wachtrij', () async {
    api.lessonOpenedError = const OciServeException(
      'http_error',
      statusCode: 404,
    );
    final container = _container(api, secrets);
    addTearDown(container.dispose);
    final notifier = container.read(ociServeProvider.notifier);
    await notifier.saveSettings(_settings);
    expect(await notifier.login(), isTrue);

    expect(
      await notifier.openLessonPackage(
        organizationId: 'org',
        lesson: const OciServeFeedItem(
          versionId: 'v1',
          lessonId: 'l1',
          title: 'Les',
        ),
        open: (bytes, password, profile, session) async => true,
      ),
      isTrue,
    );
    for (var i = 0; i < 50 && api.lessonOpenedCalls == 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(api.lessonOpenedCalls, 1);
    expect(await secrets.readOciServeOutbox(_settings.baseUrl), isNull);

    api.lessonOpenedError = null;
    await notifier.flushPendingReports();
    expect(api.lessonOpenedCalls, 1);
  });
}

/// Wacht tot de les-open-audit in de versleutelde wachtrij staat en geeft
/// de idempotentiesleutel terug.
Future<String> _lessonOpenKey(SecretStore secrets) async {
  for (var i = 0; i < 50; i++) {
    final raw = await secrets.readOciServeOutbox(_settings.baseUrl);
    if (raw != null && raw.contains('lesson_opened_v1')) {
      final decoded = jsonDecode(raw) as List;
      final item = Map<String, Object?>.from(decoded.single as Map);
      return item['key']! as String;
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('les-open belandde niet in de wachtrij');
}
