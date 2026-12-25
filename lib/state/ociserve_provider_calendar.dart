part of 'ociserve_provider.dart';

const _calendarPrefix = 'ociserve_calendar_sub_expires_';
const _calendarV2 = '${_calendarPrefix}v2_';
final _calendarKey = RegExp(
  '^$_calendarV2'
  r'[a-f0-9]{64}$',
);

extension OciServeCalendarScope on OciServeState {
  /// Hetzelfde bereik voor de lokale voorkeur en het geopende scherm. Geen
  /// leesbare account-, server- of organisatienaam in de sleutel. JSON houdt
  /// de drie delen ook bij scheidingstekens in een ID ondubbelzinnig.
  String? calendarScope(String organizationId) {
    final id = account?.id;
    if (!authenticated ||
        !settings.isConfigured ||
        id == null ||
        id.trim().isEmpty ||
        organizationId.trim().isEmpty ||
        !memberships.any((m) => m.organizationId == organizationId)) {
      return null;
    }
    final scope = jsonEncode([settings.normalizedBaseUrl, id, organizationId]);
    return '$_calendarV2${sha256.convert(utf8.encode(scope))}';
  }
}

DateTime? _activeCalendarExpiry(Object? value) {
  if (value is! String || value.length > 32) return null;
  final date = DateTime.tryParse(value);
  // tryParse normaliseert ook onmogelijke datums. Accepteer uitsluitend de
  // canonieke UTC-tijd zoals OciDeck die zelf schrijft.
  if (date == null ||
      !date.isUtc ||
      date.toIso8601String() != value ||
      !date.isAfter(DateTime.now())) {
    return null;
  }
  return date;
}

/// De oude voorkeur per server en organisatie heeft geen aanwijsbare eigenaar.
/// Nooit migreren naar degene die toevallig als eerste inlogt.
Future<void> _cleanCalendarPrefs(
  SharedPreferences prefs, {
  bool reset = false,
}) async {
  try {
    for (final key in prefs.getKeys().where(
      (k) => k.startsWith(_calendarPrefix),
    )) {
      if (!reset &&
          _calendarKey.hasMatch(key) &&
          _activeCalendarExpiry(prefs.get(key)) != null) {
        continue;
      }
      if (!await prefs.remove(key)) {
        throw const OciServeException('cleanup_failed');
      }
    }
  } catch (error, stack) {
    if (reset) rethrow;
    logError('OciServe: agendadatums opruimen', error.runtimeType, stack);
  }
}

/// Het agenda-abonnement (#2427, #3755). De feed-URL blijft eenmalig. Alleen
/// de vervaldatum overleeft een herstart, nooit een token of een link.
mixin _OciServeCalendarMethods on OciServeNotifierBase {
  final _calendarChanges = <String, Object>{};

  Future<DateTime?> calendarSubscriptionExpiry(String organizationId) async {
    final key = state.calendarScope(organizationId);
    if (key == null) return null;
    final generation = _generation;
    final prefs = await SharedPreferences.getInstance();
    await _cleanCalendarPrefs(prefs);
    if (!ref.mounted ||
        generation != _generation ||
        state.calendarScope(organizationId) != key) {
      return null;
    }
    return _activeCalendarExpiry(prefs.get(key));
  }

  Future<({Uri feedUrl, DateTime expiresAt})> issueCalendarSubscription(
    String organizationId,
  ) async => (await _changeCalendar(organizationId, revoke: false))!;

  Future<void> revokeCalendarSubscription(String organizationId) async {
    await _changeCalendar(organizationId, revoke: true);
  }

  Future<({Uri feedUrl, DateTime expiresAt})?> _changeCalendar(
    String organizationId, {
    required bool revoke,
  }) async {
    _requireMembership(organizationId);
    final key = state.calendarScope(organizationId);
    if (key == null) throw const OciServeException('not_authenticated');
    final generation = _generation;
    final change = _calendarChanges[key] = Object();

    // Een latere rotatie of intrekking binnen dezelfde sessie gaat ook voor
    // een vertraagd antwoord. Controleer vóór elke bijwerking en teruggave.
    void checkCurrent() {
      if (!ref.mounted ||
          generation != _generation ||
          _calendarChanges[key] != change ||
          state.calendarScope(organizationId) != key) {
        throw const OciServeException('cancelled');
      }
    }

    try {
      final access = await _accessToken();
      checkCurrent();
      final gateway = _gatewayFactory(state.settings);
      ({Uri feedUrl, DateTime expiresAt})? result;
      if (revoke) {
        try {
          await gateway.revokeCalendarSubscription(
            accessToken: access,
            organizationId: organizationId,
          );
        } on OciServeException catch (e) {
          // Bij 404 bestaat de link al niet meer.
          if (e.statusCode != 404) rethrow;
        }
      } else {
        result = await gateway.issueCalendarSubscription(
          accessToken: access,
          organizationId: organizationId,
          idempotencyKey: _uuid.v4(),
        );
      }
      checkCurrent();
      final prefs = await SharedPreferences.getInstance();
      checkCurrent();
      if (result == null || !result.expiresAt.isAfter(DateTime.now())) {
        await prefs.remove(key);
        if (result != null) throw const OciServeException('invalid_response');
      } else {
        await prefs.setString(key, result.expiresAt.toUtc().toIso8601String());
      }
      checkCurrent();
      return result;
    } finally {
      if (_calendarChanges[key] == change) _calendarChanges.remove(key);
    }
  }
}
