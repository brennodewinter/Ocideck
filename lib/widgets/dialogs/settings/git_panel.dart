// Het git-paneel van het instellingenvenster.
//
// Stond tot #631 als `extension _SettingsGit on _SettingsDialogState` in de
// gedeelde `part`-scope. Nu een gewone widget met dezelfde expliciete API als
// [S3Panel] en [WebdavPanel]; het is een ConsumerStatefulWidget omdat het de
// detectie van native git leest.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../utils/error_snackbar.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/git_settings.dart';
import '../../../services/git/git_connection_diagnosis.dart';
import '../../../services/git/git_forge.dart';
import '../../../services/git/git_forge_factory.dart';
import '../../../state/git_provider.dart';
import '../../../theme/app_theme.dart';
import '../../git_connection_feedback.dart';
import 'confirm_certificate.dart';
import 'git_form.dart';
import 'git_repository_picker.dart';
import 'settings_section_title.dart';
import 'settings_text_field.dart';

class GitPanel extends ConsumerStatefulWidget {
  /// Wat het paneel bewerkt. Eigendom van het venster, zodat een half ingevulde
  /// repo het dichtklappen van dit paneel overleeft.
  final GitForm form;

  final ConfirmCertificate confirmCertificate;

  /// Meldt dat er aan [form] iets veranderde: de regel achter de
  /// verbindingsnaam toont de uitslag van de verbindingstest en staat buiten
  /// dit paneel.
  final VoidCallback onChanged;

  const GitPanel({
    super.key,
    required this.form,
    required this.confirmCertificate,
    required this.onChanged,
  });

  @override
  ConsumerState<GitPanel> createState() => _GitPanelState();
}

class _GitPanelState extends ConsumerState<GitPanel> {
  GitForm get _form => widget.form;

  /// Uitstelklok voor de automatische hertest: een ingestelde verbinding
  /// wordt getest bij het openen én nadat de velden tot rust zijn gekomen —
  /// "niet getest" mocht een kreet zijn, geen permanente staat.
  Timer? _retestTimer;
  int _revision = 0;
  late (Uri?, GitProvider) _server;

  @override
  void initState() {
    super.initState();
    _server = (_form.config.origin, _form.provider);
    for (final field in [
      _form.url,
      _form.owner,
      _form.repo,
      _form.branch,
      _form.token.field,
    ]) {
      field.addListener(_scheduleRetest);
    }
    _scheduleRetest(invalidate: false);
  }

  @override
  void dispose() {
    _retestTimer?.cancel();
    for (final field in [
      _form.url,
      _form.owner,
      _form.repo,
      _form.branch,
      _form.token.field,
    ]) {
      field.removeListener(_scheduleRetest);
    }
    super.dispose();
  }

  /// Hertest 1,5 seconde na de laatste wijziging — kort genoeg om live te
  /// voelen, ruim genoeg om niet per aanslag te pingen. Alleen testen wat
  /// compleet genoeg is om tegen aan te schrijven.
  void _scheduleRetest({bool invalidate = true}) {
    final server = (_form.config.origin, _form.provider);
    if (server != _server) {
      _server = server;
      _form.pinnedCertSha256 = '';
      _form.token.clearForNewOrigin();
    }
    _revision++;
    if (invalidate) {
      _form
        ..clearTestResult()
        ..testing = false;
    }
    _retestTimer?.cancel();
    _retestTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && _form.config.isConfigured && !_form.testing) {
        _testConnection();
      }
    });
  }

  void _update(VoidCallback fn) {
    setState(fn);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionTitle(l10n.d('Git-repository')),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            l10n.d(
              'Open presentaties uit een git-repository. Elke opgeslagen versie blijft bewaard. Het token wordt versleuteld in de sleutelhanger bewaard, niet bij de overige instellingen.',
            ),
            style: TextStyle(fontSize: 11, color: AppTheme.slate400),
          ),
        ),
        if (ref.watch(gitUnattachedWorkProvider).asData?.value == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              l10n.d(
                'Er zijn nog lokale Git-gegevens die niet bij een huidige verbinding horen. Ze worden niet automatisch verstuurd. Bewaar een kopie en lees “Oude Git-concepten herstellen” in de handleiding voordat je appgegevens wist.',
              ),
              style: TextStyle(color: AppTheme.amber700),
            ),
          ),
        // De soort forge bepaalt welke adapter erachter komt: de REST-API's
        // verschillen te veel om te raden aan de URL.
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<GitProvider>(
            initialValue: _form.provider,
            decoration: InputDecoration(
              labelText: l10n.d('Soort forge'),
              prefixIcon: const Icon(Icons.hub_outlined, size: 18),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
            items: [
              DropdownMenuItem(
                value: GitProvider.gitea,
                child: Text(l10n.d('Forgejo of Gitea')),
              ),
              DropdownMenuItem(
                value: GitProvider.github,
                child: Text(l10n.d('GitHub')),
              ),
              DropdownMenuItem(
                value: GitProvider.gitlab,
                child: Text(l10n.d('GitLab')),
              ),
            ],
            onChanged: (v) {
              _update(() => _form.provider = v ?? GitProvider.gitea);
              _scheduleRetest();
            },
          ),
        ),
        SettingsTextField(
          _form.url,
          l10n.d('Server-URL'),
          hint: l10n.d('https://git.librekat.nl'),
          icon: Icons.dns_outlined,
        ),
        SettingsTextField(
          _form.owner,
          l10n.d('Eigenaar'),
          hint: l10n.d('librekat'),
          icon: Icons.person_outline,
        ),
        SettingsTextField(
          _form.repo,
          l10n.d('Repository'),
          hint: l10n.d('decks'),
          icon: Icons.folder_outlined,
        ),
        SettingsTextField(
          _form.branch,
          l10n.d('Branch (optioneel)'),
          hint: l10n.d('main'),
          icon: Icons.account_tree_outlined,
        ),
        SettingsSecretField(_form.token.field, l10n.d('Personal access token')),
        ListenableBuilder(
          listenable: Listenable.merge([_form.url, _form.token.field]),
          builder: (context, _) => OutlinedButton.icon(
            onPressed:
                _form.config.origin != null &&
                    _form.token.field.text.trim().isNotEmpty
                ? _chooseRepository
                : null,
            icon: const Icon(Icons.folder_open_outlined),
            label: Text(l10n.d('Repository kiezen…')),
          ),
        ),
        _tokenScopeHelp(l10n, _form.provider),
        CheckboxListTile(
          value: _form.trusted,
          onChanged: (v) {
            _update(() {
              _form.trusted = v ?? false;
              // De vlag bepaalt of de host überhaupt gebeld mag worden, dus een
              // eerdere uitslag zegt niets meer.
              _form.clearTestResult();
            });
            _scheduleRetest();
          },
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          title: Text(
            l10n.d('Vertrouwde interne server'),
            style: const TextStyle(fontSize: 13),
          ),
          subtitle: Text(
            l10n.d(
              'Nodig wanneer de forge op een privé- of thuisnetwerk draait. Zonder deze vlag weigert de beveiliging een privé-adres.',
            ),
            style: TextStyle(fontSize: 11, color: AppTheme.slate400),
          ),
        ),
        const SizedBox(height: 12),
        _testRow(l10n),
        _nativeGitStatus(l10n),
      ],
    );
  }

  /// Welke rechten het token nodig heeft — per forge anders, en de naam van de
  /// scope verschilt per forge. Proactief onder het tokenveld, niet pas nadat een
  /// verbindingstest faalt: je hoeft het niet eerst mis te hebben om te weten wat
  /// je moet aanvinken. Wijzigt mee met de gekozen soort forge.
  Widget _tokenScopeHelp(AppLocalizations l10n, GitProvider provider) {
    final text = switch (provider) {
      GitProvider.gitea => l10n.d(
        'Het token heeft lees- en schrijfrechten op de repository nodig. Gitea en Forgejo kennen geen server-side zoeken; OciDeck zoekt lokaal.',
      ),
      GitProvider.github => l10n.d(
        'Het token heeft de repo-scope nodig (of fijnmazig: Contents lezen en schrijven).',
      ),
      GitProvider.gitlab => l10n.d(
        'Het token heeft read_repository, write_repository en read_api nodig. Server-side zoeken vereist Advanced- of Exact Search.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 14, color: AppTheme.slate400),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11, color: AppTheme.slate400),
            ),
          ),
        ],
      ),
    );
  }

  /// De verbindingstest: de knop, de uitslag en wat de forge onderweg vertelde.
  Widget _testRow(AppLocalizations l10n) {
    final message = _form.testMessage;
    final (Color color, IconData icon) = _form.testWarning
        ? (AppTheme.amber700, Icons.warning_amber_outlined)
        : _form.testOk == true
        ? (AppTheme.tealFg, Icons.check_circle)
        : (AppTheme.danger600, Icons.error_outline);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ElevatedButton.icon(
          onPressed: _form.testing ? null : _testConnection,
          icon: _form.testing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.wifi_tethering, size: 16),
          label: Text(l10n.d('Verbinding testen')),
        ),
        if (_form.testCertRejected)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TextButton.icon(
              onPressed: _trustCertificate,
              icon: const Icon(Icons.verified_user_outlined, size: 16),
              label: Text(l10n.d('Certificaat bekijken')),
            ),
          ),
        if (_form.testOk != null && message != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: CopyableMessage(
                    message,
                    style: TextStyle(fontSize: 12, color: color),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _chooseRepository() async {
    final config = _form.config;
    final token = _form.token.field.text;
    final forge = createGitForge(config: config, token: token);
    if (forge is! GitForgeAccount) {
      forge.close();
      return;
    }
    final GitRepositoryChoice? choice;
    try {
      choice = await showDialog<GitRepositoryChoice>(
        context: context,
        builder: (_) => GitRepositoryPicker(forge: forge as GitForgeAccount),
      );
    } finally {
      forge.close();
    }
    final selected = choice;
    if (!mounted ||
        selected == null ||
        _form.config.origin != config.origin ||
        _form.provider != config.provider ||
        _form.token.field.text != token) {
      return;
    }
    final same = config.owner == selected.owner && config.repo == selected.name;
    _update(() {
      _form.owner.text = selected.owner;
      _form.repo.text = selected.name;
      if (!same || _form.branch.text.trim().isEmpty) {
        _form.branch.text = selected.defaultBranch ?? '';
      }
    });
    _retestTimer?.cancel();
    await _testConnection();
  }

  Future<void> _testConnection() async {
    final l10n = context.l10n;
    final config = _form.config;
    if (config.origin == null || config.host.isEmpty) {
      _update(() {
        _form.testOk = false;
        _form.testMessage = l10n.d('Ongeldige server-URL');
      });
      return;
    }
    final token = _form.token.field.text;
    final chosenBranch = _form.branch.text.trim();
    final revision = ++_revision;
    _update(() {
      _form.testing = true;
      _form.clearTestResult();
    });
    final result = await diagnoseGitConnection(
      config,
      token: token,
      branch: chosenBranch.isEmpty ? null : chosenBranch,
    );
    if (!mounted || revision != _revision) return;
    final probe = result.repository;
    _update(() {
      if (probe != null && chosenBranch.isEmpty) {
        _form.branch.text = probe.defaultBranch;
        _retestTimer?.cancel();
      }
      _form.testing = false;
      _form.testOk = result.reachable;
      _form.testWarning = result.reachable && result.warning;
      _form.testMessage = gitDiagnosisMessage(l10n, result);
      _form.testCertRejected = result.certificateRejected;
    });
  }

  /// Laat het certificaat zien en pin het als de gebruiker het vertrouwt.
  Future<void> _trustCertificate() async {
    final config = _form.config;
    final origin = config.origin;
    if (origin == null) return;
    final fingerprint = await widget.confirmCertificate(
      origin: origin,
      host: config.host,
      allowPrivate: config.trustedInternal,
    );
    if (fingerprint == null || !mounted) return;
    _update(() {
      _form.pinnedCertSha256 = fingerprint;
      _form.clearTestResult();
    });
    await _testConnection();
  }

  /// Meldt of er bruikbaar native `git` op deze machine staat. Het lezen van de
  /// provider is meteen de aanleiding om te detecteren (§8.4: nooit bij het
  /// opstarten, wél zodra de gebruiker de git-instellingen opent). Met native
  /// git wordt opslaan een echte lokale commit met historie; zonder valt alles
  /// terug op het REST-pad, dat op elk platform werkt.
  Widget _nativeGitStatus(AppLocalizations l10n) {
    final probe = ref.watch(nativeGitVersionProvider);
    final (IconData icon, Color color, String text) = probe.when(
      loading: () => (
        Icons.hourglass_empty,
        AppTheme.slate400,
        l10n.d('Native git: bezig met detecteren…'),
      ),
      error: (_, _) => (
        Icons.info_outline,
        AppTheme.slate400,
        l10n.d('Native git: niet gevonden — het REST-pad wordt gebruikt'),
      ),
      data: (version) => version == null
          ? (
              Icons.info_outline,
              AppTheme.slate400,
              l10n.d('Native git: niet gevonden — het REST-pad wordt gebruikt'),
            )
          : (
              Icons.check_circle_outline,
              AppTheme.accentFg,
              '${l10n.d('Native git gevonden:')} ${version.display} — '
                  '${l10n.d('echte offline-historie mogelijk')}',
            ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 11, color: color)),
          ),
        ],
      ),
    );
  }
}
