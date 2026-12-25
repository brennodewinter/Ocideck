part of 'ociserve_provider.dart';

const _uuid = Uuid();

typedef OciServeGatewayFactory =
    OciServeApi Function(OciServeSettings settings);
typedef OciServeAuthenticatorFactory =
    OciServeAuthenticator Function(OciServeSettings settings);

final ociServeWebSessionClientProvider = Provider<OciServeWebSessionClient>(
  (ref) => createOciServeWebSessionClient(),
);

final ociServeAccountBrowserProvider = Provider<OciServeBrowserLauncher>(
  (ref) => const ExternalOciServeBrowserLauncher(),
);

final ociServeGatewayFactoryProvider = Provider<OciServeGatewayFactory>(
  (ref) =>
      (settings) => OciServeGateway(settings: settings),
);

final ociServeAuthenticatorFactoryProvider =
    Provider<OciServeAuthenticatorFactory>(
      (ref) =>
          (settings) => OciServePkceAuthenticator(settings: settings),
    );

final ociServeProvider = NotifierProvider<OciServeNotifier, OciServeState>(
  OciServeNotifier.new,
);

final ociServeEnabledProvider = Provider<bool>(
  (ref) =>
      ref.watch(ociServeProvider.select((state) => state.settings.enabled)),
);

/// De eLearning-koppeling is op elk platform zichtbaar. Op web legt de kaart
/// uit waarom aanmelden zonder veilige sleutelbos niet beschikbaar is.
final ociServeAvailableProvider = Provider<bool>((ref) => true);

/// True only after a restored or fresh token has successfully called `/me`.
final ociServeAuthenticatedProvider = Provider<bool>(
  (ref) => ref.watch(ociServeProvider.select((state) => state.authenticated)),
);

enum OciServeStatus { loading, signedOut, authenticating, authenticated }

String _restoreErrorCode(String errorCode) => switch (errorCode) {
  'identity_provider_confirmation_required' => errorCode,
  'connection_failed' || 'network' || 'timeout' => errorCode,
  _ => 'restore_failed',
};

class OciServeState {
  const OciServeState({
    this.settings = const OciServeSettings(),
    this.status = OciServeStatus.loading,
    this.account,
    this.errorCode,
    this.warningCode,
    this.identityProviderHost,
    this.pendingReports = 0,
    this.hasStoredLogin = false,
    this.serverReachable = false,
  });

  final OciServeSettings settings;
  final OciServeStatus status;
  final OciServeAccount? account;
  final String? errorCode;
  final String? warningCode;
  final String? identityProviderHost;

  /// Wachtende voortgang voor het actieve account op deze server.
  final int pendingReports;

  /// Er ligt een bewaarde aanmelding ("ingelogd blijven") voor deze server in
  /// de sleutelhanger — het "account ingesteld"-feit in het statuslampje.
  /// Niet hetzelfde als [authenticated]: die sessie kan verlopen zijn terwijl
  /// de bewaarde login gewoon bestaat, en andersom is een sessie zonder
  /// rememberLogin nooit bewaard.
  final bool hasStoredLogin;

  /// De server antwoordde op de laatste bereikbaarheidstest — los van of er
  /// een sessie of bewaarde aanmelding is. Alleen de bewuste test zet dit;
  /// [serverUnavailable] zegt het omgekeerde.
  final bool serverReachable;

  bool get authenticated =>
      settings.enabled &&
      status == OciServeStatus.authenticated &&
      account != null;

  /// De server was bij de laatste expliciete verbindingspoging niet bereikbaar.
  /// Andere aanmeldfouten krijgen geen netwerklabel: een geweigerd account is
  /// iets anders dan een ontbrekende verbinding en vraagt een andere oplossing.
  bool get serverUnavailable =>
      const {'connection_failed', 'network', 'timeout'}.contains(errorCode);

  bool get loading => status == OciServeStatus.loading;
  bool get authenticating => status == OciServeStatus.authenticating;
  List<OciServeMembership> get memberships =>
      account?.activeMemberships ?? const [];
  String? get error => errorCode;
  int get pendingSync => pendingReports;

  OciServeState copyWith({
    OciServeSettings? settings,
    OciServeStatus? status,
    OciServeAccount? account,
    bool clearAccount = false,
    String? errorCode,
    bool clearError = false,
    String? warningCode,
    bool clearWarning = false,
    String? identityProviderHost,
    bool clearIdentityProviderHost = false,
    int? pendingReports,
    bool? hasStoredLogin,
    bool? serverReachable,
  }) {
    // De wachtrij overleeft het afmelden. De telling en de bijbehorende
    // waarschuwing mogen ook tijdens het aanmelden nergens meeverhuizen.
    final sameSession =
        authenticated &&
        !clearAccount &&
        (account == null || account.id == this.account?.id) &&
        (status == null || status == OciServeStatus.authenticated) &&
        (settings == null ||
            (settings.enabled &&
                settings.normalizedBaseUrl == this.settings.normalizedBaseUrl));
    return OciServeState(
      settings: settings ?? this.settings,
      status: status ?? this.status,
      account: clearAccount ? null : account ?? this.account,
      errorCode: clearError ? null : errorCode ?? this.errorCode,
      warningCode: clearWarning
          ? null
          : warningCode ?? (sameSession ? this.warningCode : null),
      identityProviderHost: clearIdentityProviderHost
          ? null
          : identityProviderHost ?? this.identityProviderHost,
      pendingReports: sameSession ? pendingReports ?? this.pendingReports : 0,
      hasStoredLogin: hasStoredLogin ?? this.hasStoredLogin,
      serverReachable: serverReachable ?? this.serverReachable,
    );
  }
}
