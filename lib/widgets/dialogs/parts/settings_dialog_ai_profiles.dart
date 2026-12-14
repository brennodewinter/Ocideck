part of '../settings_dialog.dart';

class _SettingsAiProfiles {
  _SettingsAiProfiles(this.ref, this._rebuild);

  final WidgetRef ref;
  final void Function(VoidCallback) _rebuild;
  final chat = AiForm();
  final _laya = LayaForm();
  bool saving = false;

  bool get mounted => ref.context.mounted;

  void dispose() {
    chat.dispose();
    _laya.dispose();
  }

  AiIntegrationCard integrationCard(
    AppLocalizations l10n, {
    required bool active,
  }) => AiIntegrationCard(
    form: chat,
    onEnabledChanged: (value) => _rebuild(() {
      chat.enabled = value;
      chat.testOk = null;
      chat.testMessage = null;
    }),
    config: _aiConfigSection(l10n),
    localBackends: isDesktopNative
        ? AiLocalBackendPanel(
            active: active,
            currentModel: _currentLocalModel,
            onUse: _useLocalAiServer,
            onStopUsingDecision: () => _rebuild(() => _laya.enabled = false),
          )
        : null,
    localDecision: isDesktopNative ? _decisionAiSettings(l10n) : null,
  );

  Future<void> load() async {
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
    final initial = chat.original;
    final chatAllowed =
        chatProfile?.mayUseFrom(initial.sharedDestinationId) ?? false;
    final secret = initial.sharedProfile && chatAllowed && chatProfile != null
        ? await secrets.readAiApiKey(chatProfile.baseUrl)
        : null;
    if (!mounted) return;
    _rebuild(() {
      chat.sharingAvailable = available;
      chat.sharedChat = chatProfile;
      if (chat.sharedProfile &&
          chatAllowed &&
          chatProfile != null &&
          chatProfile.mode != SharedAiMode.gateway &&
          chat.baseUrl.text.isEmpty &&
          chat.model.text.isEmpty) {
        _adoptChatProfile(chatProfile);
        chat
          ..cloudConfirmed = initial.cloudConfirmed
          ..trusted = initial.trustedInternal;
        if (secret != null) chat.apiKey.adopt(secret);
        chat.original = chat.settings;
      }
      _laya
        ..load(layaSettings, decisionProfile)
        ..available = available;
    });
  }

  String? _currentLocalModel(LocalAiServer server) {
    if (server.backend == LocalAiBackend.ollaya) {
      return _laya.enabled && _laya.address.text.trim() == server.baseUrl
          ? _laya.model.text.trim()
          : null;
    }
    return chat.mode == AiBackendMode.local &&
            chat.baseUrl.text.trim() == server.baseUrl
        ? chat.model.text.trim()
        : null;
  }

  void _useLocalAiServer(LocalAiServer server, String model) => _rebuild(() {
    if (server.backend == LocalAiBackend.ollaya) {
      _laya.select(server.baseUrl, model);
    } else {
      chat.mode = AiBackendMode.local;
      chat.baseUrl.text = server.baseUrl;
      chat.model.text = model;
      chat.models = server.models;
    }
  });

  List<Widget> _chatProfileControls(AppLocalizations l10n) {
    final remote = chat.sharedChat;
    final compatible = remote == null || remote.mode != SharedAiMode.gateway;
    if (!chat.sharingAvailable) return const [];
    return [
      SharedAiProfileToggle(
        label: l10n.d('Gedeeld AI-profiel'),
        linked: chat.sharedProfile,
        summary: remote == null
            ? null
            : compatible
            ? '${remote.baseUrl} · ${remote.model}'
            : l10n.d('Niet beschikbaar'),
        onChanged: compatible || chat.sharedProfile
            ? (value) => _rebuild(() {
                chat.sharedProfile = value;
                if (value && remote != null) _adoptChatProfile(remote);
              })
            : null,
      ),
      if (chat.sharedProfile && remote != null && compatible)
        TextButton(
          onPressed: () => _rebuild(() => _adoptChatProfile(remote)),
          child: Text(l10n.d('Overnemen')),
        ),
    ];
  }

  void _adoptChatProfile(SharedAiProfile profile) {
    final mode = AiBackendMode.values.byName(profile.mode.name);
    if (chat.baseUrl.text != profile.baseUrl || chat.mode != mode) {
      chat.apiKey.clearForNewOrigin();
      chat.trusted = false;
      chat.cloudConfirmed = false;
    }
    chat.mode = mode;
    chat.baseUrl.text = profile.baseUrl;
    chat.model.text = profile.model;
    chat.models = const [];
  }

  Widget _decisionAiSettings(AppLocalizations l10n) {
    final remote = _laya.shared;
    return SharedAiBackendCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _laya.enabled,
            title: Text(l10n.d('Lokale beslisbackend (Ollaya)')),
            onChanged: (value) => _rebuild(() => _laya.enabled = value),
          ),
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

  bool get dirty => _laya.dirty || chat.profileDirty;

  Future<bool> save() async {
    saving = true;
    try {
      await _save();
      return true;
    } on SharedAiProfileException {
      return _showSaveFailure();
    } on LayaSettingsException {
      return _showSaveFailure();
    } finally {
      saving = false;
    }
  }

  bool _showSaveFailure() {
    final context = ref.context;
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        context.l10n,
        context.l10n.d('Instelling opslaan is mislukt.'),
      );
    }
    return false;
  }

  Future<void> _save() async {
    final chatSettings = chat.settings;
    final laya = _laya.dirty ? _laya.settings.validated() : null;
    final store = ref.read(sharedAiProfileStoreProvider);
    if (chat.profileDirty) {
      final profile = shareableChatProfile(chatSettings);
      if (profile == null) {
        throw const SharedAiProfileException(SharedAiProfileFailure.invalid);
      }
      final previous = chat.sharedChat;
      if (previous == null || !previous.sameSettings(profile)) {
        chat.sharedChat = await store.save(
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
    _laya.markSaved(laya);
  }
}
