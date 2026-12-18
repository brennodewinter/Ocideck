// Part of the app_shell library — see app_shell.dart.
// The "more" (…) popup-menu builder, split out of app_shell_main_layout.dart to
// keep that file under the size ratchet. An extension on _MainLayoutState in the
// same library: it reaches `ref`, `shellMenuItem` and the providers verbatim.
//
// Volgorde is bewust: het menu loopt van "waar haal ik een deck vandaan" via
// "waar zet ik het neer" naar "wat doe ik erin", en sluit af met afronden en
// instellingen. Elk blok staat tussen scheidingslijnen zodat de gebruiker niet
// hoeft te zoeken welk item bij welke handeling hoort.
part of 'app_shell.dart';

/// Converteer de open presentatie naar een NIEUW, plat document (kopie) in een
/// nieuw tabblad (DOCUMENT_MODE.md §11.3). Toont eerst de drop-lijst — dia-
/// structuur, `_class`, thema en het zegel reizen niet mee — met de
/// geruststelling dat het origineel ongemoeid blijft. Pas bij bevestigen
/// ontstaat het nieuwe tabblad.
///
/// Top-level en niet op de State: leest alles via parameters, en de klasse zit
/// tegen haar plafond ([classSizeBaseline]).
Future<void> convertDeckToDocument(BuildContext context, WidgetRef ref) async {
  final deckState = ref.read(deckProvider);
  final deck = deckState.deck;
  if (deck == null) return;
  final confirmed = await ConvertToDocumentDialog.show(context);
  if (confirmed != true || !context.mounted) return;
  // Zero-loss op tekst: de dia-lichamen worden aaneengeregen tot één vloeiend
  // document. Het zegel reist niet mee — een geconverteerd bestand is nieuw.
  // De projectmap reist wél mee, zodat afbeeldingsverwijzingen blijven
  // werken (#1646).
  final source = DocumentDeckBridge.deckToDocumentMarkdown(deck);
  ref
      .read(tabsProvider.notifier)
      .newDocumentFromMarkdown(
        source,
        projectPath: deck.projectPath,
        // Dezelfde herkenbare naam als bij een import: het deck waar de kopie
        // uit komt, anders zijn titel (#2468).
        suggestedName: deckState.filePath != null
            ? stemOfFileName(deckState.filePath!)
            : (deck.title.isNotEmpty ? deck.title : null),
      );
}

/// Open de volledige deck-preview. Top-level en niet op de State: leest alles
/// via parameters, en de klasse zit tegen haar plafond ([classSizeBaseline]).
void openFullDeckPreview(BuildContext context, WidgetRef ref) {
  final deck = ref.read(deckProvider).deck!;
  final container = ProviderScope.containerOf(context);
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => UncontrolledProviderScope(
        container: container,
        child: FullDeckPreview(
          deck: deck,
          themeProfile: deck.themeProfile,
          editable: true,
        ),
      ),
    ),
  );
}

/// Eén rij in het …-menu: icoon + label, gedeeld door alle menu-onderdelen.
PopupMenuItem<String> shellMenuItem(String value, IconData icon, String label) {
  return PopupMenuItem<String>(
    value: value,
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.slate600),
        const SizedBox(width: 10),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}

/// Waar "Exporteren…" heen kan: een documentformaat via de bestaande
/// exportdialoog, of het `.ocideck`-pakket via zijn eigen pakket-route (met
/// de encryptie- en classificatiepoort die daarbij hoort). `format == null`
/// onderscheidt het pakket van de documentformaten zonder een tweede enum.
enum ExportTarget {
  pdf(ExportFormat.pdf),
  pptx(ExportFormat.pptx),
  odp(ExportFormat.odp),
  html(ExportFormat.html),
  latex(ExportFormat.latex),
  package(null);

  const ExportTarget(this.format);
  final ExportFormat? format;
}

/// De zes antwoorden van de formaatkeuze achter "Exporteren…". De document-
/// formaten dragen dezelfde benaming als de knoppen in het exportdialoog —
/// één woordenschat, nergens anders. Het pakket benoemt zijn extensie, zodat
/// het verschil met documentexport in de lijst zelf al leesbaar is.
List<PickerOption<ExportTarget>> exportTargetOptions(AppLocalizations l10n) => [
  (
    value: ExportTarget.pdf,
    icon: Icons.picture_as_pdf_outlined,
    label: l10n.t('exportAsPdf'),
  ),
  (
    value: ExportTarget.pptx,
    icon: Icons.slideshow_outlined,
    label: l10n.t('exportAsPptx'),
  ),
  (
    value: ExportTarget.odp,
    icon: Icons.slideshow_outlined,
    label: l10n.t('exportAsOdp'),
  ),
  (
    value: ExportTarget.html,
    icon: Icons.public_outlined,
    label: l10n.t('exportAsHtml'),
  ),
  (
    value: ExportTarget.latex,
    icon: Icons.science_outlined,
    label: l10n.t('exportAsLatex'),
  ),
  (
    value: ExportTarget.package,
    icon: Icons.inventory_2_outlined,
    label: l10n.d('OciDeck-pakket (.ocideck)'),
  ),
];

/// De bronnen van de bronkiezer achter "Importeren…": altijd pakket en URL,
/// plus de module-afhankelijke bronnen — presentatie-import achter de
/// Importeren-module, OpenKAT achter zijn eigen integratiepoort.
///
/// De terugkeerwaarde is de menusleutel die vroeger direct in het menu stond:
/// dezelfde dispatch behandelt hem, zodat er van elke afhandeling maar één
/// exemplaar bestaat.
List<PickerOption<String>> importSourceOptions(
  WidgetRef ref,
  AppLocalizations l10n,
) => [
  (
    value: 'import_package',
    icon: Icons.unarchive_outlined,
    label: l10n.t('importPackage'),
  ),
  (value: 'import_url', icon: Icons.link, label: l10n.t('importUrl')),
  // Geen "import" in de naam: er wordt geen bestand vertaald — de tekst ís
  // de Markdown en opent onveranderd via de gewone open-poort (#2825).
  (
    value: 'paste_markdown',
    icon: Icons.content_paste_outlined,
    label: l10n.d('Plak Markdown…'),
  ),
  // Presentatie-import (PowerPoint/Keynote/Impress): werkt op bytes, dus ook
  // op web — zelfde reveal-poort als het tabblad Integraties.
  if (ref.read(importModuleRevealProvider))
    (
      value: 'import_presentation',
      icon: Icons.slideshow_outlined,
      label: presentationImportLabel(l10n),
    ),
  // Bestandstranscriptie (audio/video → transcriptdocument): achter de
  // Transcriptie-module — zichtbaar zodra die aan staat, onzichtbaar als
  // hij uit is (#2515).
  if (ref.read(transcriptionRevealProvider))
    (
      value: 'transcribe_file',
      icon: Icons.graphic_eq_outlined,
      label: transcribeFileLabel(l10n),
    ),
  if (ref.read(deckProvider).deck case final deck?
      when findDeckYoutubeReferences(deck.slides).isNotEmpty)
    (
      value: 'transcribe_youtube',
      icon: Icons.video_library_outlined,
      label: l10n.d('YouTube-video transcriberen…'),
    ),
  if (ref.read(transcriptionRevealProvider) && microphoneRecordingOffered)
    (
      value: 'record_mic',
      icon: Icons.mic_none_outlined,
      label: recordMicrophoneLabel(l10n),
    ),
  if (ref.read(transcriptionRevealProvider) && systemRecordingOffered(ref))
    (
      value: 'record_system',
      icon: Icons.volume_up_outlined,
      label: recordSystemLabel(l10n),
    ),
  if (ref.read(transcriptionRevealProvider) && combinationRecordingOffered(ref))
    (
      value: 'record_combination',
      icon: Icons.graphic_eq,
      label: recordCombinationLabel(l10n),
    ),
  // Beheren van gevolgde podcastfeeds (#2931): pas zichtbaar als er iets
  // te beheren valt — een leeg beheervenster is ruis.
  if (ref.read(feedStoreProvider).isNotEmpty)
    (
      value: 'podcast_feeds',
      icon: Icons.podcasts_outlined,
      label: l10n.d('Podcastfeeds…'),
    ),
  ...openKatImportChoices(ref, l10n),
];

String presentationActionTooltip(Deck deck, AppLocalizations l10n) =>
    deck.presentationTiming.isIgnite
    ? l10n.d('Ignite presenteren')
    : deck.presentationTiming.isPechaKucha
    ? l10n.d('PechaKucha presenteren')
    : l10n.t('presentFullscreen');

List<PopupMenuEntry<String>> timedRehearsalMenuItems(
  Deck? deck,
  AppLocalizations l10n,
) => deck?.presentationTiming.isTimedPreset == true
    ? [
        shellMenuItem(
          'rehearse_timed_presentation',
          Icons.timer_outlined,
          deck!.presentationTiming.isIgnite
              ? l10n.d('Ignite oefenen')
              : l10n.d('PechaKucha oefenen'),
        ),
      ]
    : const [];

bool hasRemoteConnections(WidgetRef ref) => _remoteConnections(ref).isNotEmpty;

extension _MainLayoutMenu on _MainLayoutState {
  /// De git-blokken van het menu.
  ///
  /// Eigen methode omdat dit één samenhangend verhaal is: wat er te zien is
  /// hangt van twee dingen tegelijk af — of er überhaupt een repository is
  /// ingesteld, en of het geopende deck uit git komt. Die twee door de rest van
  /// het menu heen vlechten leest slechter dan ze bij elkaar te zetten.
  ///
  /// De git-blokken hebben pas betekenis als er een repository is ingesteld.
  /// Zonder verbinding kan geen van deze handelingen slagen, dus tonen we ze
  /// niet: een item dat altijd op dezelfde snackbar uitkomt is geen menu-item
  /// maar ruis (zelfde lijn als de informatieveiligheidsmodule: weglaten, niet
  /// grijs maken).
  ///
  /// Bewust buiten de supportsNetworkDeckSources-poort: die staat op web uit
  /// omdat de WebDAV-client dart:io-pinning nodig heeft. Git praat https+JSON
  /// dat de browser-sandbox al inperkt, dus dit werkt daar wél (§4.4).
  List<PopupMenuEntry<String>> _gitMenuItems(AppLocalizations l10n) {
    final hasGitRepo = ref.read(gitConnectionsProvider).isNotEmpty;
    if (!hasGitRepo) return const [];
    final gitOrigin = ref.read(tabsProvider).current?.gitOrigin;
    // Echte historie bestaat alleen op het native plane (§8.1): alleen als er
    // van dít deck een lokale clone is.
    final hasLocalClone =
        gitOrigin != null &&
        ref
                .read(nativeGitMirrorProvider(gitOrigin.connectionId))
                .asData
                ?.value !=
            null;

    return [
      const PopupMenuDivider(),
      // Openen en opslaan staan hier niet meer: die lopen via de gedeelde
      // "Openen uit…" en "Opslaan naar…" hierboven, samen met WebDAV en S3.
      // Wat hier overblijft is wat git écht toevoegt en geen andere opslag kan.
      shellMenuItem('sync_git', Icons.sync, l10n.d('Nu synchroniseren')),
      shellMenuItem(
        'search_git',
        Icons.manage_search,
        l10n.d('Zoeken in alle decks…'),
      ),
      shellMenuItem(
        'assets_git',
        Icons.photo_library_outlined,
        l10n.d('Afbeeldingen in de repository…'),
      ),
      if (ref.watch(assetRightsModuleEnabledProvider))
        shellMenuItem(
          'rights_git',
          Icons.copyright_outlined,
          l10n.d('Afbeeldingsrechten controleren…'),
        ),
      if (hasLocalClone)
        shellMenuItem(
          'history_git',
          Icons.history,
          l10n.d('Git-geschiedenis…'),
        ),
      // Versies (release-tags) werken op elk plane, ook op web: het is een
      // forge-listing. Verschijnt zodra dit deck uit git is geopend.
      if (gitOrigin != null)
        shellMenuItem('versions_git', Icons.label_outline, l10n.d('Versies…')),
      // Uitbrengen ter review + concept mergen kunnen pas als er een
      // concept-ronde loopt: het tabblad staat dan op een werkbranch, niet op
      // de standaardbranch (D3). De standaardbranch van de repo waar dít deck
      // vandaan komt, niet die van de bovenste verbinding — met twee repo's
      // zijn dat verschillende.
      if (gitOrigin != null &&
          gitOrigin.branch != gitOrigin.config.defaultBranch) ...[
        shellMenuItem(
          'review_git',
          Icons.rate_review_outlined,
          l10n.d('Uitbrengen ter review…'),
        ),
        shellMenuItem(
          'merge_git',
          Icons.merge_outlined,
          l10n.d('Concept mergen…'),
        ),
      ],
      // Een versie vastleggen (release-tag op main) kan voor elk uit-git-
      // geopend deck; bedoeld ná het mergen.
      if (gitOrigin != null)
        shellMenuItem(
          'tag_git',
          Icons.bookmark_add_outlined,
          l10n.d('Versie vastleggen…'),
        ),
    ];
  }

  /// De tweede stap achter "Exporteren…" — tevens de centrale export-ingang
  /// van statusbalk, menubalk en opdrachtenpalet, zodat volgorde en benamingen
  /// overal gelijk zijn. Eerst welk formaat (of het pakket), daarna de
  /// bestaande route met al haar poorten: documentformaten via het
  /// exportdialoog, `.ocideck` via [_exportPackage].
  Future<void> _exportFlow() async {
    final l10n = context.l10n;
    final target = await ChoicePicker.show<ExportTarget>(
      context,
      title: l10n.t('exportDialogTitle'),
      options: exportTargetOptions(l10n),
    );
    if (target == null || !mounted) return;
    final format = target.format;
    if (format == null) {
      await _exportPackage(context, ref);
      return;
    }
    await _exportDeck(format: format);
  }

  /// De tweede stap achter "Importeren…": welke bron, daarna dezelfde
  /// afhandeling die eerder een eigen menu-regel had.
  Future<void> _importFlow() async {
    final action = await ChoicePicker.show<String>(
      context,
      title: context.l10n.d('Importeren'),
      options: importSourceOptions(ref, context.l10n),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case 'import_package':
        await _importPackage();
      case 'import_url':
        await _importUrl();
      case 'paste_markdown':
        await _pasteMarkdown();
      case 'import_presentation':
        await importPresentation(context, ref);
      case 'transcribe_file':
        await transcribeFile(context);
      case 'transcribe_youtube':
        await transcribeDeckYoutube(context, ref);
      case 'record_mic':
        await recordMicrophone(context);
      case 'record_system':
        await recordSystem(context);
      case 'record_combination':
        await recordCombination(context);
      case 'podcast_feeds':
        await showFeedSubscriptionsDialog(context);
      default:
        await dispatchOpenKatShellAction(context, ref, action);
    }
  }

  List<PopupMenuEntry<String>> _moreMenuItems(AppLocalizations l10n) {
    final tab = ref.read(tabsProvider).current;
    final file = tab?.serverFile;
    final catalog = tab?.ociServeOrigin;
    final shareFromBrowser =
        file != null && file.shareUri != null && !file.busy;
    return [
      shellMenuItem(
        'command_palette',
        Icons.keyboard_command_key,
        labelWithShortcut(l10n, 'Commandopalet', 'K'),
      ),
      const PopupMenuDivider(),
      // ── Openen ────────────────────────────────────────────────────
      // "Nieuwe presentatie" staat hier bewust niet: de tabbalk-"+" en het
      // welkomscherm regelen dat al, en het commandopalet houdt de variant met
      // dialoog-in-nieuw-tabblad bereikbaar. Drie keer hetzelfde in beeld maakt
      // het menu alleen langer.
      shellMenuItem('open', Icons.folder_open_outlined, l10n.t('openEllipsis')),
      shellMenuItem(
        'open_ociserve',
        Icons.cloud_outlined,
        l10n.d('OciServe-bestanden'),
      ),
      if ((!isWebPlatform && file == null && catalog == null) ||
          shareFromBrowser ||
          canShareOciServeCatalog(ref, catalog))
        shellMenuItem(
          'share_ociserve',
          Icons.share_outlined,
          shareFromBrowser
              ? l10n.d('Laatst opgeslagen versie delen')
              : l10n.d('Delen via OciServe…'),
        ),
      // Eén ingang per richting, ongeacht de soort opslag. De vraag is "waar
      // staat mijn presentatie", niet "welk protocol draait daar" — en met
      // precies één verbinding stelt de kiezer de vraag helemaal niet.
      // Opslaan zonder meer volgt de herkomst; dit is het pad om iets bewust
      // ergens ánders neer te zetten.
      if (hasRemoteConnections(ref)) ...[
        shellMenuItem(
          'open_remote',
          Icons.cloud_download_outlined,
          l10n.d('Openen uit…'),
        ),
        if (ref.read(deckProvider.notifier).serverFile == null)
          shellMenuItem(
            'save_remote',
            Icons.cloud_upload_outlined,
            l10n.d('Opslaan naar…'),
          ),
      ],
      const PopupMenuDivider(),
      // ── Importeren en exporteren ──────────────────────────────────
      // Twee ingangen, één per richting. Wélke bron of wélk formaat is de
      // volgende stap — zo blijft dit menu kort terwijl de keuzelijst
      // compleet blijft, inclusief de module-afhankelijke bronnen.
      shellMenuItem(
        'export',
        Icons.file_download_outlined,
        l10n.d('Exporteren…'),
      ),
      shellMenuItem(
        'import',
        Icons.file_upload_outlined,
        l10n.d('Importeren…'),
      ),
      ..._gitMenuItems(l10n),
      const PopupMenuDivider(),
      // ── Bewerken in dit deck ──────────────────────────────────────
      shellMenuItem('find', Icons.find_replace, l10n.t('findReplace')),
      shellMenuItem(
        'clear_checklists',
        Icons.check_box_outline_blank,
        l10n.d('Alle checkboxen legen'),
      ),
      shellMenuItem(
        'full_preview',
        Icons.preview_outlined,
        l10n.t('fullDeckPreview'),
      ),
      ...timedRehearsalMenuItems(ref.read(deckProvider).deck, l10n),
      // Conversie naar een plat document: een NIEUW tabblad (kopie), nooit een
      // in-place omschakeling. Het zegel reist niet mee (DOCUMENT_MODE.md §11.3).
      shellMenuItem(
        'convert_to_document',
        Icons.article_outlined,
        l10n.d('Converteer naar document…'),
      ),
      // Een eigen sjabloon woont in de map templates/ van een bibliotheek;
      // zonder lokale bibliotheek (web, of nog geen map) is er geen plek.
      if (supportsLocalProjectFolders &&
          ref.read(settingsProvider).libraries.isNotEmpty)
        shellMenuItem(
          'save_as_template',
          Icons.file_copy_outlined,
          l10n.d('Bewaar als sjabloon…'),
        ),
      // Net als de document-conversie een kopie in een nieuw tabblad — het
      // origineel blijft ongemoeid.
      ...aiShellMenuEntries(ref, l10n),
      // Hoort bij "invoegen in dit deck", niet bij git: het stond daar alleen
      // omdat het er ooit tussen is geschoven. De bijlage is MIAUW-vastlegging
      // (EIS 4.8.2), dus alleen met de informatieveiligheidsmodule aan — zonder
      // die module is er ook nooit een ingevulde hulpmiddelenlijst en liep dit
      // item altijd op de "niets in te voegen"-melding vast.
      if (ref.read(infoSafetyRevealProvider))
        shellMenuItem(
          'tools_appendix',
          Icons.handyman_outlined,
          l10n.d('Bijlage hulpmiddelen invoegen…'),
        ),
      const PopupMenuDivider(),
      // Documentintegriteit (§8 A1): afronden is bewust eenrichtingsverkeer, dus
      // het item verdwijnt zodra het deck verzegeld is. Verzegelen is een
      // informatieveiligheidsfunctie — het hoort achter dezelfde module-gate als
      // het RFC3161-tijdstempel dat er in het commandopalet op volgt, anders is
      // het halve verzegelspoor bereikbaar met de module uit.
      if (ref.read(infoSafetyRevealProvider) &&
          ref.read(deckProvider).deck?.finalized != true)
        shellMenuItem(
          'finalize',
          Icons.verified_user_outlined,
          l10n.d('Afronden & verzegelen'),
        ),
      // Style profiles are chosen via the "STIJL" pulldown in the
      // editor toolbar; no need to duplicate them here.
      shellMenuItem('settings', Icons.settings_outlined, l10n.t('settings')),
    ];
  }
}
