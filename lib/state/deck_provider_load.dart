part of 'deck_provider.dart';

void _loadDeck(
  DeckNotifier notifier,
  Deck deck, {
  String? filePath,
  String? remoteOrigin,
  required bool isDirty,
  required bool preserveThemeProfile,
}) {
  final resolvedDeck = preserveThemeProfile
      ? deck
      : deck.copyWith(
          themeProfile: notifier._file.activeProfileFor(
            projectPath: deck.projectPath,
          ),
        );
  notifier._clearHistory();
  notifier.serverFile = null;
  notifier._replacementState = DeckState(
    deck: resolvedDeck,
    filePath: filePath,
    remoteOrigin: remoteOrigin,
    isDirty: isDirty,
  );
  // De mtime is pas bij een volgende opslag nodig en hoeft het openen daarom
  // niet op te houden.
  if (filePath != null) {
    unawaited(notifier._localMerge.recordMtime());
  }
  // Alleen een schone lading vanaf een pad is een aantoonbare basis voor de
  // driewegs-merge (#2323); een vuil hersteld tabblad wijkt mogelijk al af.
  notifier._localMerge.base = !isDirty && filePath != null
      ? resolvedDeck
      : null;
}

/// Web-opslagpad: start een browserdownload van de deck-markdown. Het deck
/// wordt daarna als schoon gemarkeerd — het bestand is aan de gebruiker
/// overhandigd; verdere wijzigingen maken het gewoon weer dirty. [filePath]
/// blijft null, zodat elke volgende save opnieuw een download start; de
/// gedownloade bestandsnaam onthouden we wél voor de statusbalk.
///
/// #1954: een deck met `mem:`-afbeeldingen reist niet mee in een kale `.md`.
/// Het tabblad vuil houden na zo'n download, zodat de waarschuwing bij de
/// volgende save opnieuw komt en de afsluitlus opnieuw vraagt — anders denkt
/// de gebruiker dat hij opgeslagen heeft, sluit de tab, en is het beeld kwijt.
bool _saveAsDownload(DeckNotifier notifier) {
  final state = notifier.currentState;
  final deck = state.deck;
  if (deck == null) return false;
  final name = notifier._file.downloadDeckAsFile(deck);
  if (name == null) {
    notifier._replacementState = state.copyWith(
      error: 'Opslaan als download mislukt.',
    );
    return false;
  }
  final carriesMemAssets = deckCarriesMemoryAssets(deck);
  notifier._replacementState = state.copyWith(
    isDirty: carriesMemAssets,
    downloadName: name,
  );
  // Opslaan is een natuurlijk opschoonmoment: een afbeelding die is vervangen
  // laat zijn oude mem:-bytes achter zonder dat er een dia is verwijderd.
  // Bij mem:-assets niet vegen: die zijn nu juist nog nodig.
  if (!carriesMemAssets) notifier.onSweepWebAssets?.call();
  return true;
}
