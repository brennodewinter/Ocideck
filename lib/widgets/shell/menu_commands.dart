part of '../app_shell.dart';

/// Het doorgeefluik van de werkruimte naar de menubalk.
///
/// Apart bestand omdat `app_shell_main_layout.dart` tegen de regelratchet aan
/// zit. Als extensie in dezelfde library houdt het toegang tot de private
/// handelingen van [_MainLayoutState] — precies wat de menubalk nodig heeft en
/// van buiten de shell niet te bereiken is.
extension _MainLayoutMenuCommands on _MainLayoutState {
  /// Geef de menubalk toegang tot de handelingen van de werkruimte.
  ///
  /// De balk hangt boven de hele app — ook boven het openscherm, want een
  /// menubalk die verschijnt en verdwijnt is er geen — terwijl presenteren,
  /// exporteren en het commandopalet hier privé wonen.
  ///
  /// Alleen doorgeven als een aan/uit-stand verandert. De closures hieronder
  /// zijn elke frame nieuw, maar sluiten om deze langlevende `State` heen; ze
  /// elke frame publiceren zou de menubalk elke frame opnieuw naar het platform
  /// laten schrijven.
  void _publishMenuCommands(DeckState deckState, bool canExport) {
    // De tabbladen leven in een IndexedStack, dus élk geopend tabblad bouwt
    // elke frame mee. Alleen het zichtbare tabblad mag de menubalk vullen —
    // anders bedient "Presenteren" een presentatie die niet in beeld staat.
    final notifier = ref.read(deckProvider.notifier);
    // deckNotifierOrNull: is het zichtbare tabblad een document, dan is er geen
    // deck-notifier om de menubalk voor te vullen (en de compat-getter zou
    // gooien terwijl een open deck-tab in de IndexedStack elke frame meebouwt).
    if (!identical(
      ref.watch(tabsProvider).current?.deckNotifierOrNull,
      notifier,
    )) {
      return;
    }
    final next = ShellDeckCommands(
      present: _presentDeck,
      export: _exportFlow,
      save: _saveDeck,
      find: _openFind,
      findReplace: _openFindReplace,
      properties: _openProperties,
      commandPalette: _openCommandPalette,
      fullDeckPreview: _openFullDeckPreview,
      undo: () => _undo(ref.read(deckProvider.notifier)),
      redo: () => _redo(ref.read(deckProvider.notifier)),
      canExport: canExport,
      canUndo: deckState.canUndo,
      canRedo: deckState.canRedo,
    );
    final current = ref.read(shellDeckCommandsProvider);
    if (current != null &&
        identical(_publishedFor, notifier) &&
        current.sameEnablement(next)) {
      return;
    }
    _publishedFor = notifier;
    _published = next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(shellDeckCommandsProvider.notifier).state = next;
    });
  }
}

/// De menubalk-handelingen van de werkruimte, of null zolang er geen
/// presentatie open is — dan staan ze uitgeschakeld in het menu in plaats van
/// te verdwijnen. Top-level zodat `app_shell.dart` onder zijn plafond blijft;
/// hier past hij bij [shellDeckCommandsProvider] die dit bestand publiceert.
AppDeckMenuActions? _deckMenuActions(WidgetRef ref) {
  // Documenttabblad: geen deck-menu. `shellDeckCommandsProvider` blijft na een
  // deck-tab 'stale', dus zonder poort routeert Cmd+S daarheen i.p.v. het document.
  if (ref.watch(tabsProvider).current?.documentNotifier != null) return null;
  // `deckProvider` is per tabblad overschreven en op dit niveau dus leeg; de
  // werkruimte publiceert zelf wat ze kan zodra ze er is.
  final commands = ref.watch(shellDeckCommandsProvider);
  if (commands == null) return null;

  return AppDeckMenuActions(
    save: commands.save,
    export: commands.export,
    present: commands.present,
    fullDeckPreview: commands.fullDeckPreview,
    properties: commands.properties,
    find: commands.find,
    findReplace: commands.findReplace,
    commandPalette: commands.commandPalette,
    undo: commands.undo,
    redo: commands.redo,
    canExport: commands.canExport,
    canUndo: commands.canUndo,
    canRedo: commands.canRedo,
  );
}

Widget _deckSaveButton(
  WidgetRef ref,
  AppLocalizations l10n,
  VoidCallback save,
) {
  final file = ref.read(deckProvider.notifier).serverFile;
  final available =
      ref.watch(saveProgressProvider) == null && (file?.canWrite ?? true);
  return IconButton(
    tooltip: file == null
        ? labelWithShortcut(l10n, 'Opslaan', 'S')
        : ociServeSaveLabel(l10n, file),
    icon: const Icon(Icons.save_outlined, size: 18),
    onPressed: available ? save : null,
  );
}
