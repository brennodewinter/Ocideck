part of '../settings_provider.dart';

/// The platform-backed store is installed at the application's entry point.
/// Embedded consumers and tests may supply their own store.
final sharedAppSettingsStoreProvider = Provider<SharedSettingsStore?>(
  (_) => null,
);

SharedSettingsStore platformSharedAppSettings() => SharedSettingsStore.platform(
  supportedLanguageCodes: AppLocalizations.languageNames.keys.toSet(),
);

class _SharedAppSettingsBinding {
  _SharedAppSettingsBinding(this._store);

  final SharedSettingsStore? _store;
  late final Future<void> _initialLoad;
  AppLifecycleListener? _lifecycle;
  SharedAppSettings _legacy = const SharedAppSettings();
  SharedAppSettings? _effective;
  String? _languagePreview;
  bool _languageSaved = false;
  int _revision = 0;
  Future<void> _writes = Future.value();

  void start(SettingsNotifier owner, Future<void> initialLoad) {
    _initialLoad = initialLoad;
    if (_store == null) return;
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(refresh(owner)),
    );
  }

  void dispose() => _lifecycle?.dispose();

  Future<({String language, String appearance})> loadInitial(
    String? localLanguage,
    String? savedAppearanceName,
    List<AppAppearanceProfile> appearances,
  ) async {
    final localAppearance = appearances
        .where((profile) => profile.name == savedAppearanceName)
        .firstOrNull;
    _legacy = SharedAppSettings(
      languageCode: _legacy.languageCode ?? localLanguage,
      appearance: SharedAppearance.fromProfileName(localAppearance?.name),
    );
    final shared = await _load();
    // Het toestemmingsvenster kan al een taal laten opslaan terwijl de
    // eerste gedeelde leesactie nog onderweg is.
    final language = _languageSaved
        ? _legacy.languageCode
        : shared.languageCode;
    _effective = SharedAppSettings(
      languageCode: language,
      appearance: shared.appearance,
    );
    return (
      language: language ?? localLanguage ?? _startupLanguageCode(),
      appearance: localAppearance?.isBuiltIn == false
          ? localAppearance!.name
          : shared.appearance?.profileName ?? localAppearance?.name ?? 'Europa',
    );
  }

  Future<SharedAppSettings> _load() async {
    await _writes;
    try {
      return await _store?.load(legacy: _legacy) ?? _legacy;
    } on Object catch (error, stack) {
      logError('Gedeelde appvoorkeur lezen mislukt', error, stack);
      return _legacy;
    }
  }

  Future<void> _publish(SharedAppSettings changes) {
    final store = _store;
    if (store == null) return _writes;
    _writes = _writes.then((_) async {
      try {
        await store.save(changes);
      } on Object catch (error, stack) {
        logError('Gedeelde appvoorkeur opslaan mislukt', error, stack);
      }
    });
    return _writes;
  }

  Future<void> refresh(SettingsNotifier owner) async {
    if (_store == null) return;
    await _initialLoad;
    if (!owner.mounted) return;
    final revision = ++_revision;
    final effective = await _load();
    if (!owner.mounted || revision != _revision) return;
    _effective = effective;
    final settings = owner.currentState;
    final language = _languagePreview == null
        ? effective.languageCode ?? settings.languageCode
        : settings.languageCode;
    final appearance = settings.appAppearanceProfile.isBuiltIn
        ? effective.appearance?.profileName ??
              settings.selectedAppAppearanceProfileName
        : settings.selectedAppAppearanceProfileName;
    if (settings.languageCode == language &&
        settings.selectedAppAppearanceProfileName == appearance) {
      return;
    }
    owner.currentState = settings.copyWith(
      languageCode: language,
      selectedAppAppearanceProfileName: appearance,
    );
  }

  void previewLanguage(SettingsNotifier owner, String code) {
    _languagePreview = code;
    owner.currentState = owner.currentState.copyWith(languageCode: code);
  }

  void discardLanguagePreview(SettingsNotifier owner, String original) {
    if (_languagePreview == null) return;
    _languagePreview = null;
    owner.currentState = owner.currentState.copyWith(
      languageCode: _effective?.languageCode ?? original,
    );
  }

  void saveLanguagePreview(SettingsNotifier owner, String original) {
    final preview = _languagePreview;
    if (preview == null || preview == original) {
      discardLanguagePreview(owner, original);
      return;
    }
    unawaited(setLanguage(owner, preview));
  }

  Future<void> setLanguage(SettingsNotifier owner, String code) async {
    _languagePreview = null;
    _languageSaved = true;
    _revision++;
    _legacy = SharedAppSettings(
      languageCode: code,
      appearance: _legacy.appearance,
    );
    _effective = SharedAppSettings(
      languageCode: code,
      appearance: _effective?.appearance,
    );
    owner.currentState = owner.currentState.copyWith(languageCode: code);
    await Future.wait<void>([
      owner._persist(
        'setLanguageCode',
        (prefs) => prefs.setString('languageCode', code),
      ),
      _publish(SharedAppSettings(languageCode: code)),
    ]);
  }

  Future<void> saveAppearanceProfiles(
    SettingsNotifier owner,
    List<AppAppearanceProfile> profiles, {
    required String selectedName,
    required bool applySelection,
    required bool shareSelection,
  }) async {
    final settings = owner.currentState;
    final builtIns = settings.appAppearanceProfiles
        .where((p) => p.isBuiltIn)
        .toList();
    final custom = <AppAppearanceProfile>[];
    for (final profile in profiles) {
      if (profile.isBuiltIn) continue;
      final name = owner._uniqueAppearanceName(
        profile.name,
        profiles: [...builtIns, ...custom],
      );
      custom.add(profile.copyWith(name: name, isBuiltIn: false));
    }
    final all = [...builtIns, ...custom];
    final current = settings.selectedAppAppearanceProfileName;
    final requested = applySelection ? selectedName : current;
    final exists = all.any((profile) => profile.name == requested);
    final selected = exists ? requested : appAppearanceFallback;
    final persistSelection = applySelection || selected != current;
    final appearance = SharedAppearance.fromProfileName(selected);
    final publishSelection = applySelection && shareSelection && exists;
    if (persistSelection) {
      _revision++;
      _legacy = SharedAppSettings(
        languageCode: _legacy.languageCode,
        appearance: publishSelection ? appearance : null,
      );
    }
    if (publishSelection && appearance != null) {
      _effective = SharedAppSettings(
        languageCode: _effective?.languageCode,
        appearance: appearance,
      );
    }
    owner.currentState = settings.copyWith(
      appAppearanceProfiles: all,
      selectedAppAppearanceProfileName: selected,
    );
    await Future.wait<void>([
      owner._persist('_saveAppearanceProfiles', (prefs) async {
        await prefs.setString(
          'appAppearanceProfiles',
          jsonEncode(custom.map((profile) => profile.toJson()).toList()),
        );
        if (persistSelection) {
          if (appearance == null || publishSelection) {
            await prefs.setString('selectedAppAppearanceProfileName', selected);
          } else {
            await prefs.remove('selectedAppAppearanceProfileName');
          }
        }
      }),
      if (publishSelection && appearance != null)
        _publish(SharedAppSettings(appearance: appearance)),
    ]);
  }

  String get appAppearanceFallback =>
      _effective?.appearance?.profileName ?? 'Europa';

  void clearLocalChoices() {
    _revision++;
    _legacy = const SharedAppSettings();
    _effective = null;
    _languagePreview = null;
    _languageSaved = false;
  }
}

extension SharedOciDeckPreferences on SettingsNotifier {
  Future<void> refreshSharedAppSettings() => _shared.refresh(this);

  String get sharedAppAppearanceFallback => _shared.appAppearanceFallback;

  void previewLanguageCode(String code) => _shared.previewLanguage(this, code);

  void discardLanguagePreview(String original) =>
      _shared.discardLanguagePreview(this, original);

  void saveLanguagePreview(String original) =>
      _shared.saveLanguagePreview(this, original);
}
