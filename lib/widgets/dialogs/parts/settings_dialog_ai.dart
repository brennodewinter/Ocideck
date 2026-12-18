part of '../settings_dialog.dart';

extension _SettingsAiFields on _SettingsAiProfiles {
  /// Initialiseer de AI-velden vanuit de opgeslagen [ai]-instellingen. Laadt de
  /// API-sleutel asynchroon uit de keychain (zelfde patroon als WebDAV).
  void initFields(AiSettings ai) {
    chat.adoptFrom(ai);
    // Verandert de bestemming, dan vervalt de bevestiging én de sleutel.
    //
    // `cloudConfirmed` is een kale bool die aan niets vastzat, terwijl het
    // doc-commentaar spreekt van een bevestiging "die de bestemming benoemt".
    // Wie provider A bevestigde en later alleen de URL naar B wijzigde, stuurde
    // bij het eerstvolgende voorstel tekst naar een bestemming die hij nooit
    // heeft goedgekeurd. En het sleutelveld hield intussen de sleutel van A
    // vast, dus die ging als `Authorization` mee naar B — óók al bij een
    // verbindingstest, en bij opslaan werd hij in de keychain naar B gekopieerd.
    final confirmedFor = ai.baseUrl.trim();
    chat.baseUrl.addListener(() {
      final changed = chat.baseUrl.text.trim() != confirmedFor;
      if (!changed ||
          (!chat.cloudConfirmed && chat.apiKey.field.text.isEmpty)) {
        return;
      }
      _rebuild(() {
        chat.cloudConfirmed = false;
        chat.apiKey.field.clear();
        chat.testOk = null;
        chat.testMessage = null;
      });
    });
    if (ai.baseUrl.trim().isEmpty) return;
    ref.read(settingsProvider.notifier).readAiApiKey(ai.baseUrl).then((key) {
      if (mounted &&
          key != null &&
          chat.baseUrl.text.trim() == confirmedFor &&
          chat.apiKey.field.text.isEmpty) {
        _rebuild(() => chat.apiKey.adopt(key));
      }
    });
  }

  List<Widget> _aiConfigSection(AppLocalizations l10n) {
    return [
      const SizedBox(height: 12),
      _aiModeDropdown(l10n),
      const SizedBox(height: 12),
      if (chat.mode != AiBackendMode.none) ..._aiBackendFields(l10n),
      ..._chatProfileControls(l10n),
    ];
  }

  Widget _aiModeDropdown(AppLocalizations l10n) {
    return DropdownButtonFormField<AiBackendMode>(
      initialValue: chat.mode,
      isDense: true,
      decoration: InputDecoration(
        isDense: true,
        labelText: l10n.d('AI-backend'),
        prefixIcon: const Icon(Icons.hub_outlined, size: 18),
      ),
      items: [
        DropdownMenuItem(
          value: AiBackendMode.none,
          child: Text(l10n.d('Geen'), style: const TextStyle(fontSize: 13)),
        ),
        DropdownMenuItem(
          value: AiBackendMode.local,
          child: Text(
            l10n.d('Lokaal (op dit apparaat)'),
            style: const TextStyle(fontSize: 13),
          ),
        ),
        DropdownMenuItem(
          value: AiBackendMode.selfHosted,
          child: Text(
            l10n.d('Zelf gehost (eigen server)'),
            style: const TextStyle(fontSize: 13),
          ),
        ),
        DropdownMenuItem(
          value: AiBackendMode.cloud,
          child: Text(
            l10n.d('Cloud (externe dienst)'),
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
      onChanged: (value) => _rebuild(() {
        chat.mode = value ?? AiBackendMode.none;
        if (chat.mode == AiBackendMode.local &&
            chat.baseUrl.text.trim().isEmpty) {
          chat.baseUrl.text = AiSettings.defaultLocalBaseUrl;
        }
        chat.testOk = null;
        chat.testMessage = null;
      }),
    );
  }

  List<Widget> _aiBackendFields(AppLocalizations l10n) {
    final isSelfHosted = chat.mode == AiBackendMode.selfHosted;
    final isCloud = chat.mode == AiBackendMode.cloud;
    return [
      SettingsTextField(
        chat.baseUrl,
        l10n.d('Server-URL'),
        hint: l10n.d('http://127.0.0.1:11434/v1'),
        icon: Icons.link,
      ),
      SettingsTextField(
        chat.model,
        l10n.d('Modelnaam'),
        hint: l10n.d('gemma3:4b'),
        icon: Icons.memory_outlined,
      ),
      if (chat.models.isNotEmpty)
        SharedAiModelPicker(
          key: ValueKey((chat.model.text, chat.models.length)),
          label: l10n.d('Kies een gevonden model'),
          selected: chat.model.text,
          models: chat.models,
          onChanged: (value) => _rebuild(() {
            if (value != null) chat.model.text = value;
          }),
        ),
      if (isSelfHosted || isCloud)
        SettingsSecretField(
          chat.apiKey.field,
          l10n.d('API-sleutel (optioneel)'),
        ),
      if (isSelfHosted) _aiTrustedSwitch(l10n),
      if (isCloud) ..._aiCloudConfirm(l10n),
      const SizedBox(height: 12),
      _aiTestRow(l10n),
    ];
  }

  Widget _aiTrustedSwitch(AppLocalizations l10n) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        l10n.d('Vertrouwde interne server'),
        style: const TextStyle(fontSize: 13),
      ),
      subtitle: Text(
        l10n.d(
          'Nodig wanneer de server op een privé- of thuisnetwerk (LAN) draait. Sta alleen verbindingen toe naar servers die je zelf vertrouwt.',
        ),
        style: TextStyle(fontSize: 11, color: AppTheme.slate400),
      ),
      value: chat.trusted,
      onChanged: (value) => _rebuild(() {
        chat.trusted = value;
        chat.testOk = null;
        chat.testMessage = null;
      }),
    );
  }

  List<Widget> _aiCloudConfirm(AppLocalizations l10n) {
    return [
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text(
          l10n.d(
            'Een clouddienst vereist eerst je privacytoestemming bij "Privacy en classificatie" en werkt niet in de webversie.',
          ),
          style: TextStyle(fontSize: 11, color: AppTheme.slate400),
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          l10n.d(
            'Ik begrijp dat gegevens naar deze externe dienst worden verstuurd',
          ),
          style: const TextStyle(fontSize: 13),
        ),
        value: chat.cloudConfirmed,
        onChanged: (value) => _rebuild(() {
          chat.cloudConfirmed = value;
          chat.testOk = null;
          chat.testMessage = null;
        }),
      ),
    ];
  }

  Widget _aiTestRow(AppLocalizations l10n) {
    final testMsg = chat.testMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: chat.testing ? null : _testAiConnection,
              icon: chat.testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering, size: 16),
              label: Text(l10n.d('Verbinding testen')),
            ),
            const SizedBox(width: 12),
            if (chat.testOk == true)
              Row(
                children: [
                  Icon(Icons.check_circle, color: AppTheme.tealFg, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    l10n.d('Verbinding gelukt'),
                    style: TextStyle(fontSize: 12, color: AppTheme.tealFg),
                  ),
                ],
              ),
          ],
        ),
        if (chat.testOk == false && testMsg != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppTheme.danger600,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: CopyableMessage(
                    testMsg,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.danger600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Text(
          l10n.d('Wijzigingen worden bewaard wanneer je op Opslaan klikt.'),
          style: TextStyle(fontSize: 11, color: AppTheme.slate400),
        ),
      ],
    );
  }

  Future<void> _testAiConnection() async {
    final l10n = ref.context.l10n;
    _rebuild(() {
      chat.testing = true;
      chat.testOk = null;
      chat.testMessage = null;
    });
    final client = AiClientService(
      settings: chat.settings,
      hasOutboundConsent: ref.read(consentProvider).hasAccepted,
      apiKey: chat.apiKey.field.text,
    );
    String? error;
    List<String> models = const [];
    try {
      models = await client.listModelNames();
    } on AiGateException catch (e) {
      error = e.reason == AiGateDenial.notConfigured
          ? l10n.d('Ongeldige server-URL')
          : l10n.d('Verbinding mislukt');
    } catch (e, st) {
      logError('SettingsDialog: AI-verbindingstest', e, st);
      error = l10n.d('Verbinding mislukt');
    }
    if (!mounted) return;
    _rebuild(() {
      chat.testing = false;
      if (chat.settings != client.settings) return;
      chat.models = models;
      chat.testOk = error == null;
      chat.testMessage = error;
    });
  }
}
