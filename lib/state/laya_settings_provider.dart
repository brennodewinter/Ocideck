import 'package:app_settings/app_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import '../models/laya_settings.dart';
import '../utils/log.dart';
import 'shared_ai_profiles.dart';

const _prefix = 'flutter.';
const _layaSettingsKey = '${_prefix}layaSettings';

/// The saved local Laya preference, or null until the user saves one.
final layaSettingsProvider =
    AsyncNotifierProvider<LayaSettingsNotifier, LayaSettings?>(
      LayaSettingsNotifier.new,
    );

class LayaSettingsNotifier extends AsyncNotifier<LayaSettings?> {
  Future<void> _writeTail = Future<void>.value();

  // Use the registered platform store so a failed legacy SharedPreferences
  // write cannot leak its optimistic cache state into this provider.
  @override
  Future<LayaSettings?> build() async {
    try {
      final values = await SharedPreferencesStorePlatform.instance
          .getAllWithParameters(
            GetAllParameters(
              filter: PreferencesFilter(
                prefix: _prefix,
                allowList: const {_layaSettingsKey},
              ),
            ),
          );
      return LayaSettings.tryDecode(values[_layaSettingsKey]);
    } on Object catch (error) {
      logWarning('Laya preference could not be read', error.runtimeType);
      return null;
    }
  }

  /// Resolve the shared revision at each review entry point.
  Future<LayaSettings?> current() async {
    final store = ref.read(sharedAiProfileStoreProvider);
    final local = await future;
    if (local == null || !local.sharedProfile) return local;
    final profile = await store.read(SharedAiRole.decision);
    if (profile == null) return local;
    try {
      return LayaSettings(
        baseUrl: profile.baseUrl,
        model: profile.model,
        sharedProfile: true,
        sharedRevision: profile.revision,
        enabled: local.enabled,
      ).validated();
    } on LayaSettingsException {
      return local;
    }
  }

  Future<LayaSettings> saveFromReview(LayaSettings draft) async {
    var updated = draft.validated();
    if (draft.sharedProfile) {
      final store = ref.read(sharedAiProfileStoreProvider);
      try {
        final saved = await store.save(
          SharedAiProfile(
            role: SharedAiRole.decision,
            mode: SharedAiMode.local,
            baseUrl: updated.baseUrl,
            model: updated.model,
          ),
          expectedRevision: updated.sharedRevision ?? 0,
        );
        updated = LayaSettings(
          baseUrl: saved.baseUrl,
          model: saved.model,
          sharedProfile: true,
          sharedRevision: saved.revision,
          enabled: draft.enabled,
        );
      } on SharedAiProfileException {
        throw const LayaSettingsException(LayaSettingsFailure.persistence);
      }
    }
    await save(updated);
    return updated;
  }

  /// Replaces the saved pair only after the platform store accepts the write.
  Future<void> save(LayaSettings settings) async {
    final next = settings.validated();
    final task = _writeTail.then((_) => _persist(next));
    _writeTail = task.then<void>((_) {}, onError: (Object _) {});
    await task;
  }

  Future<void> _persist(LayaSettings settings) async {
    // Let the initial read finish before publishing the replacement.
    await future;
    final bool saved;
    try {
      saved = await SharedPreferencesStorePlatform.instance.setValue(
        'String',
        _layaSettingsKey,
        settings.encode(),
      );
    } on Object {
      throw const LayaSettingsException(LayaSettingsFailure.persistence);
    }
    if (!saved) {
      throw const LayaSettingsException(LayaSettingsFailure.persistence);
    }
    if (ref.mounted) state = AsyncData(settings);
  }
}
