// Part of the app_shell library — see ../app_shell.dart.
// Split out for navigability; all imports live in the main library file.
part of '../app_shell.dart';

class _AppTabBar extends StatelessWidget {
  final TabsState tabsState;
  final ValueChanged<int> onSelect;
  final ValueChanged<int> onClose;
  final VoidCallback onAdd;
  final String? dossierTitle;
  final bool dossierActive;
  final VoidCallback? onDossierSelect;
  final VoidCallback? onNewDossier;
  final VoidCallback? onOpenDossier;

  const _AppTabBar({
    required this.tabsState,
    required this.onSelect,
    required this.onClose,
    required this.onAdd,
    this.dossierTitle,
    this.dossierActive = false,
    this.onDossierSelect,
    this.onNewDossier,
    this.onOpenDossier,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppChrome.panel(theme),
      child: _tabRow(theme, context.l10n),
    );
  }

  Widget _tabRow(ThemeData theme, AppLocalizations l10n) {
    final panelText = AppChrome.panelText(theme);
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              // Tab-inkt hoort bij het scrolloppervlak, zodat de viewport ook
              // het selectieaccent en de focus afkapt naast de vaste knoppen.
              child: Material(
                type: MaterialType.transparency,
                child: Row(
                  children: [
                    if (dossierTitle != null)
                      Semantics(
                        button: true,
                        selected: dossierActive,
                        child: _TabFocusInk(
                          onTap: onDossierSelect,
                          selected: dossierActive,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 200),
                            child: Ink(
                              height: 36,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: _tabDecoration(theme, dossierActive),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.folder_copy_outlined,
                                    size: 15,
                                    color: panelText,
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      dossierTitle!,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: panelText),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (int i = 0; i < tabsState.tabs.length; i++)
                      _TabChip(
                        key: ValueKey(tabsState.tabs[i].id),
                        tab: tabsState.tabs[i],
                        isActive: !dossierActive && i == tabsState.clampedIndex,
                        showClose:
                            tabsState.tabs.length > 1 ||
                            tabsState.tabs[i].isOpen,
                        onTap: () => onSelect(i),
                        onClose: () => onClose(i),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Tooltip(
            message: l10n.t('newTab'),
            child: _TabFocusInk(
              onTap: onAdd,
              child: SizedBox(
                width: 36,
                height: 36,
                child: Icon(
                  Icons.add,
                  size: 16,
                  color: panelText.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
          if (onNewDossier != null && onOpenDossier != null)
            PopupMenuButton<String>(
              tooltip: l10n.d('Dossier'),
              icon: Icon(
                Icons.folder_copy_outlined,
                size: 18,
                color: panelText,
              ),
              onSelected: (value) =>
                  value == 'new' ? onNewDossier?.call() : onOpenDossier?.call(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'new',
                  child: Text(l10n.d('Nieuw dossier')),
                ),
                PopupMenuItem(
                  value: 'open',
                  child: Text(l10n.d('Dossier openen…')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

BoxDecoration _tabDecoration(ThemeData theme, bool selected) {
  final indicator = AppChrome.navigationIndicator(theme);
  return BoxDecoration(
    color: selected ? AppChrome.navigationHighlight(theme) : Colors.transparent,
    border: Border(
      bottom: selected
          ? indicator
          : indicator.copyWith(color: Colors.transparent),
    ),
  );
}

class _TabFocusInk extends StatefulWidget {
  const _TabFocusInk({
    required this.onTap,
    required this.child,
    this.selected = false,
  });

  final VoidCallback? onTap;
  final Widget child;
  final bool selected;

  @override
  State<_TabFocusInk> createState() => _TabFocusInkState();
}

class _TabFocusInkState extends State<_TabFocusInk> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: widget.onTap,
    onFocusChange: (focused) => setState(() => _focused = focused),
    focusColor: Colors.transparent,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (_focused)
          Positioned.fill(
            left: 2,
            top: 1,
            right: 2,
            bottom: 3,
            child: IgnorePointer(
              child: DecoratedBox(
                key: const ValueKey('tab-keyboard-focus-outline'),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppChrome.navigationForeground(
                      Theme.of(context),
                      selected: widget.selected,
                    ),
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _TabChip extends StatefulWidget {
  final TabInfo tab;
  final bool isActive;
  final bool showClose;
  final VoidCallback onTap;
  final VoidCallback onClose;

  const _TabChip({
    super.key,
    required this.tab,
    required this.isActive,
    required this.showClose,
    required this.onTap,
    required this.onClose,
  });

  @override
  State<_TabChip> createState() => _TabChipState();
}

class _TabChipState extends State<_TabChip> {
  TabInfo get tab => widget.tab;
  bool get isActive => widget.isActive;
  bool get showClose => widget.showClose;
  VoidCallback get onTap => widget.onTap;
  VoidCallback get onClose => widget.onClose;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _scrollIntoView();
  }

  @override
  void didUpdateWidget(_TabChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _scrollIntoView();
  }

  /// Houd de actieve tab in beeld: met veel open decks kan die anders buiten
  /// het horizontaal scrollende deel van de balk vallen.
  void _scrollIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final panelText = AppChrome.panelText(theme);
    return Semantics(
      button: true,
      selected: isActive,
      child: _TabFocusInk(
        onTap: onTap,
        selected: isActive,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 80, maxWidth: 200),
          child: Ink(
            height: 36,
            decoration: _tabDecoration(theme, isActive),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Een documenttabblad draagt een klein icoon vooraan, zodat het in
                // één oogopslag te onderscheiden is van een presentatietabblad. De
                // soort volgt uit de afwezigheid van `marp: true` (zie MarkdownKind).
                if (tab.kind.isDocument)
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: Tooltip(
                      message: context.l10n.d('Document'),
                      child: Icon(
                        Icons.description_outlined,
                        size: 13,
                        color: panelText.withValues(
                          alpha: isActive ? 0.9 : 0.6,
                        ),
                      ),
                    ),
                  ),
                if (tab.isDirty)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(right: 5),
                    decoration: const BoxDecoration(
                      color: Colors.orangeAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                Flexible(
                  child: Text(
                    tab.label,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppChrome.navigationForeground(
                        theme,
                        selected: isActive,
                      ),
                      fontWeight: isActive
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showClose) ...[
                  const SizedBox(width: 4),
                  InkWell(
                    onTap: onClose,
                    borderRadius: BorderRadius.circular(3),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.close,
                        size: 12,
                        color: panelText.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Per-tab content ───────────────────────────────────────────────────────────

/// Stabiele widget-identiteit per tabblad voor zijn [ProviderScope].
///
/// Waarom een [GlobalKey] en niet gewoon `ValueKey(tab.id)`: [IndexedStack]
/// verpakt élk kind in een verse, *ongesleutelde* [Visibility] (zie
/// `IndexedStack.build`). De directe kinderen die Flutter tegen elkaar legt
/// zijn dus die wrappers, niet onze scopes — en zonder sleutel matcht Flutter
/// ze puur op positie. Sluit je een tabblad in het midden, dan schuiven alle
/// tabbladen erná een plek op: elke wrapper "werkt bij op zijn plek" maar zijn
/// binnenste scope krijgt de identiteit van de buurman, waarop Flutter de oude
/// scope ontmantelt en een nieuwe opbouwt. Die nieuwe scope adopteert dezelfde
/// (nog levende) per-tab notifier die de oude scope net gaat disposen — twee
/// eigenaren, twee disposes: "Tried to use DeckNotifier after `dispose`". Een
/// [GlobalKey] dwingt Flutter de bestaande scope (met zijn container en state)
/// te *verplaatsen* in plaats van te herbouwen, dwars door de positionele
/// wrapper heen. Zo overleeft de notifier van een buur-tabblad het sluiten.
///
/// Per `tab.id`, en opgeruimd door [_tabScopes] zodra een tabblad weg is.
final Map<int, GlobalKey> _tabScopeKeys = {};

/// De per-tab scopes voor de [IndexedStack], plus opruiming van de sleutels van
/// tabbladen die niet meer bestaan (anders groeit [_tabScopeKeys] onbeperkt).
List<Widget> _tabScopes(TabsState tabsState) {
  final liveIds = {for (final t in tabsState.tabs) t.id};
  _tabScopeKeys.removeWhere((id, _) => !liveIds.contains(id));
  return [for (final tab in tabsState.tabs) _tabScope(tab)];
}

/// Eén tab-paneel, met alle providers die het deck lezen per tab opnieuw
/// gescoped.
///
/// Alles wat het deck leest hoort in deze `overrides` te staan. Een afgeleide
/// provider die ontbreekt, lost op in de root-container, ziet een leeg deck en
/// doet stilletjes niets — geen fout, geen melding, gewoon niets. Zo ging
/// `imageContrastIssuesProvider` ooit stuk. `provider_scope_test.dart` scant
/// `lib/state` en faalt als er hier een mist.
Widget _tabScope(TabInfo tab) {
  final scopeKey = _tabScopeKeys.putIfAbsent(tab.id, () => GlobalKey());
  // Een documenttabblad krijgt een eigen, veel lichtere scope: het bewerkt de
  // platte bron via één DocumentNotifier, niet een deck met zijn afgeleide
  // privacy/kwaliteit-keten. De gedeelde tabbalk eromheen blijft soort-agnostisch.
  if (tab.content case DocumentTabContent(:final documentNotifier)) {
    return ProviderScope(
      key: scopeKey,
      overrides: [
        documentProvider.overrideWith(
          (ref) =>
              documentNotifier.mounted ? documentNotifier : DocumentNotifier(),
        ),
      ],
      child: const DocumentEditorScreen(),
    );
  }
  return ProviderScope(
    key: scopeKey,
    overrides: [
      // Bij sluiten kan de DeckNotifier al disposed zijn terwijl _TabContent
      // nog één rebuild doet (c542bf1e fixte TabInfo, niet de keten). De
      // GlobalKey op deze scope voorkomt de dubbele-dispose bij het herschikken
      // van tabbladen; deze mounted-val vangt de resterende één-rebuild-race.
      deckProvider.overrideWith(
        (ref) => tab.deckNotifier.mounted
            ? tab.deckNotifier
            : DeckNotifier(
                ref.read(markdownServiceProvider),
                ref.read(fileServiceProvider),
              ),
      ),
      editorProvider.overrideWith(
        (ref) =>
            tab.editorNotifier.mounted ? tab.editorNotifier : EditorNotifier(),
      ),
      collabSessionProvider.overrideWith(
        (ref) => CollabSessionNotifier(ref, tab),
      ),
      learningSessionProvider.overrideWithValue(tab.learningSession),
      deckQualityRawProvider.overrideWith(computeDeckQualityRaw),
      deckQualityProvider.overrideWith(computeDeckQuality),
      imageContrastIssuesProvider.overrideWith(computeImageContrastIssues),
      themeLogoIssuesProvider.overrideWith(computeThemeLogoIssues),
      privacyRawScanProvider.overrideWith(computePrivacyRawScan),
      imagePrivacyRawIssuesProvider.overrideWith(computeImagePrivacyRawIssues),
      // De voortgangsnotitie hoort bij de scan van déze tab: zonder eigen scope
      // zou de teller van tab A die van tab B overschrijven (en de `finally`
      // van A hem voor B leegmaken).
      imageFaceScanProgressProvider.overrideWith((ref) => null),
      imagePrivacyIssuesProvider.overrideWith(computeImagePrivacyIssues),
      privacyScanProvider.overrideWith(computePrivacyScan),
      privacyQualityIssuesProvider.overrideWith(computePrivacyQualityIssues),
      improvementQualityIssuesProvider.overrideWith(
        computeImprovementQualityIssues,
      ),
      privacyExportSummaryProvider.overrideWith(computePrivacyExportSummary),
    ],
    child: _TabContent(isLearningSession: tab.learningSession != null),
  );
}

class _TabContent extends ConsumerWidget {
  const _TabContent({required this.isLearningSession});

  final bool isLearningSession;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Zolang dit tabblad leeft blijft zijn afgeleide keten aangesloten, zodat
    // een deckwijziging vóór het frame wordt verwerkt en niet pas in de build
    // van de eerste widget die hem toevallig leest. Zie warmTabDerivedProviders.
    warmTabDerivedProviders(ref);
    final isOpen = ref.watch(deckProvider.select((s) => s.isOpen));
    if (!isOpen) return const _WelcomeScreen();
    // 'Alleen afspelen'-vergrendeling: het volledige bewerk-scherm (toolbar,
    // menu's, sneltoetsen, editor) wordt dan niet opgebouwd — enkel het
    // afspeel-scherm. Sluiten van het tabblad geeft de normale werking terug.
    final playOnly = ref.watch(
      deckProvider.select((s) => s.deck?.playOnly ?? false),
    );
    // #3711: een OciServe-deelbestand zonder schrijfrecht krijgt hetzelfde
    // vergrendelde scherm — de veto in de notifier dekt élke bewerkingsroute
    // af, maar zo verdwijnt het bewerkingsoppervlak ook visueel.
    final serverReadOnly =
        ref.read(deckProvider.notifier).serverFile?.readOnly ?? false;
    // De URL waar een web-geopend deck vandaan kwam, als resolutiebasis voor
    // relatieve media in élke render in dit tabblad (#2282).
    final Widget child = playOnly || isLearningSession || serverReadOnly
        ? _PlayOnlyScreen(resumeFromSelection: isLearningSession)
        : _MainLayout(exportService: ExportService());
    return DeckAssetScope(
      deckUrl: ref.watch(deckProvider.select((s) => s.deck?.remoteAssetBase)),
      child: child,
    );
  }
}

// ── Welcome screen ────────────────────────────────────────────────────────────
