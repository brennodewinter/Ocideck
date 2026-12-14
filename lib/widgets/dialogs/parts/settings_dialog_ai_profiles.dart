part of '../settings_dialog.dart';

extension _SettingsAiProfiles on _SettingsDialogState {
  Future<void> _loadAiProfiles() async {
    if (!isDesktopNative) return;
    final store = ref.read(sharedAiProfileStoreProvider);
    final laya = ref.read(layaSettingsProvider.notifier);
    final secrets = ref.read(settingsProvider.notifier);
    final available = await store.available;
    final chatProfile = available ? await store.read(SharedAiRole.chat) : null;
    final decisionProfile = available
        ? await store.read(SharedAiRole.decision)
        : null;
    final layaSettings = await laya.current();
    final initial = _ai.original;
    final chatAllowed =
        chatProfile?.mayUseFrom(initial.sharedDestinationId) ?? false;
    final secret = initial.sharedProfile && chatAllowed && chatProfile != null
        ? await secrets.readAiApiKey(chatProfile.baseUrl)
        : null;
    if (!mounted) return;
    _rebuild(() {
      _ai.sharingAvailable = available;
      _ai.sharedChat = chatProfile;
      if (_ai.sharedProfile &&
          chatAllowed &&
          chatProfile != null &&
          chatProfile.mode != SharedAiMode.gateway &&
          _ai.baseUrl.text.isEmpty &&
          _ai.model.text.isEmpty) {
        _adoptChatProfile(chatProfile);
        _ai
          ..cloudConfirmed = initial.cloudConfirmed
          ..trusted = initial.trustedInternal;
        if (secret != null) _ai.apiKey.adopt(secret);
        _ai.original = _ai.settings;
      }
      _laya
        ..load(layaSettings, decisionProfile)
        ..available = available;
    });
  }

  void _useLocalAiServer(LocalAiServer server, String model) => _rebuild(() {
    if (server.backend == LocalAiBackend.ollaya) {
      _laya.address.text = server.baseUrl;
      _laya.model.text = model;
    } else {
      _ai.mode = AiBackendMode.local;
      _ai.baseUrl.text = server.baseUrl;
      _ai.model.text = model;
      _ai.models = server.models;
    }
  });

  List<Widget> _chatProfileControls(AppLocalizations l10n) {
    final remote = _ai.sharedChat;
    final compatible = remote == null || remote.mode != SharedAiMode.gateway;
    if (!_ai.sharingAvailable) return const [];
    return [
      SharedAiProfileToggle(
        label: l10n.d('Gedeeld AI-profiel'),
        linked: _ai.sharedProfile,
        summary: remote == null
            ? null
            : compatible
            ? '${remote.baseUrl} · ${remote.model}'
            : l10n.d('Niet beschikbaar'),
        onChanged: compatible || _ai.sharedProfile
            ? (value) => _rebuild(() {
                _ai.sharedProfile = value;
                if (value && remote != null) _adoptChatProfile(remote);
              })
            : null,
      ),
      if (_ai.sharedProfile && remote != null && compatible)
        TextButton(
          onPressed: () => _rebuild(() => _adoptChatProfile(remote)),
          child: Text(l10n.d('Overnemen')),
        ),
    ];
  }

  void _adoptChatProfile(SharedAiProfile profile) {
    final mode = AiBackendMode.values.byName(profile.mode.name);
    if (_ai.baseUrl.text != profile.baseUrl || _ai.mode != mode) {
      _ai.apiKey.clearForNewOrigin();
      _ai.trusted = false;
      _ai.cloudConfirmed = false;
    }
    _ai.mode = mode;
    _ai.baseUrl.text = profile.baseUrl;
    _ai.model.text = profile.model;
    _ai.models = const [];
  }

  Widget _decisionAiSettings(AppLocalizations l10n) {
    final remote = _laya.shared;
    return SharedAiBackendCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsSectionTitle(l10n.d('Lokale beslisbackend (Ollaya)')),
          SettingsTextField(_laya.address, l10n.d('Server-URL')),
          SettingsTextField(_laya.model, l10n.d('Modelnaam')),
          if (_laya.available)
            SharedAiProfileToggle(
              label: l10n.d('Gedeeld AI-profiel'),
              linked: _laya.linked,
              summary: remote == null
                  ? null
                  : '${remote.baseUrl} · ${remote.model}',
              onChanged: (value) => _rebuild(() {
                _laya.linked = value;
                if (value && remote != null) _laya.selectProfile(remote);
              }),
            ),
        ],
      ),
    );
  }

  bool get _hasAiProfileChanges => _laya.dirty || _ai.profileDirty;

  Future<void> _saveAiProfiles() async {
    final chat = _ai.settings;
    final laya = _laya.dirty ? _laya.settings.validated() : null;
    final store = ref.read(sharedAiProfileStoreProvider);
    if (_ai.profileDirty) {
      final profile = shareableChatProfile(chat);
      if (profile == null) {
        throw const SharedAiProfileException(SharedAiProfileFailure.invalid);
      }
      final previous = _ai.sharedChat;
      if (previous == null || !previous.sameSettings(profile)) {
        _ai.sharedChat = await store.save(
          profile,
          expectedRevision: previous?.revision ?? 0,
        );
      }
    }
    if (!mounted || laya == null) return;
    if (laya.sharedProfile) {
      final previous = _laya.shared;
      final profile = SharedAiProfile(
        role: SharedAiRole.decision,
        mode: SharedAiMode.local,
        baseUrl: laya.baseUrl,
        model: laya.model,
      );
      if (previous == null || !previous.sameSettings(profile)) {
        _laya.shared = await store.save(
          profile,
          expectedRevision: previous?.revision ?? 0,
        );
      }
    }
    if (!mounted) return;
    await ref.read(layaSettingsProvider.notifier).save(laya);
    _laya.original = laya;
  }
}
