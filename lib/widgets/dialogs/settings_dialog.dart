import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:ai_client/ai_client.dart';
import 'package:app_localizations/app_localizations.dart'
    show AppLanguageDropdown;
import 'package:app_settings/app_settings.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'settings/browser_storage_section.dart';
import 'settings/chrome_font_size_slider.dart';
import 'settings/privacy_profiles.dart';
import 'settings/privacy_own_identity_field.dart';
import 'settings/data_impact_log_section.dart';
import '../../models/deck.dart';
import '../../models/laya_settings.dart';
import '../../models/markdown_validation.dart';
import '../../models/marp_style.dart';
import '../../models/page_size.dart';
import '../../models/settings.dart';
import '../../models/slide.dart';
import '../../models/storage_connection.dart';
import '../../models/slide_quality.dart';
import '../../platform/platform_features.dart';
import '../../models/reference_standard.dart';
import '../../services/website_style/website_style_proposal.dart';
import '../../services/privacy/privacy_regions.dart';
import '../../services/reference_standards.dart';
import '../../services/ai_client_service.dart';
import '../../services/ai_security_gate.dart';
import '../../services/libreplan/libreplan_client.dart';
import '../../services/secret_store.dart';
import '../../services/diagnostics/diagnostics.dart';
import '../../services/disk_traces.dart';
import '../../services/update_check_service.dart';
import '../../models/asset_origin.dart';
import '../../services/file_service.dart';
import '../../services/style_logo_bytes.dart';
import '../../services/style_font_store.dart';
import '../../services/web_asset_store.dart';
import '../../services/git/outbox.dart';
import '../../services/recovery_service.dart';
import '../../utils/net_guard.dart';
import '../../utils/sanitize_svg.dart';
import 'certificate_trust_dialog.dart';
import '../../services/slide_quality_analyzer.dart';
import '../../state/deck_provider.dart';
import '../../state/laya_settings_provider.dart';
import '../../state/settings_provider.dart';
import '../../state/shared_ai_profiles.dart';
import '../../state/tabs_provider.dart';
import '../../state/consent_provider.dart';
import '../../state/info_safety_provider.dart';
import '../../state/module_registry.dart';
import '../../state/collaboration_provider.dart';
import '../../state/online_storage_provider.dart';
import '../../state/ociserve_provider.dart';
import '../../state/update_check_provider.dart';
import '../../state/integration_registry.dart';
import '../../theme/app_theme.dart';
import '../../theme/brand_logo.dart';
import '../../utils/error_snackbar.dart';
import '../../utils/log.dart';
import '../../utils/user_facing_error.dart';
import '../../utils/url_launcher_util.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/slide_quality_localization.dart';
import '../../models/privacy_disposition.dart';
import '../connection_status.dart';
import '../editors/advanced_section.dart';
import '../document_page_chrome.dart';
import '../language_flag.dart';
import '../privacy_statement_content.dart';
import '../reader/document_reader_screen.dart';
import '../reader/document_markdown_view.dart';
import '../reader/documentation_search_tab.dart';
import '../slides/image_zoom_dialog.dart';
import 'hex_color_dialog.dart';
import 'settings/ai_form.dart';
import 'settings/ai_local_backend_panel.dart';
import 'settings/laya_form.dart';
import 'settings/settings_section_title.dart';
import 'settings/settings_text_field.dart';
import 'settings/ai_integration_card.dart';
import 'settings/ai_module_card.dart';
import 'settings/card_titles.dart';
import 'settings/collaboration_module_card.dart';
import 'settings/integration_module_card.dart';
import 'settings/online_storage_module_card.dart';
import 'settings/integrations_panel.dart';
import 'settings/import_module_card.dart';
import 'settings/procesverbetering_module_card.dart';
import 'settings/asset_rights_module_card.dart';
import 'settings/video_calls_module_card.dart';
import 'settings/managementsysteem_module_card.dart';
import 'settings/elearning_module_card.dart';
import 'settings/forms_module_card.dart';
import 'settings/transcription_module_card.dart';
import 'settings/libreplan_integration_card.dart';
import 'settings/libreplan_module_card.dart';
import 'libreplan_import_dialog.dart';
import 'settings/appearance_legibility.dart';
import 'settings/git_form.dart';
import 'settings/git_panel.dart';
import 'settings/s3_form.dart';
import 'settings/s3_panel.dart';
import 'settings/webdav_form.dart';
import 'settings/webdav_panel.dart';
import 'settings/set_aside_findings.dart';
import 'settings/disabled_privacy_rules.dart';
import 'ociserve_org_themes.dart';
import 'website_style_dialog.dart';

part 'parts/settings_dialog_sections.dart';
part 'parts/settings_dialog_chrome.dart';
part 'parts/settings_dialog_general.dart';
part 'parts/settings_dialog_storage.dart';
part 'parts/settings_dialog_collaboration.dart';
part 'parts/settings_dialog_presentation.dart';
part 'parts/settings_dialog_style_builder.dart';
part 'parts/settings_dialog_document_fonts.dart';
part 'parts/settings_dialog_style_preview.dart';
part 'parts/settings_dialog_appearance.dart';
part 'parts/settings_dialog_colors.dart';
part 'parts/settings_dialog_logo.dart';
part 'parts/settings_dialog_bullet_marker.dart';
part 'parts/settings_dialog_table_style.dart';
part 'parts/settings_dialog_profile.dart';
part 'parts/settings_dialog_privacy.dart';
part 'parts/settings_dialog_security.dart';
part 'parts/settings_dialog_ai.dart';
part 'parts/settings_dialog_ai_profiles.dart';
part 'parts/settings_dialog_libreplan.dart';
part 'parts/settings_dialog_docs.dart';
part 'parts/settings_dialog_modules.dart';
part 'parts/settings_dialog_checklists.dart';
part 'parts/settings_dialog_about.dart';
part 'parts/settings_dialog_standards.dart';
part 'parts/settings_dialog_search.dart';
part 'parts/settings_dialog_search_index.dart';

class SettingsDialog extends ConsumerStatefulWidget {
  /// Het tabblad dat bij openen actief is.
  final SettingsSection initialSection;
  final bool openDocumentStyles;
  final ThemeProfile? initialStyleProfile;
  final ValueChanged<String>? onInitialStyleRenamed;

  /// Theme profile field to scroll to and briefly highlight on the Colours tab
  /// (e.g. `textColor`, `accentColor`). See [SlideQualityIssue.field].
  final String? highlightThemeField;

  const SettingsDialog({
    super.key,
    this.initialSection = SettingsSection.general,
    this.openDocumentStyles = false,
    this.initialStyleProfile,
    this.onInitialStyleRenamed,
    this.highlightThemeField,
  });

  static Future<void> show(
    BuildContext context, {
    SettingsSection initialSection = SettingsSection.general,
    bool openDocumentStyles = false,
    ThemeProfile? initialStyleProfile,
    ValueChanged<String>? onInitialStyleRenamed,
    String? highlightThemeField,
  }) async {
    final notifier = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(settingsProvider.notifier);
    await notifier.refreshSharedAppSettings();
    if (!context.mounted) return;
    return showDialog(
      context: context,
      builder: (_) => SettingsDialog(
        initialSection: initialSection,
        openDocumentStyles: openDocumentStyles,
        initialStyleProfile: initialStyleProfile,
        onInitialStyleRenamed: onInitialStyleRenamed,
        highlightThemeField: highlightThemeField,
      ),
    );
  }

  @override
  ConsumerState<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends ConsumerState<SettingsDialog> {
  /// Bewerkbare kopie van de bestandsverbindingen, in de volgorde die de
  /// gebruiker sleept; toegepast bij Opslaan (zoals de exportmap en het
  /// stijlprofiel), zodat Annuleren de wijzigingen verwerpt.
  ///
  /// Voor lokale mappen staat hier alles wat de verbinding is. Voor WebDAV en
  /// git staat hier alleen de identiteit (id, naam) — de invulvelden leven in
  /// [_webdavForms] en [_gitForms], omdat een TextEditingController niet in een
  /// onveranderlijk model past.
  late List<StorageConnection> _connections;

  /// Eén invulformulier per WebDAV-verbinding, op verbindings-id. Lui
  /// aangemaakt en pas bij [dispose] opgeruimd: een formulier weggooien zodra
  /// het paneel dichtklapt zou de half ingetypte server kwijtmaken.
  final Map<String, WebdavForm> _webdavForms = {};

  /// Idem voor git-verbindingen.
  final Map<String, GitForm> _gitForms = {};

  /// Idem voor S3-verbindingen.
  final Map<String, S3Form> _s3Forms = {};

  late String? _exportDirectory;
  late ThemeProfile _themeProfile;
  late AppAppearanceProfile _appearanceProfile;
  late String _originalAppearanceName;

  /// Werkkopie van de app-thema's. Landt pas bij Opslaan (#760).
  late List<AppAppearanceProfile> _appearanceProfiles;
  bool _appearanceSelectionExplicit = false;

  /// Startmappen. `null` = de eerste bibliotheek. Landt bij Opslaan (#2394).
  late String? _documentStartDirectory;
  late String? _presentationStartDirectory;

  late String _appearanceOpenName;
  late TextEditingController _appearanceName;

  /// The cockpit colour scheme currently being edited, plus its saved name as a
  /// stable identity for rename/save.
  late CockpitColorScheme _cockpitScheme;
  late String _originalCockpitName;
  late TextEditingController _cockpitName;
  late CockpitVisualStyle _cockpitVisualStyle;

  /// The saved name of the profile currently being edited. Used as a stable
  /// identity so renaming updates the existing profile instead of creating a
  /// duplicate.
  late String _originalName;
  String? _documentProfileName;
  late String _selectedApplicationProfileName;
  late TextEditingController _profileName;
  final _profileNameFocus = FocusNode();
  late TextEditingController _logoSize;
  late TextEditingController _footerText;
  late TextEditingController _closingSlideMarkdown;

  /// De AI-backend (optioneel, standaard uit): velden, modus en API-sleutel.
  final AiForm _ai = AiForm();
  final _laya = LayaForm();
  bool _savingAiProfile = false;

  /// LibrePlan-connector (optioneel, standaard uit): formulierstand.
  bool _libreplanEnabled = false;
  late final TextEditingController _libreplanBaseUrl;
  late final TextEditingController _libreplanUsername;
  final TextEditingController _libreplanPassword = TextEditingController();
  bool _libreplanTrustedInternal = false;
  bool? _libreplanTestOk;
  String? _libreplanTestMessage;
  bool _libreplanTesting = false;

  /// Whether the user changed the active profile in this session. Used to
  /// decide whether to apply the profile to the currently open presentation.
  bool _profileTouched = false;

  /// Werkkopie van de stijlprofielen. Aanmaken, verwijderen en importeren
  /// raken de opgeslagen lijst pas bij Opslaan; Annuleren gooit deze weg.
  late List<ThemeProfile> _styleProfiles;

  /// Werkkopie van de documentlay-out. Dezelfde reden als [_styleProfiles].
  late DocumentLayoutDraft _documentLayout;

  bool _stylePreviewShowsContent = true;
  bool _stylePreviewOnly = false;
  int _styleCockpitSearch = 0;
  _StyleSlidePreview _styleSlidePreview = _StyleSlidePreview.content;
  _StyleSurface _styleSurface = _StyleSurface.general;

  String? _highlightedThemeField;
  final _themeFieldKeys = <String, GlobalKey>{};

  /// Anchors for the settings search: every `_sectionTitle` registers a key
  /// under its own (translated) text, so a search hit can scroll its section
  /// into view and flash it. See parts/settings_dialog_search.dart.
  final _sectionKeys = <String, GlobalKey>{};
  String? _highlightedSection;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  /// Het tabblad dat de zijbalk op dit moment toont.
  late SettingsSection _selectedTab;

  /// De verbinding die op het tabblad Opslag is uitgeklapt, of `null` als alles
  /// dicht staat. Er staat er hooguit één open: de panelen zijn lang genoeg dat
  /// twee tegelijk de lijst onleesbaar maken.
  String? _expandedConnectionId;

  /// De taal bij het openen. Wijzigen toont eerst een tijdelijke voorvertoning.
  late final String _initialLanguageCode;
  bool _saved = false;

  static const _colorPresets = [
    '#FFFFFF',
    '#F8FAFC',
    '#111827',
    '#003399',
    '#FFCC00',
    '#1C2B47',
    '#2E7D64',
    '#2563EB',
    '#7C3AED',
    '#DC2626',
    '#F59E0B',
  ];

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _initialLanguageCode = settings.languageCode;
    _connections = List.of(settings.connections);
    for (final connection in _connections) {
      _adoptConnectionForm(connection);
      // De configuratie zoals hij bij het openen was. Wijzigt hij, dan slaat
      // een eerdere geslaagde test nergens meer op en vervalt hij.
      _configAtOpen[connection.id] = jsonEncode(connection.toJson()['config']);
    }
    _exportDirectory = settings.exportDirectory;
    _documentStartDirectory = settings.documentStartDirectory;
    _presentationStartDirectory = settings.presentationStartDirectory;
    // Profiel van de open presentatie (deckNotifierOrNull: documenttab = geen).
    final deckProfile = ref
        .read(tabsProvider)
        .current
        ?.deckNotifierOrNull
        ?.currentState
        .deck
        ?.themeProfile;
    _styleProfiles = [...settings.themeProfiles];
    _themeProfile = _resolveInitialStyleProfile(
      widget.initialStyleProfile ?? deckProfile,
      _profiles,
      settings.themeProfile,
    );
    _documentProfileName = widget.initialStyleProfile?.name;
    _selectedApplicationProfileName = settings.selectedThemeProfileName;
    _appearanceProfile = settings.appAppearanceProfile;
    _originalAppearanceName = _appearanceProfile.name;
    _appearanceName = TextEditingController(text: _appearanceProfile.name);
    _appearanceProfiles = [...settings.appAppearanceProfiles];
    _appearanceOpenName = _appearanceProfile.name;
    _cockpitScheme = settings.cockpitColorScheme;
    _originalCockpitName = _cockpitScheme.name;
    _cockpitName = TextEditingController(text: _cockpitScheme.name);
    _cockpitVisualStyle = settings.cockpitVisualStyle;
    _documentLayout = DocumentLayoutDraft.from(settings);
    _originalName = _themeProfile.name;
    _profileName = TextEditingController(text: _themeProfile.name);
    _logoSize = TextEditingController(text: _themeProfile.logoSize.toString());
    _footerText = TextEditingController(text: _themeProfile.footerText);
    _closingSlideMarkdown = TextEditingController(
      text: _themeProfile.closingSlideMarkdown,
    );
    _initAiFields(settings.aiSettings);
    unawaited(_loadAiProfiles());
    _initLibreplanFields(settings.libreplanSettings);
    _highlightedThemeField = widget.highlightThemeField;
    _selectedTab = widget.initialSection;
    if (widget.openDocumentStyles) _styleSurface = _StyleSurface.document;
    if (widget.highlightThemeField != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToThemeField(widget.highlightThemeField!);
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _profileName.dispose();
    _profileNameFocus.dispose();
    _logoSize.dispose();
    _footerText.dispose();
    _closingSlideMarkdown.dispose();
    _appearanceName.dispose();
    _cockpitName.dispose();
    for (final form in _gitForms.values) {
      form.dispose();
    }
    for (final form in _webdavForms.values) {
      form.dispose();
    }
    for (final form in _s3Forms.values) {
      form.dispose();
    }
    _ai.dispose();
    _laya.dispose();
    _libreplanBaseUrl.dispose();
    _libreplanUsername.dispose();
    _libreplanPassword.dispose();
    forgetStyleEditorMemoryPins();
    super.dispose();
  }

  /// Trigger a rebuild from the extension methods in the `parts/` files. They
  /// cannot call the `@protected` [setState] directly (it is only callable from
  /// instance members of a State subclass), so they route through this wrapper.
  void _rebuild(VoidCallback fn) => setState(fn);

  List<ThemeProfile> get _profiles => _availableStyleProfiles(_styleProfiles);

  /// Alle lokale verbindingen, in lijstvolgorde — het startpunt voor de
  /// mapkiezers hieronder.
  List<LocalConnection> get _localConnections => [
    for (final c in _connections)
      if (c is LocalConnection) c,
  ];

  /// Maak (of hergebruik) het invulformulier van een netwerkverbinding en vul
  /// het met de opgeslagen waarden. Het geheim komt asynchroon uit de keychain
  /// na, zodat de gebruiker ziet dát het er is en het niet opnieuw hoeft te
  /// typen.
  void _adoptConnectionForm(StorageConnection connection) {
    final notifier = ref.read(settingsProvider.notifier);
    switch (connection) {
      case LocalConnection():
        break;
      case WebdavConnection(:final server):
        final form = _webdavForms.putIfAbsent(connection.id, WebdavForm.new);
        form.adoptFrom(server);
        if (!server.isConfigured) return;
        notifier.readWebdavPassword(server.baseUrl, server.username).then((pw) {
          if (!mounted || pw == null) return;
          setState(() => form.password.adopt(pw));
        });
      case S3Connection(:final bucket):
        final form = _s3Forms.putIfAbsent(connection.id, S3Form.new);
        form.adoptFrom(bucket);
        if (!bucket.isConfigured) return;
        notifier.readS3SecretKey(bucket.endpoint, bucket.accessKeyId).then((
          key,
        ) {
          if (!mounted || key == null) return;
          setState(() => form.secret.adopt(key));
        });
      case GitConnection(:final repo):
        final form = _gitForms.putIfAbsent(connection.id, GitForm.new);
        form.adoptFrom(repo);
        if (!repo.isConfigured) return;
        notifier.readGitToken(repo.baseUrl, repo.owner).then((token) {
          if (!mounted ||
              token == null ||
              _gitForms[connection.id] != form ||
              form.config.origin != repo.origin ||
              form.provider != repo.provider ||
              form.config.owner != repo.owner ||
              form.token.field.text.isNotEmpty) {
            return;
          }
          setState(() => form.token.adopt(token));
        });
    }
  }

  /// De verbindingen zoals ze worden opgeslagen: de netwerkvelden uit hun
  /// formulier gelezen, namen getrimd, en een leeg gelaten naam vervangen door
  /// iets herkenbaars zodat elke rij een label houdt.
  /// Per verbinding de configuratie zoals hij bij het openen was, als JSON.
  /// Alleen om te kúnnen zien dát er iets veranderde — niet om terug te lezen.
  final Map<String, String> _configAtOpen = {};

  List<StorageConnection> _normalizedConnections() => [
    for (final c in _connections) _normalizeConnection(c),
  ];

  StorageConnection _normalizeConnection(StorageConnection c) {
    final verified = _verificationFor(c);
    final withValues = switch (c) {
      LocalConnection() => c,
      WebdavConnection() => c.copyWith(
        server: _webdavForms[c.id]?.server,
        verifiedAt: verified,
        clearVerified: verified == null,
      ),
      S3Connection() => c.copyWith(
        bucket: _s3Forms[c.id]?.config,
        verifiedAt: verified,
        clearVerified: verified == null,
      ),
      GitConnection() => c.copyWith(
        repo: _gitForms[c.id]?.config,
        verifiedAt: verified,
        clearVerified: verified == null,
      ),
    };
    final name = withValues.name.trim();
    if (name.isNotEmpty) return withValues;
    // Zonder naam valt de rij terug op iets wat de gebruiker herkent: de
    // mapnaam, de host of owner/repo.
    final fallback = switch (withValues) {
      LocalConnection(:final path) => path.isEmpty ? '' : p.basename(path),
      final other => other.fallbackLabel,
    };
    return switch (withValues) {
      LocalConnection() => withValues.copyWith(name: fallback),
      WebdavConnection() => withValues.copyWith(name: fallback),
      S3Connection() => withValues.copyWith(name: fallback),
      GitConnection() => withValues.copyWith(name: fallback),
    };
  }

  /// Wanneer deze verbinding voor het laatst antwoord gaf — na deze
  /// bewerkronde.
  ///
  /// Drie gevallen, in deze volgorde:
  ///  1. In dit venster geslaagd getest → nú. Dat is de verste waarneming.
  ///  2. De configuratie is gewijzigd → `null`. Een eerdere test ging over een
  ///     andere server; hem laten staan zou een groen vinkje opleveren voor
  ///     iets dat nooit is geprobeerd.
  ///  3. Verder ongewijzigd → wat er stond.
  ///
  /// Een *mislukte* test wist niets. Hij bewijst dat het nú niet gaat, niet dat
  /// het vorige week niet ging — en die eerdere waarneming is nog steeds het
  /// beste dat we hebben.
  DateTime? _verificationFor(StorageConnection c) {
    final testedOk = switch (c) {
      WebdavConnection() => _webdavForms[c.id]?.testOk,
      S3Connection() => _s3Forms[c.id]?.testOk,
      GitConnection() => _gitForms[c.id]?.testOk,
      LocalConnection() => null,
    };
    if (testedOk == true) return DateTime.now();
    final before = _configAtOpen[c.id];
    final now = jsonEncode(_configOf(c));
    if (before != null && before != now) return null;
    return c.verifiedAt;
  }

  /// De configuratie zoals hij nú in de formulieren staat, voor de
  /// vergelijking in [_verificationFor].
  Object? _configOf(StorageConnection c) => switch (c) {
    WebdavConnection() => _webdavForms[c.id]?.server.toJson(),
    S3Connection() => _s3Forms[c.id]?.config.toJson(),
    GitConnection() => _gitForms[c.id]?.config.toJson(),
    LocalConnection() => c.toJson()['config'],
  };

  /// Kies een map en voeg 'm als nieuwe lokale verbinding toe. De naam start op
  /// de mapnaam en is daarna in de rij te wijzigen. Een al toegevoegd pad wordt
  /// overgeslagen.
  Future<void> _addLocalConnection() async {
    final locals = _localConnections;
    final result = await _pickDirectoryGated(
      dialogTitle: context.l10n.d('Map kiezen'),
      initialDirectory: locals.isEmpty ? null : locals.last.path,
    );
    if (!mounted || result == null) return;
    if (locals.any((c) => c.path == result)) return;
    setState(() {
      _connections.add(
        LocalConnection(
          id: StorageConnection.newId(),
          name: p.basename(result),
          path: result,
        ),
      );
    });
  }

  /// Voeg een lege netwerkverbinding toe en klap hem meteen open — er valt
  /// niets te zien tot de gebruiker hem invult, dus dichtgeklapt toevoegen zou
  /// als een mislukking lezen.
  void _addNetworkConnection(StorageConnectionKind kind) {
    final id = StorageConnection.newId();
    final connection = switch (kind) {
      StorageConnectionKind.webdav => WebdavConnection(
        id: id,
        name: '',
        server: const WebdavServer(baseUrl: '', username: ''),
      ),
      StorageConnectionKind.s3 => S3Connection(
        id: id,
        name: '',
        bucket: const S3Bucket(endpoint: '', bucket: ''),
      ),
      StorageConnectionKind.git => GitConnection(
        id: id,
        name: '',
        repo: const GitRepoConfig(baseUrl: '', owner: '', repo: ''),
      ),
      StorageConnectionKind.local => throw ArgumentError(
        'lokale verbindingen lopen via _addLocalConnection',
      ),
    };
    _adoptConnectionForm(connection);
    setState(() {
      _connections.add(connection);
      _expandedConnectionId = id;
    });
  }

  /// Verbindingen waarvan de gebruiker heeft bevestigd dat hun wachtende,
  /// nog niet gepushte werk verloren mag gaan. Zie [_removeConnection].
  final Set<String> _discardPendingWorkFor = {};

  /// Verwijder een verbinding uit de bewerkkopie. Het formulier blijft staan:
  /// pas bij Opslaan telt de lijst, en tot dan mag Annuleren alles terugdraaien.
  ///
  /// Bij een git-verbinding wordt bij Opslaan ook de werkkopie op schijf
  /// gewist — de hele repo-inhoud mét historie. Wacht daar nog werk in dat
  /// nergens anders bestaat, dan is dat dataverlies, en dan hoort de gebruiker
  /// éérst te horen wát hij kwijtraakt.
  Future<void> _removeConnection(String id) async {
    final connection = _connections.where((c) => c.id == id).firstOrNull;
    if (connection is GitConnection) {
      final pending = await DiskTraces().pendingCommitsFor(
        connection.repo.storageSlug,
      );
      if (!mounted) return;
      if (pending.isNotEmpty) {
        final go = await _confirmDiscardPendingWork(connection, pending);
        if (!go || !mounted) return;
        _discardPendingWorkFor.add(id);
      }
    }
    setState(() {
      _connections.removeWhere((c) => c.id == id);
      if (_expandedConnectionId == id) _expandedConnectionId = null;
    });
  }

  /// Vraagt of het wachtende werk van [connection] weg mag, en noemt het bij
  /// naam: welk deck, op welke tak, met welke boodschap. Een aantal alleen zegt
  /// niets — de gebruiker moet kunnen herkennen of dít het werk is waar hij
  /// gisteren een uur aan zat.
  Future<bool> _confirmDiscardPendingWork(
    GitConnection connection,
    List<PendingCommit> pending,
  ) async {
    final l10n = context.l10n;
    final answer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.d('Er wacht nog werk dat niet verstuurd is')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.d(
                'Deze git-verbinding heeft wijzigingen die nog niet naar de server zijn gestuurd. Verwijder je de verbinding, dan gaat ook de werkkopie op dit apparaat weg — en bestaat dit werk nergens meer.',
              ),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final commit in pending)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '•  ${commit.deckDir}  ·  ${commit.branch}  ·  ${commit.message}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.d('Verbinding behouden')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.d('Toch verwijderen')),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  /// Hernoem een verbinding in de bewerkkopie.
  ///
  /// Bewust zonder setState: dit hangt aan de `onChanged` van het naamveld, en
  /// een rebuild tijdens het typen zet de cursor terug naar het begin. Er is
  /// ook niets te herbouwen — het veld toont zijn eigen invoer al.
  void _renameConnection(StorageConnection connection, String name) {
    _connections = [
      for (final c in _connections)
        if (c.id != connection.id)
          c
        else
          switch (c) {
            LocalConnection() => c.copyWith(name: name),
            WebdavConnection() => c.copyWith(name: name),
            S3Connection() => c.copyWith(name: name),
            GitConnection() => c.copyWith(name: name),
          },
    ];
  }

  Future<void> _pickExportDirectory() async {
    final locals = _localConnections;
    final result = await _pickDirectoryGated(
      dialogTitle: context.l10n.d('Map voor exports'),
      initialDirectory:
          _exportDirectory ?? (locals.isEmpty ? null : locals.first.path),
    );
    if (!mounted) return;
    if (result != null) setState(() => _exportDirectory = result);
  }

  /// Neem [profile] over als het profiel in bewerking. Eén plek voor de
  /// veldsynchronisatie die kiezen, aanmaken, importeren en verwijderen delen,
  /// en het setState-aanspreekpunt voor de profiel-extensie (zie
  /// parts/settings_dialog_profile.dart).
  void _adoptProfile(ThemeProfile profile, {bool applyToDeck = true}) {
    setState(() {
      _themeProfile = profile;
      _originalName = profile.name;
      _profileName.text = profile.name;
      _logoSize.text = profile.logoSize.toString();
      _footerText.text = profile.footerText;
      _closingSlideMarkdown.text = profile.closingSlideMarkdown;
      _profileTouched = applyToDeck;
    });
    rememberStyleEditorMemoryPins(profile);
  }

  /// Het profiel zoals het nú in de editor staat: [_themeProfile] plus de
  /// velden die nog in hun controller leven. Opslaan én exporteren gaan hier
  /// doorheen, zodat je exporteert wat je ziet.
  ThemeProfile _editedProfile() {
    final name = _profileName.text.trim();
    final size = int.tryParse(_logoSize.text)?.clamp(32, 480);
    return _themeProfile.copyWith(
      name: name.isEmpty ? 'Stijlprofiel' : name,
      logoSize: size,
      footerText: _footerText.text,
      closingSlideMarkdown: _closingSlideMarkdown.text,
    );
  }

  Future<void> _save() async {
    if (_saved || _savingAiProfile) return;
    if (_hasAiProfileChanges) {
      _savingAiProfile = true;
      try {
        await _saveAiProfiles();
      } on SharedAiProfileException catch (error) {
        if (mounted) {
          showErrorSnackBar(
            ScaffoldMessenger.of(context),
            context.l10n,
            error.reason == SharedAiProfileFailure.stale
                ? context.l10n.d('Instelling opslaan is mislukt.')
                : context.l10n.d('Instelling opslaan is mislukt.'),
          );
        }
        return;
      } on LayaSettingsException {
        if (mounted) {
          showErrorSnackBar(
            ScaffoldMessenger.of(context),
            context.l10n,
            context.l10n.d('Instelling opslaan is mislukt.'),
          );
        }
        return;
      } finally {
        _savingAiProfile = false;
      }
    }
    if (mounted) _commitSettings();
  }

  void _commitSettings() {
    _saved = true;
    final notifier = ref.read(settingsProvider.notifier);
    notifier.saveLanguagePreview(_initialLanguageCode);
    notifier.setConnections(
      _normalizedConnections(),
      discardPendingWorkFor: _discardPendingWorkFor,
    );
    notifier.setExportDirectory(_exportDirectory);
    notifier.setStartDirectory(document: true, path: _documentStartDirectory);
    notifier.setStartDirectory(
      document: false,
      path: _presentationStartDirectory,
    );
    final savedStyles = _saveStyleProfiles(notifier);
    _applyDocumentLayout(notifier, _documentLayout);
    _syncAppearanceEdits();
    notifier.setAppAppearanceProfiles(
      _appearanceProfiles,
      selectedName: _appearanceProfile.name,
      applySelection: _appearanceProfile.name != _appearanceOpenName,
      shareSelection: _appearanceSelectionExplicit,
    );
    if (_cockpitScheme.isBuiltIn) {
      notifier.selectCockpitColorScheme(_cockpitScheme.name);
    } else {
      final cockpitName = _cockpitName.text.trim();
      notifier.saveCockpitColorScheme(
        _cockpitScheme.copyWith(
          name: cockpitName.isEmpty ? 'Eigen schema' : cockpitName,
        ),
        previousName: _originalCockpitName,
      );
    }
    notifier.setCockpitVisualStyle(_cockpitVisualStyle);

    // De configuraties zijn hierboven als één lijst weggeschreven; hier blijven
    // alleen de geheimen over, die per verbinding hun eigen keychain-entry
    // hebben.
    for (final form in _gitForms.values) {
      form.saveSecret(notifier);
    }
    for (final form in _webdavForms.values) {
      form.saveSecret(notifier);
    }
    for (final form in _s3Forms.values) {
      form.saveSecret(notifier);
    }

    _ai.save(notifier);

    // LibrePlan-connector: bewaar de schakelaar en de volledige configuratie.
    final lp = ref.read(settingsProvider).libreplanSettings;
    notifier.setLibreplanSettings(
      LibreplanSettings(
        enabled: _libreplanEnabled,
        baseUrl: _libreplanBaseUrl.text.trim(),
        username: _libreplanUsername.text.trim(),
        trustedInternal: _libreplanTrustedInternal,
      ),
    );
    // Wachtwoord in de keychain (gekeyd op base URL + username).
    final lpKey =
        '${_libreplanBaseUrl.text.trim()}::${_libreplanUsername.text.trim()}';
    final lpPass = _libreplanPassword.text;
    if (lpPass.isNotEmpty) {
      notifier.setLibreplanPassword(lpKey, lpPass);
    } else if (lp.hasBackend) {
      notifier.deleteLibreplanPassword(lpKey);
    }

    unawaited(
      savedStyles.then((_) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        _notifyDocumentStyleRenamed();
        Navigator.pop(context);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final profiles = _profiles;
    final screen = MediaQuery.sizeOf(context);
    // Het venster groeit mee met de tekstschaal, want kop, voet en zijbalk doen
    // dat ook: op 200% liep de kolom 65 pixels buiten zijn eigen hoogte en
    // verdween de opslaanknop onder de rand. Begrensd op anderhalf keer en
    // altijd binnen het scherm — een dialoog die groter is dan het scherm
    // ruilt het ene probleem voor het andere.
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5);
    // Op een klein venster (web kent geen minimum vensterbreedte; desktop dwingt
    // 1000x650 af) krimpt de buitenmarge, zodat het dialoog het scherm niet uit
    // groeit. De comfort-ondergrens (640x560) geldt alleen zolang het scherm die
    // ook biedt: `math.min(..., beschikbaar)` maakt de beschikbare ruimte de
    // bovengrens. Een dialoog dat groter is dan het scherm ruilt afknijpen voor
    // overlopen — precies wat op smal web misging, waar de 640-vloer de zijbalk
    // en inhoud in een te krappe Row perste.
    final tight = screen.width < 720 || screen.height < 620;
    final dialogInset = tight
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 12)
        : const EdgeInsets.symmetric(horizontal: 40, vertical: 28);
    final availableWidth = screen.width - dialogInset.horizontal;
    final availableHeight = screen.height - dialogInset.vertical;
    final dialogWidth = _settingsDialogWidth(
      scale: scale,
      screenWidth: screen.width,
      availableWidth: availableWidth,
      styleBuilder: _selectedTab == SettingsSection.presentation,
    );
    final dialogHeight = math
        .min(
          math.max(560.0, math.min(760.0 * scale, screen.height * 0.86)),
          availableHeight,
        )
        .toDouble();
    // De zijbalk heeft een vaste breedte die met de tekstschaal meegroeit (zie
    // `_sidebarWidth`). Zodra het dialoog te smal wordt om die zijbalk én een
    // bruikbare inhoudskolom naast elkaar te dragen, klapt de navigatie naar een
    // keuzebalk bovenaan en krijgt de inhoud de volle breedte — anders knijpt de
    // zijbalk de tabbladen tot een strook waarin elke rij overloopt.
    final sidebarWidth = _sidebarWidth * scale.clamp(1.0, _sidebarMaxGrowth);

    // Eén ingang per tabblad, in de volgorde van de enum, zodat de IndexedStack
    // hieronder nooit uit de pas kan lopen met de zijbalk.
    final bodies = [
      for (final section in SettingsSection.values)
        _tabBody(switch (section) {
          SettingsSection.general => _generalTab(),
          SettingsSection.storage => _storageTab(),
          SettingsSection.collaboration => _collaborationTab(),
          SettingsSection.appearance => _appearanceTab(),
          SettingsSection.presentation => _presentationStyleTab(profiles),
          SettingsSection.privacy => _privacyTab(),
          SettingsSection.security => _securityTab(),
          SettingsSection.checklists => _checklistsTab(),
          SettingsSection.modules => _modulesTab(),
          SettingsSection.integrations => IntegrationsPanel(
            // AI en LibrePlan zijn koppelingen met een formulier dat bij
            // Opslaan wegschrijft; hun kaarten bouwt het venster daarom zelf.
            aiCard: AiIntegrationCard(
              form: _ai,
              onEnabledChanged: (v) => _rebuild(() {
                _ai.enabled = v;
                _ai.testOk = null;
                _ai.testMessage = null;
              }),
              config: _aiConfigSection(l10n),
              localBackends: isDesktopNative
                  ? AiLocalBackendPanel(onUse: _useLocalAiServer)
                  : null,
              localDecision: isDesktopNative ? _decisionAiSettings(l10n) : null,
            ),
            libreplanCard: LibreplanIntegrationCard(
              enabled: _libreplanEnabled,
              onEnabledChanged: (v) => _rebuild(() => _libreplanEnabled = v),
              config: [_libreplanForm(l10n)],
            ),
          ),
          SettingsSection.documentation => _documentationTab(),
          SettingsSection.about => _aboutTab(),
        }, scroll: section != SettingsSection.presentation),
    ];

    return PopScope(
      // Vangt élke manier van sluiten zonder opslaan: de knop, het kruisje,
      // Escape en een klik naast het venster.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _restoreLanguageIfDiscarded();
      },
      child: SettingsSectionAnchors(
        keys: _sectionKeys,
        highlighted: _highlightedSection,
        child: SharedSettingsDialogFrame(
          insetPadding: dialogInset,
          width: dialogWidth,
          height: dialogHeight,
          // De rail/smal-keuze op de wérkelijke breedte, niet op
          // MediaQuery: een Dialog knijpt zijn kind terug binnen het scherm,
          // dus de gevraagde `dialogWidth` kan boven de echte ruimte liggen
          // (en in widget-tests wijkt MediaQuery sowieso af van de
          // surface-grootte). De LayoutBuilder leest wat er echt beschikbaar
          // is, zodat de zijbalk precies dan inklapt wanneer hij niet past.
          child: LayoutBuilder(
            builder: (context, constraints) => _buildLayout(
              this,
              l10n,
              useRailLayout:
                  constraints.maxWidth >= sidebarWidth + _minContentWidth,
              // Material (not ColoredBox) so ListTiles inside the tab bodies
              // paint their ink/selected state onto this surface instead of a
              // hidden ancestor behind an opaque box.
              content: Material(
                key: const Key('settings-content'),
                color: theme.scaffoldBackgroundColor,
                child: Column(
                  children: [
                    _contentHeader(_selectedTab.label(l10n)),
                    Expanded(
                      // De zoekresultaten leggen zich óver de actieve tab; de
                      // IndexedStack blijft eronder staan zodat zijn GlobalKeys
                      // (de sectie-ankers) in de boom blijven en een treffer er
                      // meteen naartoe kan scrollen.
                      child: Stack(
                        children: [
                          IndexedStack(
                            index: _selectedTab.index,
                            sizing: StackFit.expand,
                            children: bodies,
                          ),
                          if (_searchQuery.isNotEmpty)
                            Positioned.fill(
                              child: _settingsSearchResults(l10n),
                            ),
                        ],
                      ),
                    ),
                    _footerBar(this, l10n),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  GlobalKey _themeFieldKey(String field) =>
      _themeFieldKeys.putIfAbsent(field, GlobalKey.new);

  void _scrollToThemeField(String field) {
    if (!mounted) return;
    setState(() {
      _highlightedThemeField = field;
      _stylePreviewOnly = false;
      _styleSurface = _styleSurfaceForField(field);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _highlightedThemeField != field) return;
      final ctx = _themeFieldKeys[field]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.25,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted && _highlightedThemeField == field) {
        setState(() => _highlightedThemeField = null);
      }
    });
  }

  Widget _themeColorAnchor(String field, Widget child) {
    final highlighted = _highlightedThemeField == field;
    final theme = Theme.of(context);
    final palette = AppPalette.of(theme);
    return KeyedSubtree(
      key: _themeFieldKey(field),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 2),
        padding: highlighted ? const EdgeInsets.all(8) : EdgeInsets.zero,
        decoration: highlighted
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.accentInk, width: 2),
                color: theme.colorScheme.secondary.withValues(alpha: 0.08),
              )
            : null,
        child: child,
      ),
    );
  }

  Widget _pathBox(String text, {bool muted = false}) {
    final theme = Theme.of(context);
    final palette = AppPalette.of(theme);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: _boxDecoration(context),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: muted ? palette.mutedText : theme.colorScheme.onSurface,
        ),
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

BoxDecoration _boxDecoration(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return BoxDecoration(
    border: Border.all(color: scheme.outlineVariant),
    borderRadius: BorderRadius.circular(6),
    color: scheme.surface,
  );
}
