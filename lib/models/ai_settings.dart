/// Configuratie van de optionele AI-assistentie. Bewust géén API-sleutel: die
/// staat versleuteld in de keychain (zie `SecretStore`), gekeyd op [baseUrl].
/// Deze waarden mogen wél in het prefs-domein.
///
/// De backend is een OpenAI-compatibele `/v1/chat/completions`-server. Er zijn
/// drie tiers met oplopende privacy-impact — zie [AiBackendMode]. Standaard
/// staat alles uit ([enabled] = false, [mode] = [AiBackendMode.none]): er
/// vertrekt niets van dit apparaat tot de gebruiker een backend kiest én een
/// actie start.
library;

// De privacytier-enum staat sinds de extractie in AppFoundation
// `network_guard`; deze export houdt `AiBackendMode` bereikbaar voor
// bestaande importers van dit bestand.
export 'package:network_guard/network_guard.dart' show AiBackendMode;

import 'package:network_guard/network_guard.dart' show AiBackendMode;

/// Onveranderlijke instellingen voor de AI-backend. Round-trip via [toJson] /
/// [fromJson] naar het prefs-domein; [copyWith] voor UI-bewerkingen.
class AiSettings {
  /// Hoofdschakelaar. Staat standaard uit; features blijven verborgen tot dit
  /// aanstaat. Ook aan blijft [mode] standaard [AiBackendMode.none].
  final bool enabled;

  /// Gekozen backend-tier.
  final AiBackendMode mode;

  /// Basis-URL van de OpenAI-compatibele API, inclusief `/v1`, bv.
  /// `http://127.0.0.1:11434/v1`. Zonder trailing slash gebruikt.
  final String baseUrl;

  /// Modelnaam zoals de backend die kent, bv. `gemma3:4b`. Nooit hard-coded:
  /// de roster verschuift, dus de gebruiker vult in wat de endpoint aanbiedt.
  final String model;

  /// De gebruiker heeft bevestigd dat de zelf-gehoste server een vertrouwde
  /// interne (privé/LAN) host is; pas dán mag een privé-adres de SSRF-blokkade
  /// passeren. Spiegelt `WebdavServer.trustedInternal`.
  final bool trustedInternal;

  /// De gebruiker heeft, apart van de algemene outbound-toestemming, bevestigd
  /// dat gegevens naar deze specifieke externe clouddienst mogen. Alleen
  /// relevant voor [AiBackendMode.cloud].
  final bool cloudConfirmed;

  final bool sharedProfile;
  final String? sharedDestinationId;

  const AiSettings({
    this.enabled = false,
    this.mode = AiBackendMode.none,
    this.baseUrl = '',
    this.model = '',
    this.trustedInternal = false,
    this.cloudConfirmed = false,
    this.sharedProfile = false,
    this.sharedDestinationId,
  });

  /// Standaard-basis-URL voor de lokale tier (Ollama's OpenAI-compat laag).
  /// Alleen een suggestie in de UI; de gebruiker mag de poort aanpassen.
  static const String defaultLocalBaseUrl = 'http://127.0.0.1:11434/v1';

  /// Of er een bruikbare backend is ingevuld — **los van de schakelaar**.
  ///
  /// Het verschil met [isConfigured] doet ertoe sinds AI een module werd
  /// (#731). Wie een backend en een sleutel heeft ingesteld en daarna de module
  /// uitzet, moet die configuratie kunnen blijven zien en opruimen; anders
  /// maakt de schakelaar bestaand werk onbereikbaar. Dat is de vaste regel uit
  /// #648, en zij vraagt een toets die *niet* aan `enabled` hangt.
  bool get hasBackend =>
      sharedProfile ||
      (mode != AiBackendMode.none &&
          mode != AiBackendMode.gateway &&
          baseUrl.trim().isNotEmpty);

  /// Of er een bruikbare backend is gekozen én de module aan staat.
  bool get isConfigured => enabled && hasBackend;

  /// De host van [baseUrl], of leeg wanneer onparseerbaar.
  String get host => Uri.tryParse(baseUrl.trim())?.host ?? '';

  AiSettings copyWith({
    bool? enabled,
    AiBackendMode? mode,
    String? baseUrl,
    String? model,
    bool? trustedInternal,
    bool? cloudConfirmed,
    bool? sharedProfile,
    String? sharedDestinationId,
  }) {
    return AiSettings(
      enabled: enabled ?? this.enabled,
      mode: mode ?? this.mode,
      baseUrl: baseUrl ?? this.baseUrl,
      model: model ?? this.model,
      trustedInternal: trustedInternal ?? this.trustedInternal,
      cloudConfirmed: cloudConfirmed ?? this.cloudConfirmed,
      sharedProfile: sharedProfile ?? this.sharedProfile,
      sharedDestinationId: sharedDestinationId ?? this.sharedDestinationId,
    );
  }

  Map<String, Object?> toJson() => {
    'enabled': enabled,
    if (!sharedProfile) ...{
      'mode': mode.name,
      'baseUrl': baseUrl,
      'model': model,
    } else
      'sharedDestinationId': ?sharedDestinationId,
    'trustedInternal': trustedInternal,
    'cloudConfirmed': cloudConfirmed,
    if (sharedProfile) 'sharedProfile': true,
  };

  factory AiSettings.fromJson(Map<String, Object?> json) {
    return AiSettings(
      enabled: (json['enabled'] as bool?) ?? false,
      mode: _modeFromName(json['mode'] as String?),
      baseUrl: (json['baseUrl'] as String?) ?? '',
      model: (json['model'] as String?) ?? '',
      trustedInternal: (json['trustedInternal'] as bool?) ?? false,
      cloudConfirmed: (json['cloudConfirmed'] as bool?) ?? false,
      sharedProfile: json['sharedProfile'] == true,
      sharedDestinationId: json['sharedDestinationId'] as String?,
    );
  }

  static AiBackendMode _modeFromName(String? name) => switch (name) {
    'local' => AiBackendMode.local,
    'selfHosted' => AiBackendMode.selfHosted,
    'cloud' => AiBackendMode.cloud,
    _ => AiBackendMode.none,
  };

  @override
  bool operator ==(Object other) =>
      other is AiSettings &&
      other.enabled == enabled &&
      other.mode == mode &&
      other.baseUrl == baseUrl &&
      other.model == model &&
      other.trustedInternal == trustedInternal &&
      other.cloudConfirmed == cloudConfirmed &&
      other.sharedProfile == sharedProfile &&
      other.sharedDestinationId == sharedDestinationId;

  @override
  int get hashCode => Object.hash(
    enabled,
    mode,
    baseUrl,
    model,
    trustedInternal,
    cloudConfirmed,
    sharedProfile,
    sharedDestinationId,
  );
}
