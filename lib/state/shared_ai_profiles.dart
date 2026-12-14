import 'package:app_settings/app_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ai_settings.dart';
import '../services/ai_client_service.dart';
import 'consent_provider.dart';
import 'secret_store_provider.dart';
import 'settings_provider.dart';

final sharedAiProfileStoreProvider = Provider<SharedAiProfileStore>(
  (ref) => SharedAiProfileStore.platform(),
);

SharedAiProfile? shareableChatProfile(AiSettings settings) {
  final mode = SharedAiMode.values
      .where((mode) => mode.name == settings.mode.name)
      .firstOrNull;
  if (mode == null || mode == SharedAiMode.gateway) return null;
  final profile = SharedAiProfile(
    role: SharedAiRole.chat,
    mode: mode,
    baseUrl: settings.baseUrl,
    model: settings.model,
  );
  return profile.isValid ? profile : null;
}

Future<AiSettings> effectiveChatSettings(
  AiSettings local,
  SharedAiProfileStore Function() openStore,
) async {
  if (!local.sharedProfile) return local;
  final profile = await openStore().read(SharedAiRole.chat);
  if (profile == null ||
      profile.mode == SharedAiMode.gateway ||
      !profile.mayUseFrom(local.sharedDestinationId)) {
    return local.copyWith(enabled: false);
  }
  return local.copyWith(
    mode: AiBackendMode.values.byName(profile.mode.name),
    baseUrl: profile.baseUrl,
    model: profile.model,
  );
}

typedef ConfiguredAiClient = Future<AiClientService> Function();

/// Central runtime settings and credential lookup for generative AI actions.
final configuredAiClientProvider = Provider<ConfiguredAiClient>((ref) {
  return () async {
    final local = ref.read(settingsProvider).aiSettings;
    final outbound = ref.read(consentProvider).hasAccepted;
    final credentials = ref.read(secretStoreProvider);
    final settings = await effectiveChatSettings(
      local,
      () => ref.read(sharedAiProfileStoreProvider),
    );
    return AiClientService(
      settings: settings,
      hasOutboundConsent: outbound,
      apiKey: settings.enabled
          ? await credentials.readAiApiKey(settings.baseUrl)
          : null,
    );
  };
});
