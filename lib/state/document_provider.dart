import 'package:flutter_riverpod/legacy.dart';

import '../models/markdown_document.dart';
import 'ociserve_edit.dart';
import '../utils/visual_markdown_flush.dart';
import '../services/document_integrity.dart';
import '../services/document_image_targets.dart';
import '../services/file_service.dart' show documentPackageAudioMemoryPath;
import '../services/transcription/transcript_marker.dart';
import '../services/form/form_intake_context.dart';
import '../services/slide_image_refs.dart';
import '../services/web_asset_store.dart';

/// De bewerkbare toestand van één documenttabblad: het [MarkdownDocument] zelf,
/// plus of het gewijzigd is, waar het op schijf vandaan komt, en of
/// ongedaan/opnieuw beschikbaar is.
///
/// Bewust naast `DeckState` en niet erin (docs/design/DOCUMENT_MODE.md §2): een
/// document is de bron zélf, geen tot slides gedeconstrueerd model. De vorm
/// spiegelt `DeckState` zodat de tab-, herstel- en statusbalklaag beide gelijk
/// kunnen behandelen.
class DocumentState {
  final MarkdownDocument? document;
  final bool isDirty;
  final String? filePath;
  final String? error;

  /// Naam waaronder het document voor het laatst als download is weggeschreven
  /// (web), voor de statusbalk. Op desktop null.
  final String? downloadName;

  final bool canUndo;
  final bool canRedo;

  /// Monotone aanvraag van buiten het schrijfvlak om de zoekbalk te openen.
  /// De app-schil gebruikt dit voor Ctrl/Cmd+F en Ctrl/Cmd+H wanneer de focus
  /// bijvoorbeeld nog op een tabblad staat.
  final int findRequestId;
  final bool findShowReplace;

  /// Telt op bij elke aanvaarde wijziging en bij undo/redo. De editor-subtree is
  /// erop gesleuteld en herleest zijn tekst wanneer een wijziging van búiten de
  /// editor binnenkomt (undo/redo). Het is geen documentversie.
  final int revision;

  /// De bron zoals die op schijf stond bij het laden — vóór de visuele editor
  /// er een round-trip overheen haalt. Bij opslaan vanuit Visueel gebruikt
  /// `saveDocumentWithDestination` deze om alleen de echte bewerkingen terug
  /// te schrijven, niet de normalisatiedrift (#1613).
  final String? savedSource;

  /// Of de huidige bron uit de visuele editor komt (Quill → Markdown). Als
  /// `true`, dan is [document.source] niet byte-getrouw aan [savedSource] —
  /// de round-trip heeft witregels, tabelscheidingsregels en lijstvolgorde
  /// genormaliseerd. Bij opslaan patcht `saveDocumentWithDestination` de
  /// echte bewerkingen op [savedSource] in plaats van de hele genormaliseerde
  /// bron weg te schrijven (#1613).
  final bool visualEdited;

  /// De SHA-512-hash van het bestand op schijf bij het laden of de laatste
  /// opslag. Bij opslaan vergelijkt `saveDocumentWithDestination` deze met
  /// de huidige bestandsinhoud — wijkt hij af, dan is het bestand buiten
  /// OciDeck gewijzigd en vraagt een dialoog wat te doen (#1699, #1683).
  final String? savedFileHash;

  /// De projectmap waarin het document leeft, ook wanneer het nog geen
  /// bestandspad heeft — bijvoorbeeld na conversie presentatie → document.
  /// Afbeeldingsverwijzingen lossen hier relatief op. Bij een bestand op schijf
  /// is dit de map van [filePath]; bij een padloos document is dit de map van
  /// het originele deck (#1646).
  final String? projectPath;

  /// De voorgestelde naam voor een document dat nog geen [filePath] heeft —
  /// bijvoorbeeld de stam van het geïmporteerde `.docx`/`.odt` (#2468). Het
  /// tabblad toont hem in plaats van het neutrale "Nieuw" en 'Opslaan als'
  /// stelt `<suggestedName>.md` voor. Verdwijnt uit beeld zodra er een echt
  /// pad is; hij is een hint, geen identiteit.
  final String? suggestedName;

  /// De bewaarkeuze van de transcriptie-flow (#2515): het door de gebruiker
  /// gekozen bronbestand dat bij Opslaan naar `media/` naast het document
  /// kopieert, waarna de marker zijn `audio=`-verwijzing krijgt. Transient —
  /// leeft alleen in deze staat, nooit in het bestand; [markSaved] wist hem
  /// zodra de keuze is geland.
  final String? pendingAudioPath;

  const DocumentState({
    this.document,
    this.isDirty = false,
    this.filePath,
    this.error,
    this.downloadName,
    this.canUndo = false,
    this.canRedo = false,
    this.findRequestId = 0,
    this.findShowReplace = false,
    this.revision = 0,
    this.savedSource,
    this.visualEdited = false,
    this.savedFileHash,
    this.projectPath,
    this.suggestedName,
    this.pendingAudioPath,
  });

  bool get hasUnsavedChanges => isDirty;
  bool get isOpen => document != null;

  DocumentState copyWith({
    MarkdownDocument? document,
    bool? isDirty,
    String? filePath,
    String? error,
    String? downloadName,
    bool? canUndo,
    bool? canRedo,
    int? findRequestId,
    bool? findShowReplace,
    int? revision,
    String? savedSource,
    bool? visualEdited,
    String? savedFileHash,
    String? projectPath,
    String? suggestedName,
    String? pendingAudioPath,
    bool clearError = false,
    bool clearFilePath = false,
    bool clearSuggestedName = false,
    bool clearPendingAudio = false,
  }) {
    return DocumentState(
      document: document ?? this.document,
      isDirty: isDirty ?? this.isDirty,
      filePath: clearFilePath ? null : (filePath ?? this.filePath),
      error: clearError ? null : (error ?? this.error),
      downloadName: downloadName ?? this.downloadName,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      findRequestId: findRequestId ?? this.findRequestId,
      findShowReplace: findShowReplace ?? this.findShowReplace,
      revision: revision ?? this.revision,
      savedSource: savedSource ?? this.savedSource,
      visualEdited: visualEdited ?? this.visualEdited,
      savedFileHash: savedFileHash ?? this.savedFileHash,
      projectPath: projectPath ?? this.projectPath,
      suggestedName: clearSuggestedName
          ? null
          : (suggestedName ?? this.suggestedName),
      pendingAudioPath: clearPendingAudio
          ? null
          : (pendingAudioPath ?? this.pendingAudioPath),
    );
  }
}

/// Houdt het document dat op dit moment wordt bewerkt, en is het enige dat het
/// mag wijzigen — de documenttegenhanger van `DeckNotifier`.
///
/// Ongedaan maken werkt op momentopnamen van het hele [MarkdownDocument]; dat is
/// goedkoop, want de bron is één string en de blokstructuur wordt eromheen
/// afgeleid. Snel typen wordt tot één stap samengevoegd binnen [_coalesceWindow]
/// zolang de bewerkingen dezelfde `coalesceKey` delen; een `null`-sleutel
/// markeert een losse, discrete stap. Dezelfde coalescing als `DeckNotifier`,
/// bewust identiek zodat undo overal hetzelfde aanvoelt.
class DocumentNotifier extends StateNotifier<DocumentState> {
  DocumentNotifier({DateTime Function()? now, this.intakeSession})
    : _now = now ?? DateTime.now,
      super(const DocumentState());

  final DateTime Function() _now;
  final FormIntakeSession? intakeSession;

  /// De open visuele editor bindt zich hier. Autosave en opslaan roepen
  /// [flushPendingVisualEdit] aan vóór ze de bron lezen, anders mist een
  /// aanslag binnen het uitstelvenster in het bestand (#2621).
  final VisualMarkdownFlush visualFlush = VisualMarkdownFlush();

  void Function()? onVisualEditPending;

  void markVisualEditPending() {
    markDirty();
    onVisualEditPending?.call();
  }

  void flushPendingVisualEdit() => visualFlush.flush();

  /// Documenten zijn immutable (withSource maakt een nieuw exemplaar), dus dit
  /// zijn goedkope referenties. De `visualEdited`-vlag reist mee in de stapel,
  /// zodat undo/redo de vlag herstelt die bij dat document hoorde (#1672).
  final List<(MarkdownDocument, bool)> _undoStack = [];
  final List<(MarkdownDocument, bool)> _redoStack = [];

  static const _maxHistory = 200;
  static const _coalesceWindow = Duration(milliseconds: 700);
  DateTime? _lastEditAt;
  String? _lastCoalesceKey;

  DocumentState get currentState => state;

  void requestFind({required bool showReplace}) {
    state = state.copyWith(
      findRequestId: state.findRequestId + 1,
      findShowReplace: showReplace,
    );
  }

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  OciServeEdit? serverFile;

  /// #3711: een OciServe-bestand zonder schrijfrecht is alleen-lezen; de veto
  /// staat op de bewerkingspoorten, niet op de invoervelden — élke route
  /// (typ, plak, sleep, werkbalk, sneltoets) raakt dezelfde grens.
  bool get _editLocked => serverFile?.readOnly ?? false;

  void _clearHistory() {
    serverFile = null;
    _undoStack.clear();
    _redoStack.clear();
    _lastEditAt = null;
    _lastCoalesceKey = null;
  }

  /// Sluit het document: geschiedenis wissen en terug naar de lege toestand.
  /// Het documenttabblad zelf blijft staan (als enige tabblad), net als een
  /// presentatie die `closeDeck()` aanroept — maar dan voor een document.
  void closeDocument() {
    _clearHistory();
    state = const DocumentState();
  }

  /// Laad een reeds ingelezen document (door de tabbeheerder), vers en schoon.
  void loadDocument(
    MarkdownDocument document, {
    String? filePath,
    String? projectPath,
    String? suggestedName,
    String? pendingAudioPath,
    bool recovered = false,
  }) {
    _clearHistory();
    state = DocumentState(
      document: document,
      filePath: filePath,
      isDirty: recovered,
      // Een herstelkopie is nog niet de opgeslagen basis voor undo/redo.
      savedSource: recovered ? null : document.source,
      visualEdited: false,
      savedFileHash: DocumentIntegrity.hashDocument(document),
      projectPath: projectPath,
      suggestedName: suggestedName,
      pendingAudioPath: pendingAudioPath,
    );
  }

  /// Neem een bewerking uit de editor over. De bron *ís* de waarheid: er wordt
  /// niets genormaliseerd. Een bewerking die de bron niet verandert is een no-op
  /// (geen ongedaan-stap, geen 'gewijzigd'-vlag).
  ///
  /// [visualEdit] markeert of de bewerking uit de visuele editor komt (Quill →
  /// Markdown). In dat geval is [nextSource] niet byte-getrouw aan de originele
  /// bron — de round-trip normaliseert. Bij opslaan gebruikt
  /// `saveDocumentWithDestination` deze vlag om alleen de echte bewerkingen
  /// terug te schrijven (#1613).
  void edit(String nextSource, {String? coalesceKey, bool visualEdit = false}) {
    final current = state.document;
    if (current == null || current.source == nextSource || _editLocked) {
      return;
    }
    final now = _now();
    final canCoalesce =
        coalesceKey != null &&
        coalesceKey == _lastCoalesceKey &&
        _lastEditAt != null &&
        now.difference(_lastEditAt!) < _coalesceWindow &&
        _undoStack.isNotEmpty;
    if (!canCoalesce) {
      _undoStack.add((current, state.visualEdited));
      if (_undoStack.length > _maxHistory) _undoStack.removeAt(0);
    }
    _lastEditAt = now;
    _lastCoalesceKey = coalesceKey;
    _redoStack.clear();
    state = state.copyWith(
      document: current.withSource(nextSource),
      isDirty: true,
      canUndo: true,
      canRedo: false,
      visualEdited: visualEdit,
    );
  }

  /// Draai de laatste (samengevoegde) bewerking terug.
  void undo() {
    flushPendingVisualEdit();
    final current = state.document;
    // _editLocked: na intrekking blijft de getypte tekst staan; een blindelinge
    // undo zou die juist ongemerkt weghalen (#3711).
    if (current == null || _undoStack.isEmpty || _editLocked) return;
    _redoStack.add((current, state.visualEdited));
    final (previous, prevVisualEdited) = _undoStack.removeLast();
    // Volgende bewerking begint een verse ongedaan-stap.
    _lastEditAt = null;
    _lastCoalesceKey = null;
    // isDirty afleiden uit vergelijking met savedSource: is de bron na undo
    // weer gelijk aan de opgeslagen bron, dan is de tab niet vuil (#1672).
    final dirty = previous.source != state.savedSource;
    state = state.copyWith(
      document: previous,
      isDirty: dirty,
      visualEdited: prevVisualEdited,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
      revision: state.revision + 1,
    );
  }

  /// Voer een teruggedraaide bewerking opnieuw uit.
  void redo() {
    flushPendingVisualEdit();
    final current = state.document;
    if (current == null || _redoStack.isEmpty || _editLocked) return;
    _undoStack.add((current, state.visualEdited));
    final (next, nextVisualEdited) = _redoStack.removeLast();
    _lastEditAt = null;
    _lastCoalesceKey = null;
    final dirty = next.source != state.savedSource;
    state = state.copyWith(
      document: next,
      isDirty: dirty,
      visualEdited: nextVisualEdited,
      canUndo: _undoStack.isNotEmpty,
      canRedo: _redoStack.isNotEmpty,
      revision: state.revision + 1,
    );
  }

  /// Markeer het document als (nog) niet opgeslagen. Voor herstel na een crash:
  /// [TabsNotifier.restoreRecovered] laadt de bron en markeert hem vuil, zodat de
  /// herstelde inhoud niet als 'al opgeslagen' voorbijgaat — de tegenhanger van
  /// `DeckNotifier.markDirty`.
  void markDirty() {
    if (state.document == null || state.isDirty || _editLocked) return;
    state = state.copyWith(isDirty: true);
  }

  /// Markeer het document als opgeslagen; onthoud waar het nu leeft.
  /// [savedSource] wordt bijgewerkt naar de huidige bron, zodat een volgende
  /// opslag vanuit Visueel weer tegen de juiste basis diff't (#1613).
  /// [savedFileHash] wordt bijgewerkt naar de hash van de weggeschreven bytes
  /// (#1699).
  void markSaved({
    String? filePath,
    String? savedFileHash,
    String? writtenSource,
  }) {
    final source = state.document?.source;
    final newerEdits = writtenSource != null && writtenSource != source;
    state = state.copyWith(
      isDirty: newerEdits,
      filePath: filePath ?? state.filePath,
      clearError: true,
      savedSource: writtenSource ?? source,
      visualEdited: newerEdits && state.visualEdited,
      savedFileHash:
          savedFileHash ??
          (state.document == null
              ? DocumentIntegrity.hashMarkdown('')
              : DocumentIntegrity.hashDocument(state.document!)),
      clearPendingAudio: !newerEdits,
    );
  }

  void setError(String message) => state = state.copyWith(error: message);
  void clearError() => state = state.copyWith(clearError: true);

  /// Vervangt de bron door de byte-getrouwe versie na een visuele opslag
  /// (#1613). De editor en de notifier zien dan dezelfde bron — geen drift
  /// meer tussen wat op schijf staat en wat in het geheugen leeft. Dit is
  /// géén bewerking: het voegt geen ongedaan-stap toe en markeert niet vuil.
  void replaceSource(String nextSource) {
    final current = state.document;
    if (current == null || current.source == nextSource) return;
    state = state.copyWith(
      document: current.withSource(nextSource),
      visualEdited: false,
    );
  }

  /// Verzamelt de `mem:`-paden die dit tabblad nog kan aanhalen — de bron
  /// nu én elke stap op de ongedaan-/opnieuw-stapel — in [live]. De
  /// web-sweep ([TabsNotifier.sweepWebAssets]) mag niets wegvagen dat nog
  /// terugkomt: een geïmporteerde of geplakte afbeelding in een ongedaan-stap
  /// is bij undo weer zichtbaar (#2120).
  void collectLiveMemoryAssetPaths(Set<String> live) {
    void scan(MarkdownDocument? doc) {
      if (doc == null) return;
      for (final path in [
        ...inlineImagePaths(doc.source),
        ...htmlImagePaths(doc.source),
      ]) {
        if (WebAssetStore.isMemPath(path)) live.add(path);
      }
      rewriteDocumentAttachmentTargets(doc.body, (path) {
        if (WebAssetStore.isMemPath(path)) live.add(path);
        return null;
      });
      if (detectTranscript(doc.body) case ValidTranscript(
        marker: TranscriptMarker(audioPath: final path?),
      )) {
        final key = documentPackageAudioMemoryPath(path);
        if (key != null) live.add(key);
      }
    }

    scan(state.document);
    for (final (doc, _) in _undoStack) {
      scan(doc);
    }
    for (final (doc, _) in _redoStack) {
      scan(doc);
    }
  }
}

/// De document-notifier van het actieve documenttabblad.
///
/// Per tab overschreven in `_tabScope` (app_shell.dart) met de `DocumentNotifier`
/// van dat tabblad — de tegenhanger van `deckProvider`. De root-fabriek is
/// alleen een vangnet voor als er (nog) geen documenttabblad actief is.
final documentProvider = StateNotifierProvider<DocumentNotifier, DocumentState>(
  (ref) => DocumentNotifier(),
);
