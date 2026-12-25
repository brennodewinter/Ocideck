part of 'ociserve_provider.dart';

/// De versleutelde uitgaanswachtrij: voortgangsrapporten
/// (`playback_report_v1`) en auditgebeurtenissen (`lesson_opened_v1`) die
/// nog niet naar de server konden. De opslag is gedeeld per server.
/// Alleen het eigen account kan zijn rapporten zien en verzenden.
mixin _OciServeOutboxMethods on OciServeNotifierBase {
  Future<void> flushPendingReports() {
    final generation = _generation;
    final running = _flushInFlight;
    if (running != null && _flushGeneration == generation) return running;
    final future = _nonInteractive(_flushPendingReports);
    _flushInFlight = future;
    _flushGeneration = generation;
    return future.whenComplete(() {
      if (identical(_flushInFlight, future)) {
        _flushInFlight = null;
        _flushGeneration = null;
      }
    });
  }

  // De opslag en capaciteitsgrens gelden voor de hele server. Gebruik
  // voor de zichtbare telling dezelfde selectie als voor de verzending,
  // inclusief oudere voortgangsrapporten zonder soort en vóór de batchlimiet.
  Iterable<Map<String, Object?>> _reportsFor(
    List<Map<String, Object?>> pending,
    String accountId,
  ) => pending.where(
    (item) =>
        item['account_id'] == accountId &&
        (item['kind'] == null ||
            item['kind'] == 'playback_report_v1' ||
            item['kind'] == 'lesson_opened_v1'),
  );

  @override
  bool _ownsOutbox(String baseUrl, String accountId) =>
      ref.mounted &&
      state.authenticated &&
      state.settings.normalizedBaseUrl == baseUrl &&
      state.account!.id == accountId;

  Future<void> _flushPendingReports() async {
    if (!state.authenticated || (!_secrets.canStore && !_web.available)) return;
    final generation = _generation;
    final settings = state.settings;
    final baseUrl = settings.normalizedBaseUrl;
    final accountId = state.account!.id;
    bool current() =>
        generation == _generation && _ownsOutbox(baseUrl, accountId);
    final pending = await OciServeOutboxMutex.serialized(
      baseUrl,
      () => _readOutbox(baseUrl: baseUrl),
    );
    if (!_ownsOutbox(baseUrl, accountId)) return;
    final own = _reportsFor(pending, accountId);
    state = state.copyWith(pendingReports: own.length);
    if (own.isEmpty || !current()) return;
    final access = await _accessToken();
    if (!current()) return;
    final gateway = _gatewayFactory(settings);
    final currentAccount = await gateway.me(access);
    if (!current() || currentAccount.id != accountId) return;
    state = state.copyWith(account: currentAccount);
    final sent = <Map<String, Object?>>{};
    for (final item in own.take(5)) {
      if (!current()) return;
      final organizationId = item['organization_id'] as String? ?? '';
      if (!currentAccount.activeMemberships.any(
        (membership) => membership.organizationId == organizationId,
      )) {
        continue;
      }
      try {
        if (item['kind'] == 'lesson_opened_v1') {
          await gateway.markLessonOpened(
            accessToken: access,
            organizationId: organizationId,
            versionId: item['version_id'] as String? ?? '',
            lessonId: item['lesson_id'] as String? ?? '',
            idempotencyKey: item['key'] as String? ?? '',
          );
        } else {
          final snapshot = OciServePlaybackSnapshot.fromJson(
            Map<String, Object?>.from(item['snapshot']! as Map),
          );
          await gateway.reportPlayback(
            accessToken: access,
            organizationId: organizationId,
            snapshot: snapshot,
          );
        }
        sent.add(item);
      } catch (error, stack) {
        logError(
          'OciServe: voortgang synchroniseren',
          error.runtimeType,
          stack,
        );
      }
    }
    if (!current()) return;
    final sentEncoded = sent.map(jsonEncode).toSet();
    final remaining = await OciServeOutboxMutex.serialized(baseUrl, () async {
      final latest = await _readOutbox(baseUrl: baseUrl);
      final kept = latest
          .where((item) => !sentEncoded.contains(jsonEncode(item)))
          .toList();
      await _writeOutbox(kept, baseUrl: baseUrl);
      return kept;
    });
    if (!_ownsOutbox(baseUrl, accountId)) return;
    state = state.copyWith(
      pendingReports: _reportsFor(remaining, accountId).length,
    );
  }

  @override
  void _flushInBackground() {
    final generation = _generation;
    unawaited(
      flushPendingReports().catchError((Object error, StackTrace stack) {
        logError(
          'OciServe: voortgang op de achtergrond synchroniseren',
          error.runtimeType,
          stack,
        );
        if (generation == _generation) {
          state = state.copyWith(warningCode: 'sync_failed');
        }
      }),
    );
  }

  @override
  Future<void> _enqueue(
    String organizationId,
    OciServePlaybackSnapshot snapshot,
  ) => _enqueueRaw({
    'kind': 'playback_report_v1',
    'account_id': state.account!.id,
    'organization_id': organizationId,
    'snapshot': snapshot.toJson(),
  });

  /// De versleutelde wachtrij voor nog niet verstuurde gebeurtenissen. Draagt
  /// voortgangsrapporten (`playback_report_v1`) én de auditgebeurtenis
  /// "les geopend" (`lesson_opened_v1`) — beide gaan mee bij de volgende
  /// geslaagde flush.
  @override
  Future<void> _enqueueRaw(Map<String, Object?> item) {
    final baseUrl = state.settings.normalizedBaseUrl;
    final accountId = state.account!.id;
    return OciServeOutboxMutex.serialized(baseUrl, () async {
      final pending = await _readOutbox(baseUrl: baseUrl);
      if (pending.length >= 100) {
        if (_ownsOutbox(baseUrl, accountId)) {
          state = state.copyWith(warningCode: 'outbox_full');
        }
        throw const OciServeException('outbox_full');
      }
      pending.add(item);
      await _writeOutbox(pending, baseUrl: baseUrl);
      if (_ownsOutbox(baseUrl, accountId)) {
        state = state.copyWith(
          pendingReports: _reportsFor(pending, accountId).length,
        );
      }
    });
  }

  @override
  Future<List<Map<String, Object?>>> _readOutbox({String? baseUrl}) async {
    if (_web.available) {
      return _webOutbox.map((item) => Map<String, Object?>.from(item)).toList();
    }
    final raw = await _secrets.readOciServeOutbox(
      baseUrl ?? state.settings.normalizedBaseUrl,
    );
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.length > 100) {
        throw const OciServeException('outbox_invalid');
      }
      return decoded
          .map((item) => Map<String, Object?>.from(item as Map))
          .toList();
    } on OciServeException {
      rethrow;
    } catch (error, stack) {
      logError('OciServe: voortgangswachtrij lezen', error.runtimeType, stack);
      throw const OciServeException('outbox_invalid');
    }
  }

  Future<void> _writeOutbox(
    List<Map<String, Object?>> pending, {
    String? baseUrl,
  }) async {
    if (_web.available) {
      _webOutbox
        ..clear()
        ..addAll(pending.take(100));
      return;
    }
    final base = baseUrl ?? state.settings.normalizedBaseUrl;
    if (pending.isEmpty) {
      await _secrets.deleteOciServeOutbox(base);
    } else {
      await _secrets.writeOciServeOutbox(base, jsonEncode(pending));
    }
  }
}
