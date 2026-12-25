import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ociserve_file_contract/ociserve_file_contract.dart'
    show CatalogEntry;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/learning_session.dart';
import '../models/ociserve_badge_readiness.dart';
import '../models/ociserve_certificate.dart';
import '../models/ociserve_portfolio_import.dart';
import '../models/ociserve_evidence.dart';
import '../models/ociserve_evidence_item.dart';
import '../models/ociserve_exam.dart';
import '../models/ociserve_exam_result.dart';
import '../models/ociserve_models.dart';
import '../models/ociserve_file_origin.dart';
import '../models/ociserve_settings.dart';
import '../models/ociserve_theme.dart';
import '../models/playback.dart';
import '../services/ociserve/ociserve_auth.dart';
import '../services/ociserve/ociserve_web_session.dart';
import '../services/ociserve/ociserve_exam_outbox.dart';
import '../services/ociserve/ociserve_gateway.dart';
import '../services/ociserve/ociserve_http.dart';
import '../services/ociserve/ociserve_step_up.dart';
import '../services/secret_store.dart';
import '../utils/log.dart';
import 'secret_store_provider.dart';

part 'ociserve_activation.dart';
part 'ociserve_provider_web.dart';
part 'ociserve_provider_step_up.dart';
part 'ociserve_state.dart';
part 'ociserve_provider_planning.dart';
part 'ociserve_provider_exams.dart';
part 'ociserve_provider_intake.dart';
part 'ociserve_provider_evidence_items.dart';
part 'ociserve_provider_account.dart';
part 'ociserve_provider_files.dart';
part 'ociserve_provider_skills.dart';
part 'ociserve_provider_portfolio.dart';
part 'ociserve_provider_certificates.dart';
part 'ociserve_provider_calendar.dart';
part 'ociserve_provider_themes.dart';
part 'ociserve_provider_invitations.dart';
part 'ociserve_provider_outbox.dart';

/// Owns OciServe connection/session state. Tokens stay private to the notifier;
/// consumers receive only the minimal account/membership read model.
/// Abstract: de self-service planningmethoden leven in de mixin
/// [_OciServePlanningMethods] (part-bestand) om dit bestand onder de
/// bestandsgrens te houden.
abstract class OciServeNotifierBase extends Notifier<OciServeState> {
  SecretStore get _secrets => ref.read(secretStoreProvider);

  /// Elke gateway die hier ontstaat kan een uitdaging van de server om een
  /// sterkere of recentere aanmelding zelf afhandelen (zie
  /// [_OciServeStepUpMethods]). De `epoch` is het aantal stap-omhoog-
  /// aanmeldingen op het moment dat het verzoek werd opgebouwd.
  OciServeGatewayFactory get _gatewayFactory {
    final factory = ref.read(ociServeGatewayFactoryProvider);
    return (settings) {
      final api = factory(settings);
      if (api is OciServeStepUpAware) {
        final epoch = _stepUpEpoch;
        (api as OciServeStepUpAware).stepUpHandler = (need) =>
            _handleStepUp(need, epoch);
      }
      return api;
    };
  }

  OciServeAuthenticatorFactory get _authFactory =>
      ref.read(ociServeAuthenticatorFactoryProvider);

  OciServeWebSessionClient get _web =>
      ref.read(ociServeWebSessionClientProvider);
  OciServeStepUpRequired? _pendingWebStepUp;
  final List<Map<String, Object?>> _webOutbox = [];
  void prepareBrowserLogin() {
    if (_web.available) _web.prepareLogin();
  }

  void cancelBrowserLogin() {
    if (!_web.available) return;
    ++_generation;
    _web.cancel();
    _tokens = null;
    state = state.copyWith(
      status: OciServeStatus.signedOut,
      clearAccount: true,
      clearError: true,
    );
  }

  Future<bool> _loginWeb({String? loginHint, bool forceLogin = false});
  Future<void> _activateWebSession(OciServeSettings settings, int generation);
  Future<String> _webAccessToken();
  Future<String> _completeWebStepUp(OciServeStepUpRequired need);
  Future<bool> _logoutWeb();

  OciServeTokens? _tokens;
  OciServeInstallation? _installation;
  OciServeOidcConfiguration? _configuration;
  int _generation = 0;
  Future<void>? _flushInFlight;
  int? _flushGeneration;
  Future<OciServeTokens>? _refreshInFlight;
  Future<void>? _secretWriteInFlight;
  int _stepUpEpoch = 0;
  Future<String>? _stepUpInFlight;
  final Map<String, LearningSessionRef> _activeLessonSessions = {};

  /// Lokale cleanup vóór logout en best-effort server-close.
  List<LearningSessionRef> Function()? closeLearningTabsLocally;

  @override
  OciServeState build() {
    final web = _web;
    ref.onDispose(() {
      ++_generation;
      web.cancel();
    });
    _initialize(++_generation);
    return const OciServeState();
  }

  Future<void> _initialize(int generation) async {
    OciServeSettings settings;
    try {
      final prefs = await SharedPreferences.getInstance();
      await _cleanCalendarPrefs(prefs);
      final raw = prefs.getString(kOciServeSettingsKey);
      settings = raw == null
          ? const OciServeSettings()
          : OciServeSettings.fromJson(
              Map<String, Object?>.from(jsonDecode(raw) as Map),
            );
    } catch (error, stack) {
      logError('OciServe: instellingen lezen', error.runtimeType, stack);
      settings = const OciServeSettings();
    }
    if (generation != _generation) return;
    state = OciServeState(settings: settings, status: OciServeStatus.signedOut);
    await _activateSession(settings, generation);
  }

  /// Zie [_OciServeStepUpMethods].
  Future<String> _handleStepUp(OciServeStepUpRequired need, int epoch);
  Future<T> _nonInteractive<T>(Future<T> Function() body);

  /// Sessie-activering voor "eLearning volgen": bewaarde aanmelding
  /// herstellen of de bereikbaarheid testen — implementatie in
  /// ociserve_activation.dart.
  Future<void> _activateSession(OciServeSettings settings, int generation);
  Future<void> _probeServerAvailability(
    OciServeSettings settings,
    int generation,
  );

  /// Auditregistraties — implementaties in ociserve_provider_account.dart.
  /// Staan abstract op de basis omdat `login()` en `openLessonPackage()` ze
  /// aanroepen en zelf in dit bestand leven.
  Future<void> _auditOciDeckLogin(OciServeApi gateway, String accessToken);
  Future<void> _auditLessonOpened({
    required LearningSessionRef session,
    required OciServeFeedItem lesson,
    required String accessToken,
  });

  /// De uitgaanswachtrij — implementaties in ociserve_provider_outbox.dart.
  /// Abstract op de basis omdat `login()`, `saveSettings()`, de activatie-
  /// flow en de account-methods ze aanroepen terwijl de wachtrij zelf in
  /// een eigen part-bestand woont.
  bool _ownsOutbox(String baseUrl, String accountId);
  void _flushInBackground();
  Future<void> _enqueue(
    String organizationId,
    OciServePlaybackSnapshot snapshot,
  );
  Future<void> _enqueueRaw(Map<String, Object?> item);
  Future<List<Map<String, Object?>>> _readOutbox({String? baseUrl});

  Future<void> saveSettings(
    OciServeSettings settings, {
    bool discardPendingReports = false,
  }) async {
    if (_web.available &&
        settings.baseUrl.trim().isEmpty &&
        _web.origin != null) {
      settings = settings.copyWith(baseUrl: _web.origin);
    }
    if (_web.available && state.authenticating) _web.cancel();
    ++_generation;
    final old = state.settings;
    final serverChanged = old.normalizedBaseUrl != settings.normalizedBaseUrl;
    if (serverChanged) {
      await _finishLearningSessions(
        settings: old,
        accountId: state.account?.id,
        access: _tokens?.accessToken,
      );
      final pending = old.normalizedBaseUrl.isEmpty
          ? const <Map<String, Object?>>[]
          : await OciServeOutboxMutex.serialized(
              old.normalizedBaseUrl,
              () => _readOutbox(baseUrl: old.normalizedBaseUrl),
            );
      if (pending.isNotEmpty && !discardPendingReports) {
        state = state.copyWith(warningCode: 'pending_reports_not_discarded');
        throw const OciServeException('pending_reports_not_discarded');
      }
      await _secretWriteInFlight;
      await _clearLocalSession(old, clearOutbox: discardPendingReports);
      _tokens = null;
      _installation = null;
      _configuration = null;
      _refreshInFlight = null;
      settings = settings.copyWith(acceptedIdentityProviderHost: '');
    }
    state = state.copyWith(
      settings: settings,
      status: settings.enabled && state.authenticated && !serverChanged
          ? OciServeStatus.authenticated
          : OciServeStatus.signedOut,
      // De bewaarde login is weg bij een andere server of als "ingelogd
      // blijven" uitgaat — hieronder wordt hij dan ook echt verwijderd.
      hasStoredLogin:
          !serverChanged && settings.rememberLogin && state.hasStoredLogin,
      // Bij een andere server is een eerdere bereikbaarheidsuitslag
      // niets meer waard.
      serverReachable: serverChanged ? false : state.serverReachable,
      // Uitschakelen loopt hieronder via logout. Tot die cleanup klaar is,
      // blijft het account alleen intern beschikbaar om lessessies te sluiten.
      clearAccount: serverChanged,
      clearError: true,
      clearWarning: true,
      clearIdentityProviderHost: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kOciServeSettingsKey, jsonEncode(settings.toJson()));
    if (!settings.rememberLogin) {
      await _secretWriteInFlight;
      await _secrets.deleteOciServeRefreshToken(settings.normalizedBaseUrl);
    }
    if (!settings.enabled) {
      await logout();
    } else if (!old.enabled) {
      // "eLearning volgen" net aangezet: meteen activeren — de bewaarde
      // aanmelding herstellen of de bereikbaarheid testen, zodat het
      // lampje niet tot herstart of een handmatige login op "ingesteld"
      // blijft staan.
      unawaited(_activateSession(settings, ++_generation));
    }
  }

  Future<void> setEnabled(bool enabled) =>
      saveSettings(state.settings.copyWith(enabled: enabled));

  Future<bool> _restoreCachedLogin() async {
    if (state.authenticated) return true;
    final settings = state.settings;
    if (!settings.enabled || !settings.isConfigured || !_secrets.canStore) {
      return false;
    }
    final stored = await _secrets.readOciServeRefreshToken(
      settings.normalizedBaseUrl,
    );
    if (stored == null || stored.isEmpty) return false;
    await _initialize(++_generation);
    return state.authenticated;
  }

  /// [loginHint] + [forceLogin] komen uit de uitnodigingsreis (#2425): de
  /// aanmelding stuurt `login_hint` en `prompt=login` zodat een eventueel
  /// nog openstaande sessie van de uitnodiger niet stilletjes wordt
  /// hergebruikt. Een herstelde sessie slaat dat bewust over — dat zou juist
  /// de inlog van de uitnodiger terugpakken.
  Future<bool> login({String? loginHint, bool forceLogin = false}) async {
    if (_web.available) {
      return _loginWeb(loginHint: loginHint, forceLogin: forceLogin);
    }
    // Bij een uitnodiging slaan we de herstelde sessie over: die zou juist
    // een bestaande inlog (bijv. van de uitnodiger) kunnen terugpakken.
    if (loginHint == null &&
        !forceLogin &&
        state.settings.rememberLogin &&
        await _restoreCachedLogin()) {
      return true;
    }
    final generation = ++_generation;
    final settings = state.settings;
    if (!settings.enabled || !_secrets.canStore) {
      state = state.copyWith(errorCode: 'not_available');
      return false;
    }
    final invalid = validateOciServeBaseUrl(settings.baseUrl);
    if (invalid != null) {
      state = state.copyWith(errorCode: invalid);
      return false;
    }
    state = state.copyWith(
      status: OciServeStatus.authenticating,
      clearAccount: true,
      clearError: true,
    );
    try {
      final connection = await _connect(settings);
      final resolvedSettings = connection.settings;
      final gateway = connection.gateway;
      final installation = connection.installation;
      if (generation != _generation) return false;
      await _storeResolvedSettings(resolvedSettings);
      _requireAcceptedIdentityProvider(resolvedSettings, installation);
      final configuration = await gateway.discoverOidc(installation);
      if (generation != _generation) return false;
      final tokens = await _authFactory(resolvedSettings).login(
        installation,
        configuration,
        loginHint: loginHint,
        forceLogin: forceLogin,
      );
      final account = await gateway.me(tokens.accessToken);
      if (account.activeMemberships.isEmpty) {
        throw const OciServeException('no_active_membership');
      }
      if (generation != _generation) return false;
      _installation = installation;
      _configuration = configuration;
      _tokens = tokens;
      if (resolvedSettings.rememberLogin) {
        await _persistRefreshToken(resolvedSettings, tokens);
        if (generation != _generation) return false;
      }
      state = state.copyWith(
        status: OciServeStatus.authenticated,
        account: account,
        hasStoredLogin: resolvedSettings.rememberLogin,
        serverReachable: true,
      );
      _flushInBackground();
      // Alleen dit punt is een interactieve PKCE-aanmelding: refresh en
      // herstelde sessies lopen via _activateSession/_accessToken en moeten
      // geen auditpunt zetten (#2428).
      unawaited(_auditOciDeckLogin(gateway, tokens.accessToken));
      return true;
    } catch (error, stack) {
      logError('OciServe: aanmelden afronden', error, stack);
      if (generation != _generation) return false;
      _tokens = null;
      state = state.copyWith(
        status: OciServeStatus.signedOut,
        clearAccount: true,
        errorCode: _safeErrorCode(error),
      );
      return false;
    }
  }

  Future<
    ({
      OciServeSettings settings,
      OciServeApi gateway,
      OciServeInstallation installation,
    })
  >
  _connect(OciServeSettings settings) async {
    Object? firstError;
    StackTrace? firstStack;
    for (final candidate in ociServeConnectionCandidates(settings)) {
      try {
        final gateway = _gatewayFactory(candidate);
        final installation = await gateway.installation().timeout(
          const Duration(seconds: 3),
        );
        return (
          settings: candidate,
          gateway: gateway,
          installation: installation,
        );
      } catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
      }
    }
    Error.throwWithStackTrace(firstError!, firstStack!);
  }

  Future<void> _storeResolvedSettings(OciServeSettings settings) async {
    if (state.settings.normalizedBaseUrl == settings.normalizedBaseUrl) return;
    state = state.copyWith(settings: settings);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kOciServeSettingsKey, jsonEncode(settings.toJson()));
  }

  Future<bool> logout() async {
    if (_web.available) return _logoutWeb();
    ++_generation;
    final settings = state.settings;
    await _finishLearningSessions(
      settings: settings,
      accountId: state.account?.id,
      access: _tokens?.accessToken,
    );
    _tokens = null;
    _installation = null;
    _configuration = null;
    _refreshInFlight = null;
    state = state.copyWith(
      status: OciServeStatus.signedOut,
      clearAccount: true,
      clearError: true,
      hasStoredLogin: false,
    );
    try {
      await _secretWriteInFlight;
      await _clearLocalSession(settings, clearOutbox: false);
      return true;
    } catch (error, stack) {
      logError('OciServe: lokale sessie wissen', error.runtimeType, stack);
      state = state.copyWith(errorCode: 'logout_cleanup_failed');
      return false;
    }
  }

  /// Wist na de algemene resetbevestiging ook de OciServe-instellingen,
  /// de versleutelde voortgangswachtrij en alle lokale agendadatums.
  Future<bool> resetLocalData() async {
    if (_web.available && state.settings.isConfigured) {
      try {
        await _web.logout(state.settings, sessionMarker: _tokens?.accessToken);
      } catch (error, stack) {
        logError(
          'OciServe: websessie bij reset afmelden',
          error.runtimeType,
          stack,
        );
      }
      _web.cancel();
      _webOutbox.clear();
    }

    ++_generation;
    var settings = state.settings;
    await _finishLearningSessions(
      settings: settings,
      accountId: state.account?.id,
      access: _tokens?.accessToken,
    );
    _tokens = null;
    _installation = null;
    _configuration = null;
    _refreshInFlight = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (settings.normalizedBaseUrl.isEmpty) {
        final raw = prefs.getString(kOciServeSettingsKey);
        if (raw != null) {
          settings = OciServeSettings.fromJson(
            Map<String, Object?>.from(jsonDecode(raw) as Map),
          );
        }
      }
      await _secretWriteInFlight;
      await _clearLocalSession(settings, clearOutbox: true);
      await _cleanCalendarPrefs(prefs, reset: true);
      await prefs.remove(kOciServeSettingsKey);
      state = const OciServeState(status: OciServeStatus.signedOut);
      return true;
    } catch (error, stack) {
      logError('OciServe: lokale gegevens wissen', error.runtimeType, stack);
      state = state.copyWith(errorCode: 'reset_cleanup_failed');
      return false;
    }
  }

  /// Executes within a captured session; a refresh may happen, a tenant or
  /// account switch must never deliver the previous result to a new session.
  Future<T> fileOperation<T>(
    String organizationId,
    Future<T> Function(OciServeApi api, String token) operation, {
    OciServeRequestScope? scope,
  }) async {
    final generation = _generation;
    final settings = state.settings;
    _requireMembership(organizationId);
    final access = await _accessToken();
    if (_generation != generation) throw const OciServeException('cancelled');
    if (scope?.cancelled == true) throw const OciServeException('cancelled');
    final T result;
    try {
      result = await (scope == null
          ? operation(_gatewayFactory(settings), access)
          : scope.run(() => operation(_gatewayFactory(settings), access)));
    } on OciServeException catch (error) {
      if (_web.available &&
          error.statusCode == 401 &&
          generation == _generation) {
        _tokens = null;
        state = state.copyWith(
          status: OciServeStatus.signedOut,
          clearAccount: true,
          errorCode: 'session_expired',
        );
      }
      rethrow;
    }
    if (_generation != generation) throw const OciServeException('cancelled');
    _requireMembership(organizationId);
    return result;
  }

  Future<bool> managePasskeys() async {
    final uri = state.account?.passkeyManagementUrl;
    final issuer = _installation?.issuer;
    if (!state.authenticated ||
        state.account?.passwordlessEnrollable != true ||
        uri == null ||
        issuer == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.origin != issuer.origin ||
        uri.hasFragment) {
      throw const OciServeException('passkey_management_unavailable');
    }
    return ref.read(ociServeAccountBrowserProvider).open(uri);
  }

  Future<void> acceptIdentityProvider(String host) async {
    final normalized = host.trim().toLowerCase();
    if (normalized.isEmpty || normalized != state.identityProviderHost) {
      throw const OciServeException('identity_provider_mismatch');
    }
    if (_web.available) _web.prepareLogin();
    await saveSettings(
      state.settings.copyWith(acceptedIdentityProviderHost: normalized),
    );
  }

  Future<List<OciServeFeedItem>> learningFeed(String organizationId) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(
      state.settings,
    ).learningFeed(accessToken: access, organizationId: organizationId);
  }

  Future<OciServeLearningState> learningState(String organizationId) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(
      state.settings,
    ).learningState(accessToken: access, organizationId: organizationId);
  }

  Future<OciServePrivacyData> privacyData(String organizationId) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(
      state.settings,
    ).privacyData(accessToken: access, organizationId: organizationId);
  }

  // — Evidence & badges —

  Future<List<EvidenceUpload>> listEvidence({
    required String organizationId,
    required String participantId,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).listEvidence(
      accessToken: access,
      organizationId: organizationId,
      participantId: participantId,
    );
  }

  Future<List<OciServeQualification>> listQualifications({
    required String organizationId,
    required String participantId,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).listQualifications(
      accessToken: access,
      organizationId: organizationId,
      participantId: participantId,
    );
  }

  Future<EvidenceUpload> requestEvidenceSlot({
    required String organizationId,
    required EvidenceUploadRequest request,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).requestEvidenceSlot(
      accessToken: access,
      organizationId: organizationId,
      request: request,
    );
  }

  Future<EvidenceUpload> uploadEvidenceContent({
    required String organizationId,
    required String evidenceId,
    required Uint8List bytes,
    required String contentType,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).uploadEvidenceContent(
      accessToken: access,
      organizationId: organizationId,
      evidenceId: evidenceId,
      bytes: bytes,
      contentType: contentType,
    );
  }

  Future<EvidenceUpload> evidenceDetail({
    required String organizationId,
    required String evidenceId,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).evidenceDetail(
      accessToken: access,
      organizationId: organizationId,
      evidenceId: evidenceId,
    );
  }

  Future<Uint8List> downloadEvidence({
    required String organizationId,
    required String evidenceId,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).downloadEvidence(
      accessToken: access,
      organizationId: organizationId,
      evidenceId: evidenceId,
    );
  }

  Future<Uri> badgeAdministrationUrl(String organizationId) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _gatewayFactory(state.settings).badgeAdministrationUrl(
      accessToken: access,
      organizationId: organizationId,
    );
  }

  /// Opent een tijdelijke les zonder de sleutel in state of opslag te bewaren.
  Future<bool> openLessonPackage({
    required String organizationId,
    required OciServeFeedItem lesson,
    required Future<bool> Function(
      Uint8List bytes,
      String password,
      String packageProfile,
      LearningSessionRef session,
    )
    open,
  }) async {
    _requireMembership(organizationId);
    final serverUrl = state.settings.normalizedBaseUrl;
    final accountId = state.account!.id;
    final access = await _accessToken();
    final gateway = _gatewayFactory(state.settings);
    final grant = await gateway.startLessonSession(
      accessToken: access,
      organizationId: organizationId,
      versionId: lesson.versionId,
      lessonId: lesson.lessonId,
    );
    final session = LearningSessionRef(
      serverUrl: serverUrl,
      accountId: accountId,
      organizationId: organizationId,
      enrollmentId: lesson.enrollmentId,
      courseVersionId: lesson.versionId,
      lessonId: lesson.lessonId,
      playbackSessionId: grant.id,
      packageHash: grant.digestSha256,
      startedAt: DateTime.now().toUtc(),
      expiresAt: grant.expiresAt,
    );
    var opened = false;
    try {
      final package = await gateway.lessonSessionPackage(
        accessToken: access,
        organizationId: organizationId,
        grant: grant,
      );
      opened = await open(
        package.bytes,
        grant.packagePassword,
        package.packageProfile,
        session,
      );
      if (opened) {
        _activeLessonSessions[session.playbackSessionId] = session;
        // Pas ná de digest-controle én een geslaagde open (#2428). De call
        // mag afspelen niet vertragen: bijzaak die desnoods in de wachtrij
        // belandt.
        unawaited(
          _auditLessonOpened(
            session: session,
            lesson: lesson,
            accessToken: access,
          ),
        );
      }
      return opened;
    } finally {
      if (!opened) await _closeLessonSessionBestEffort(session, access: access);
    }
  }

  /// Sluit serverzijde pas nadat de tablaag lokaal inhoud en assets vergat.
  Future<void> closeLessonSession(LearningSessionRef session) async {
    _activeLessonSessions.remove(session.playbackSessionId);
    await _closeLessonSessionBestEffort(session);
  }

  Future<void> _finishLearningSessions({
    required OciServeSettings settings,
    required String? accountId,
    required String? access,
  }) async {
    final sessions =
        closeLearningTabsLocally?.call() ??
        _activeLessonSessions.values.toList(growable: false);
    _activeLessonSessions.clear();
    if (access == null || accountId == null) return;
    for (final session in sessions) {
      if (session.serverUrl != settings.normalizedBaseUrl ||
          session.accountId != accountId) {
        continue;
      }
      try {
        await _nonInteractive(
          () => _gatewayFactory(settings).closeLessonSession(
            accessToken: access,
            organizationId: session.organizationId,
            sessionId: session.playbackSessionId,
          ),
        );
      } catch (error, stack) {
        logError('OciServe: lessessie sluiten', error.runtimeType, stack);
      }
    }
  }

  Future<void> _closeLessonSessionBestEffort(
    LearningSessionRef session, {
    String? access,
  }) async {
    if (session.serverUrl != state.settings.normalizedBaseUrl ||
        session.accountId != state.account?.id) {
      return;
    }
    try {
      final token = access ?? await _accessToken();
      await _nonInteractive(
        () => _gatewayFactory(state.settings).closeLessonSession(
          accessToken: token,
          organizationId: session.organizationId,
          sessionId: session.playbackSessionId,
        ),
      );
    } catch (error, stack) {
      logError('OciServe: lessessie sluiten', error.runtimeType, stack);
    }
  }

  Future<Uint8List> courseImage({
    required String organizationId,
    required String imageHash,
  }) async {
    _requireMembership(organizationId);
    final access = await _accessToken();
    return _nonInteractive(
      () => _gatewayFactory(state.settings).courseImage(
        accessToken: access,
        organizationId: organizationId,
        imageHash: imageHash,
      ),
    );
  }

  Future<Uint8List> accountAvatar(String avatarHash) async {
    final access = await _accessToken();
    return _nonInteractive(
      () => _gatewayFactory(
        state.settings,
      ).accountAvatar(accessToken: access, avatarHash: avatarHash),
    );
  }

  Future<void> reportPlayback({
    required LearningSessionRef session,
    required PlaybackReport report,
    required DateTime startedAt,
  }) async {
    if (session.serverUrl != state.settings.normalizedBaseUrl ||
        session.accountId != state.account?.id) {
      throw const OciServeException('playback_session_refused');
    }
    _requireMembership(session.organizationId);
    final endedAt = DateTime.now().toUtc();
    final earliestAcceptedStart = endedAt.subtract(const Duration(hours: 24));
    final acceptedStart = startedAt.toUtc().isBefore(earliestAcceptedStart)
        ? earliestAcceptedStart
        : startedAt.toUtc();
    final snapshot = OciServePlaybackSnapshot(
      sessionId: _uuid.v4(),
      courseVersionId: session.courseVersionId,
      lessonId: session.lessonId,
      startedAt: acceptedStart,
      endedAt: endedAt,
      lastSlideAnchor: report.lastSlideId ?? '',
      completed: report.completed,
      slideTimeMs: {
        for (final timing in report.run.perSlide)
          timing.slideId: timing.spent.inMilliseconds.clamp(
            0,
            const Duration(hours: 12).inMilliseconds,
          ),
      },
    );
    await _enqueue(session.organizationId, snapshot);
  }

  Future<String> _accessToken() async {
    if (_web.available) return _webAccessToken();
    final current = _tokens;
    if (!state.authenticated || current == null) {
      throw const OciServeException('not_authenticated');
    }
    if (!current.isExpired) return current.accessToken;
    final installation = _installation;
    final configuration = _configuration;
    if (installation == null || configuration == null) {
      throw const OciServeException('not_authenticated');
    }
    final generation = _generation;
    final settings = state.settings;
    var refresh = _refreshInFlight;
    if (refresh == null) {
      refresh = _authFactory(
        settings,
      ).refresh(installation, configuration, current.refreshToken);
      _refreshInFlight = refresh;
    }
    try {
      final tokens = await refresh;
      if (generation != _generation) {
        throw const OciServeException('not_authenticated');
      }
      _tokens = tokens;
      if (settings.rememberLogin) {
        await _persistRefreshToken(settings, tokens);
        if (generation != _generation) {
          throw const OciServeException('not_authenticated');
        }
        if (!state.hasStoredLogin) {
          state = state.copyWith(hasStoredLogin: true);
        }
      }
      return tokens.accessToken;
    } finally {
      if (identical(_refreshInFlight, refresh)) _refreshInFlight = null;
    }
  }

  String? get _fileAccountId => state.authenticated ? state.account?.id : null;

  void _requireMembership(String organizationId) {
    if (!state.memberships.any(
      (membership) => membership.organizationId == organizationId,
    )) {
      throw const OciServeException('organization_refused');
    }
  }

  Future<void> _persistRefreshToken(
    OciServeSettings settings,
    OciServeTokens tokens,
  ) {
    final installation = _installation;
    final configuration = _configuration;
    if (installation == null || configuration == null) {
      throw const OciServeException('not_authenticated');
    }
    final write = _secrets.writeOciServeRefreshToken(
      settings.normalizedBaseUrl,
      jsonEncode({
        'version': 1,
        'refresh_token': tokens.refreshToken,
        'issuer': configuration.issuer.toString(),
        'client_id': installation.clientId,
        'token_endpoint': configuration.tokenEndpoint.toString(),
      }),
    );
    _secretWriteInFlight = write;
    return write.whenComplete(() {
      if (identical(_secretWriteInFlight, write)) {
        _secretWriteInFlight = null;
      }
    });
  }

  Future<void> _clearLocalSession(
    OciServeSettings settings, {
    required bool clearOutbox,
  }) async {
    if (settings.normalizedBaseUrl.isEmpty) return;
    await _secrets.deleteOciServeRefreshToken(settings.normalizedBaseUrl);
    if (clearOutbox) {
      await _secrets.deleteOciServeOutbox(settings.normalizedBaseUrl);
    }
  }

  static String _safeErrorCode(Object error) => switch (error) {
    OciServeException(:final code) => code,
    SecretStoreUnsupported() => 'keychain_unavailable',
    _ => 'connection_failed',
  };

  void _requireAcceptedIdentityProvider(
    OciServeSettings settings,
    OciServeInstallation installation,
  ) {
    final serverHost = Uri.parse(settings.normalizedBaseUrl).host.toLowerCase();
    final issuerHost = installation.issuer.host.toLowerCase();
    if (issuerHost == serverHost ||
        settings.acceptedIdentityProviderHost == issuerHost) {
      return;
    }
    state = state.copyWith(identityProviderHost: issuerHost);
    throw const OciServeException('identity_provider_confirmation_required');
  }

  String _boundRefreshToken(
    String stored,
    OciServeInstallation installation,
    OciServeOidcConfiguration configuration,
  ) {
    try {
      final value = Map<String, Object?>.from(jsonDecode(stored) as Map);
      if (value['version'] != 1 ||
          value['issuer'] != configuration.issuer.toString() ||
          value['client_id'] != installation.clientId ||
          value['token_endpoint'] != configuration.tokenEndpoint.toString()) {
        throw const FormatException();
      }
      final token = (value['refresh_token'] as String? ?? '').trim();
      if (token.isEmpty) throw const FormatException();
      return token;
    } catch (error, stack) {
      logError(
        'OciServe: bewaarde sessiebinding lezen',
        error.runtimeType,
        stack,
      );
      throw const OciServeException('stored_session_mismatch');
    }
  }
}

/// De concrete notifier: de kern uit [OciServeNotifierBase] plus de
/// planning-methoden uit [_OciServePlanningMethods].
class OciServeNotifier extends OciServeNotifierBase
    with
        _OciServeActivationMethods,
        _OciServeWebMethods,
        _OciServeStepUpMethods,
        _OciServePlanningMethods,
        _OciServeExamMethods,
        _OciServeIntakeMethods,
        _OciServeEvidenceItemMethods,
        _OciServeAccountMethods,
        _OciServeSkillMethods,
        _OciServePortfolioMethods,
        _OciServeCertificateMethods,
        _OciServeCalendarMethods,
        _OciServeThemeMethods,
        _OciServeInvitationMethods,
        _OciServeOutboxMethods {}
