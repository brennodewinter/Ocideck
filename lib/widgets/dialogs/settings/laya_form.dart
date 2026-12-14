import 'package:ai_client/ai_client.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter/widgets.dart';

import '../../../models/laya_settings.dart';

/// The settings dialog's local decision profile draft.
class LayaForm {
  final address = TextEditingController();
  final model = TextEditingController();
  bool linked = false;
  bool available = false;
  bool hasSelection = false;
  bool _savedSelection = false;
  SharedAiProfile? shared;
  LayaSettings? original;

  bool get dirty =>
      original != null &&
      (original != settings || hasSelection != _savedSelection);

  void load(LayaSettings? local, SharedAiProfile? remote) {
    original =
        local ??
        const LayaSettings(
          baseUrl: OllayaClient.defaultBaseUrl,
          model: OllayaClient.defaultModel,
        );
    shared = remote;
    hasSelection = _savedSelection = local != null;
    linked = local?.sharedProfile ?? false;
    address.text = local?.baseUrl ?? OllayaClient.defaultBaseUrl;
    model.text = local?.model ?? OllayaClient.defaultModel;
  }

  LayaSettings get settings => LayaSettings(
    baseUrl: address.text.trim(),
    model: model.text.trim(),
    sharedProfile: linked,
  );

  void selectProfile(SharedAiProfile profile) =>
      select(profile.baseUrl, profile.model);

  void select(String endpoint, String modelName) {
    hasSelection = true;
    address.text = endpoint;
    model.text = modelName;
  }

  void markSaved(LayaSettings value) {
    original = value;
    hasSelection = _savedSelection = true;
  }

  void dispose() {
    address.dispose();
    model.dispose();
  }
}
