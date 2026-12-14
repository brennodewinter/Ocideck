import 'dart:convert';

import 'package:ai_client/ai_client.dart';

/// A manually saved local Ollaya endpoint and its preferred decision model.
final class LayaSettings {
  const LayaSettings({
    required this.baseUrl,
    required this.model,
    this.sharedProfile = false,
    this.enabled = true,
    this.sharedRevision,
  });

  final String baseUrl;
  final String model;
  final bool sharedProfile;
  final bool enabled;
  final int? sharedRevision;

  /// Validates and trims the pair without contacting the server.
  LayaSettings validated() {
    final address = baseUrl.trim();
    final modelName = model.trim();
    if (!OllayaClient.isValidBaseUrl(address)) {
      throw const LayaSettingsException(LayaSettingsFailure.invalidAddress);
    }
    if (!OllayaClient.isValidModel(modelName)) {
      throw const LayaSettingsException(LayaSettingsFailure.invalidModel);
    }
    return LayaSettings(
      baseUrl: address,
      model: modelName,
      sharedProfile: sharedProfile,
      enabled: enabled,
      sharedRevision: sharedRevision,
    );
  }

  String encode() => jsonEncode({
    if (sharedProfile) 'sharedProfile': true,
    if (!sharedProfile) 'baseUrl': baseUrl,
    if (!sharedProfile) 'model': model,
    if (!enabled) 'enabled': false,
  });

  /// Decodes a stored pair, returning null for malformed preferences.
  static LayaSettings? tryDecode(Object? stored) {
    if (stored is! String) return null;
    try {
      final Object? decoded = jsonDecode(stored);
      if (decoded
          case final Map<String, Object?> values && {'sharedProfile': true}) {
        return LayaSettings(
          baseUrl: '',
          model: '',
          sharedProfile: true,
          enabled: values['enabled'] != false,
        );
      }
      if (decoded
          case final Map<String, Object?> values &&
              {'baseUrl': final String baseUrl, 'model': final String model}) {
        return LayaSettings(
          baseUrl: baseUrl,
          model: model,
          enabled: values['enabled'] != false,
        ).validated();
      }
    } on FormatException {
      return null;
    } on LayaSettingsException {
      return null;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is LayaSettings &&
      other.baseUrl == baseUrl &&
      other.model == model &&
      other.sharedProfile == sharedProfile &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(baseUrl, model, sharedProfile, enabled);
}

/// Why an explicit Laya preferences save failed.
enum LayaSettingsFailure { invalidAddress, invalidModel, persistence }

/// A save failure without the entered address, model or storage diagnostics.
final class LayaSettingsException implements Exception {
  const LayaSettingsException(this.failure);

  final LayaSettingsFailure failure;
}
