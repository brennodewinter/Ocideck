import 'package:ai_client/ai_client.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter/widgets.dart';

import '../../../models/laya_settings.dart';

/// The settings dialog's local decision profile draft.
class LayaForm {
  static const _defaults = LayaSettings(
    baseUrl: OllayaClient.defaultBaseUrl,
    model: OllayaClient.defaultModel,
    enabled: false,
  );

  final address = TextEditingController(text: _defaults.baseUrl);
  final model = TextEditingController(text: _defaults.model);
  bool linked = false;
  bool available = false;
  bool enabled = false;
  SharedAiProfile? shared;
  LayaSettings original = _defaults;

  bool get dirty => original != settings;

  void load(LayaSettings? local, SharedAiProfile? remote) {
    final editedWhileLoading = dirty;
    original = local ?? _defaults;
    shared = remote;
    if (editedWhileLoading) return;

    linked = original.sharedProfile;
    enabled = original.enabled;
    address.text = original.baseUrl;
    model.text = original.model;
  }

  LayaSettings get settings => LayaSettings(
    baseUrl: address.text.trim(),
    model: model.text.trim(),
    sharedProfile: linked,
    enabled: enabled,
  );

  void selectProfile(SharedAiProfile profile) =>
      select(profile.baseUrl, profile.model);

  void select(String endpoint, String modelName) {
    enabled = true;
    address.text = endpoint;
    model.text = modelName;
  }

  void markSaved(LayaSettings value) {
    original = value;
    enabled = value.enabled;
  }

  void dispose() {
    address.dispose();
    model.dispose();
  }
}
