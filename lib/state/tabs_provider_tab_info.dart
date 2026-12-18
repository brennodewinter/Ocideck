// Part of the tabs_provider library — see tabs_provider.dart.
// [TabInfo] en [TabsState]: wat één tabblad is en wat de verzameling tabbladen
// is. Losgetrokken zodat tabs_provider.dart onder de groottegrens blijft; het
// zijn de twee datatypes waar de rest van dat bestand op werkt, dus ze horen
// bij elkaar en nergens anders.
part of 'tabs_provider.dart';

/// Herbouw de knoppen wanneer een import aan de tab is gekoppeld of het
/// schrijfrecht door de server is ingetrokken.
void refreshServerTab(TabsNotifier notifier) {
  if (!notifier.mounted) return;
  final state = notifier.currentState;
  notifier._replacementState = state.copyWith(tabs: List.of(state.tabs));
}

/// Zet een geopend deck in het lege huidige tabblad of in een nieuw tabblad.
void _placeDeckInTab(
  TabsNotifier notifier,
  Deck deck, {
  String? filePath,
  int index = 0,
  String? remoteOrigin,
  OciServeEdit? serverFile,
  LearningSessionRef? learningSession,
  bool preserveThemeProfile = false,
}) {
  final state = notifier.currentState;
  final current = state.current;
  final TabInfo tab;
  if (current != null &&
      !current.isOpen &&
      current.deckNotifierOrNull != null) {
    tab = current;
  } else {
    tab = notifier._createTab();
  }
  tab.deckNotifier.loadDeck(
    // Een deck dat via een URL binnenkwam (web `?deck=`, URL-import) krijgt die
    // URL als resolutiebasis mee, zodat relatieve mediapaden op dezelfde server
    // naast het deck worden gezocht (#2282). [remoteDeckUrlOrNull] filtert:
    // git-labels en lokale open-routes krijgen nooit een niet-URL basis.
    deck.copyWith(remoteAssetBase: remoteDeckUrlOrNull(remoteOrigin)),
    filePath: filePath,
    remoteOrigin: remoteOrigin,
    // Het server- of `.ocideck`-pakket bevat de bij publicatie bevroren
    // huisstijl; de gewone openroute blijft de actieve gebruikersinstelling
    // volgen.
    preserveThemeProfile: preserveThemeProfile || learningSession != null,
  );
  tab.deckNotifier.serverFile = serverFile;
  tab.learningSession = learningSession;
  tab.editorNotifier.select(index);
  if (identical(tab, current)) {
    notifier._replacementState = state.copyWith(tabs: List.from(state.tabs));
  } else {
    final tabs = [...state.tabs, tab];
    notifier._replacementState = state.copyWith(
      tabs: tabs,
      selectedIndex: tabs.length - 1,
    );
  }
  notifier._maybePromptSecurityModule(deck);
  notifier._maybePromptImprovementModule(deck);
}

/// Meet de koude kwaliteits- en privacycontroles van [deck] vooruit, vóór
/// [_placeDeckInTab] het deck toont (#2634).
///
/// Anders leest de eerste provider-lezing een koude memo: [analyze] meet dan
/// álle dia's met TextPainter in één synchrone blok op de UI-isolate, en de
/// tekstscan telt daar honderden milliseconden bovenop — de app bevriest aan
/// het eind van "openen". De privacytekstscan draait in een werk-isolate; de
/// kwaliteitsmeting moet op de UI-isolate (TextPainter) maar loopt in
/// idle-plakken van ~20 dia's, zodat het opstartscherm tussen de plakken
/// doorschiet. Beide overlappen: de isolate werkt terwijl de plakken lopen.
///
/// `openDeckCopyInTab` roept dit bewust níét aan: die kopie deelt de
/// dia-instanties met een deck dat al warm is, dus de memo's raken al.
Future<void> warmDeckAnalysisBeforePlace(
  TabsNotifier notifier,
  Deck deck,
) async {
  final ref = notifier._ref;
  // Onder `flutter test` landt `Isolate.run` niet: de
  // nep-async-klok voert geen echte event loop uit terwijl de aanroeper
  // await. Synchroon warmen geeft dezelfde memo's en eindstaat, zonder
  // deadlock. [isFlutterTest] dekt web-tests af — daar geldt `kIsWeb` en
  // is `Platform` onleesbaar.
  if (isFlutterTest) {
    if (ref.read(settingsProvider.select((s) => s.privacyChecksEnabled))) {
      memoizedDeckScan(ref.read(privacyScannerProvider), deck);
    }
    ref.read(slideQualityAnalyzerProvider).analyze(deck);
    return;
  }
  var privacyWarm = Future<void>.value();
  if (ref.read(settingsProvider.select((s) => s.privacyChecksEnabled))) {
    privacyWarm = warmPrivacyScanMemo(
      ref.read(privacyScannerProvider),
      deck.slides,
    );
  }
  await ref.read(slideQualityAnalyzerProvider).analyzeWarmed(deck);
  await privacyWarm;
}

/// Open [deck] als onopgeslagen kopie in een nieuw tabblad — bijvoorbeeld een
/// AI-vertaling van het actieve deck. Er is bewust géén `filePath` of
/// `remoteOrigin`: het eerste opslaan wordt een 'Opslaan als', zodat de kopie
/// nooit stil over het origineel heen schrijft. `Deck.projectPath` reist wel
/// mee, dus relatieve afbeeldingspaden blijven resolven. De kopie is `dirty`
/// vanaf het begin: hij wijkt af van alles wat op schijf staat.
///
/// Top-level (niet op [TabsNotifier]) omdat hij verder niets van de notifier
/// nodig heeft dan [_placeDeckInTab] — en het klasseplafond telt alleen
/// members, geen functies.
void openDeckCopyInTab(TabsNotifier notifier, Deck deck) {
  _placeDeckInTab(notifier, deck);
  notifier.currentState.current?.deckNotifierOrNull?.markDirty();
}

/// Bouwt een documenttabblad rond [document] en zet het naast de bestaande
/// (geselecteerd). Een verse [DocumentNotifier] met een herstelabonnement dat
/// de kopie wist zodra het tabblad schoon is — gedeeld door het openen van een
/// `.md` en het maken van een nieuw document.
///
/// Spiegel van [_placeDeckInTab]: staat er een ongeopend deck-tabblad voor
/// (het Nieuw-scherm), dan wordt dat op zijn plek vervangen in plaats van er
/// een tweede tabblad naast te zetten (#3000). Een open tabblad — deck of
/// document — wordt nooit vervangen; dan komt het document er ernaast.
void _placeDocumentTab(
  TabsNotifier notifier,
  MarkdownDocument document, {
  String? filePath,
  String? projectPath,
  String? suggestedName,
  String? pendingAudioPath,
  FormIntakeSession? intakeSession,
  OciServeEdit? serverFile,
}) {
  final state = notifier.currentState;
  final current = state.current;
  final replacesWelcome =
      current != null && !current.isOpen && current.deckNotifierOrNull != null;
  final tab = _createDocumentTab(
    notifier,
    document,
    filePath: filePath,
    projectPath: projectPath,
    suggestedName: suggestedName,
    pendingAudioPath: pendingAudioPath,
    intakeSession: intakeSession,
    // De herstelsleutel van het vervangen Nieuw-tabblad gaat mee naar het
    // documenttabblad — het slot blijft van dezelfde werkplek, precies wat
    // _placeDeckInTab doet door het tabblad zelf te hergebruiken.
    recoveryId: replacesWelcome ? current.recoveryId : null,
  );
  tab.documentNotifier!.serverFile = serverFile;
  if (replacesWelcome) {
    notifier._disposeTab(current);
    notifier._replacementState = state.copyWith(
      tabs: List<TabInfo>.from(state.tabs)..[state.clampedIndex] = tab,
    );
    return;
  }
  notifier._replacementState = state.copyWith(
    tabs: [...state.tabs, tab],
    selectedIndex: state.tabs.length,
  );
}

/// Bouwt (zonder te plaatsen) een documenttabblad met een herstelabonnement
/// dat wijzigingen bewaart en de kopie wist zodra het tabblad schoon is.
/// [recoveryId] hergebruikt de
/// sleutel van een bestaande herstelkopie (zie [TabsNotifier.restoreRecovered]);
/// zonder krijgt het tabblad een verse. De deck-tegenhanger is
/// [TabsNotifier._createTab].
TabInfo _createDocumentTab(
  TabsNotifier notifier,
  MarkdownDocument document, {
  String? filePath,
  String? recoveryId,
  String? projectPath,
  String? suggestedName,
  String? pendingAudioPath,
  FormIntakeSession? intakeSession,
  bool recovered = false,
}) {
  final id = notifier._nextId++;
  final key = recoveryId ?? _uuid.v4();
  final documentNotifier = DocumentNotifier(intakeSession: intakeSession)
    ..loadDocument(
      document,
      filePath: filePath,
      projectPath: projectPath,
      suggestedName: suggestedName,
      pendingAudioPath: pendingAudioPath,
      recovered: recovered,
    );
  // Een kopie met een voorgestelde naam bestaat nog nergens op schijf —
  // precies wat de dirty-stip en de herstelkopie zichtbaar maken (#2468).
  if (suggestedName != null) documentNotifier.markDirty();
  final tab = TabInfo(
    id: id,
    recoveryId: key,
    content: DocumentTabContent(documentNotifier),
  );
  final recovery = _DocumentRecovery(tab, documentNotifier, notifier._recovery);
  notifier._documentRecovery[id] = recovery;
  documentNotifier.onVisualEditPending = recovery.schedule;
  if (documentNotifier.currentState.isDirty) recovery.schedule();
  notifier._subs[id] = documentNotifier.stream.listen((st) {
    if (!notifier.mounted) return;
    if (st.isOpen && st.isDirty) {
      recovery.schedule();
    } else {
      recovery.discard();
    }
    // Zelfde tabfeit-poort als de deck-luisteraar hierboven (#2623).
    final fact = (tab.label, tab.isDirty, st.isOpen, st.filePath);
    if (fact == notifier._lastTabFacts[id]) return;
    notifier._lastTabFacts[id] = fact;
    notifier._replacementState = notifier.currentState.copyWith(
      tabs: List.from(notifier.currentState.tabs),
    );
  });
  return tab;
}

// ── Per-tab data ──────────────────────────────────────────────────────────────

/// De inhoud van een tabblad: óf een presentatie (deck) óf een document.
///
/// Sealed zodat elke plek die beide soorten moet behandelen dat expliciet en
/// exhaustief doet — de naad uit docs/design/DOCUMENT_MODE.md §2, waar deck en
/// document één substraat (opslag, herstel, dirty) delen zónder dat het
/// deck-model aan doorlopende tekst wordt opgedrongen. De gedeelde tab-velden
/// (id, herkomst, samenwerksessie) blijven op [TabInfo]; alleen de notifier(s)
/// verschillen per soort.
sealed class TabContent {
  const TabContent();

  MarkdownKind get kind;
}

/// Een presentatietabblad: het zware [DeckNotifier] (deck + ongedaan-historie)
/// plus de lichte [EditorNotifier] voor de per-dia editor.
class DeckTabContent extends TabContent {
  const DeckTabContent(this.deckNotifier, this.editorNotifier);

  final DeckNotifier deckNotifier;
  final EditorNotifier editorNotifier;

  @override
  MarkdownKind get kind => MarkdownKind.presentation;
}

/// Een documenttabblad: één [DocumentNotifier] over het platte `.md`. Geen
/// per-dia editor — een document is de bron zelf.
class DocumentTabContent extends TabContent {
  const DocumentTabContent(this.documentNotifier);

  final DocumentNotifier documentNotifier;

  @override
  MarkdownKind get kind => MarkdownKind.document;
}

class TabInfo {
  final int id;

  /// Stabiele sleutel voor het autosave-herstelbestand van dit tabblad.
  final String recoveryId;

  /// Wat dit tabblad bewerkt — een deck of een document. De rest van de
  /// tab-laag leest [content] (of de compat-getters hieronder).
  final TabContent content;

  /// Waar het deck in dit tabblad vandaan kwam, of `null` voor een nieuw of
  /// puur lokaal deck. Muteerbaar: wordt na het openen ingevuld en bij elke
  /// `state`-kopie hergebruikt.
  ///
  /// Eén veld, geen drie. Vroeger droeg een tabblad een `webdavOrigin`, een
  /// `s3Origin` en een `gitOrigin` naast elkaar met een opmerking erbij dat een
  /// deck er hooguit één zou hebben — maar niets handhaafde dat, dus een deck
  /// dat van WebDAV kwam en naar S3 werd weggeschreven droeg er twee. Sinds
  /// opslaan de herkomst volgt, moet die vraag één antwoord hebben.
  StorageOrigin? origin;

  OciServeEdit? get serverFile =>
      documentNotifier?.serverFile ?? deckNotifierOrNull?.serverFile;
  bool get canSave => serverFile?.canWrite ?? true;

  /// Herkomst voor de deelactie. De opslagmachtiging staat uitsluitend op de notifier.
  OciServeFileOrigin? ociServeOrigin;

  /// De herkomst als die van WebDAV komt, anders `null`. De backends werken met
  /// hun eigen type; deze accessors houden dat leesbaar zonder het ene veld op
  /// te geven. Iets toekennen vervangt een herkomst van een andere soort — dat
  /// is precies de bedoeling: het deck komt nu daarvandaan.
  WebdavOrigin? get webdavOrigin {
    final o = origin;
    return o is WebdavOrigin ? o : null;
  }

  set webdavOrigin(WebdavOrigin? value) {
    if (value != null || origin is WebdavOrigin) origin = value;
  }

  /// De herkomst als die uit een git-repository komt, anders `null`. Draagt
  /// naast de repo ook de `baseSha` waartegen dit werk is geschreven — dát is
  /// wat versiebeheer toevoegt boven de andere twee.
  GitOrigin? get gitOrigin {
    final o = origin;
    return o is GitOrigin ? o : null;
  }

  set gitOrigin(GitOrigin? value) {
    if (value != null || origin is GitOrigin) origin = value;
  }

  /// De herkomst als die uit een S3-bucket komt, anders `null`.
  S3Origin? get s3Origin {
    final o = origin;
    return o is S3Origin ? o : null;
  }

  set s3Origin(S3Origin? value) {
    if (value != null || origin is S3Origin) origin = value;
  }

  /// De actieve samenwerksessie van dit tabblad, of `null` wanneer het niet
  /// samenwerkt — wat elk tabblad vandaag is (COLLABORATION.md §5.7: "Store the
  /// active SessionRef on TabInfo"). De transportloze samenwerklaag onder
  /// `lib/collab/` staat op zichzelf; dit veld is de naad waar een genetwerkte
  /// fase (Matrix, §6) de live sessie aan een tabblad hangt. Muteerbaar zoals
  /// [origin]: na het starten ingevuld, bij het einde weer op `null`.
  CollabSession? collabSession;

  /// Immutable learning-session identity for an OciServe playback tab.
  /// Credentials and learner profile data never live here.
  LearningSessionRef? learningSession;

  TabInfo({
    required this.id,
    required this.recoveryId,
    required this.content,
    this.origin,
    this.learningSession,
  });

  /// Presentatie of document.
  MarkdownKind get kind => content.kind;

  /// Compat: de deck-notifier van dit tabblad. Gooit voor een documenttabblad —
  /// deck-only paden (dia's, git, S3, import) horen zo'n tab nooit te bereiken;
  /// de schil verbergt hun acties per soort. Soort-bewuste code leest [content],
  /// [documentNotifier] of [kind] in plaats van deze getter.
  DeckNotifier get deckNotifier => switch (content) {
    DeckTabContent(:final deckNotifier) => deckNotifier,
    DocumentTabContent() => throw StateError(
      'deckNotifier opgevraagd op een documenttabblad',
    ),
  };

  /// Compat, als [deckNotifier]: de per-dia editor-notifier. Documenttabbladen
  /// hebben er geen (een document is de bron zelf), dus dit gooit voor zo'n tab.
  EditorNotifier get editorNotifier => switch (content) {
    DeckTabContent(:final editorNotifier) => editorNotifier,
    DocumentTabContent() => throw StateError(
      'editorNotifier opgevraagd op een documenttabblad',
    ),
  };

  /// De document-notifier van dit tabblad, of `null` voor een presentatie.
  DocumentNotifier? get documentNotifier => switch (content) {
    DocumentTabContent(:final documentNotifier) => documentNotifier,
    DeckTabContent() => null,
  };

  /// De deck-notifier, of `null` voor een documenttabblad. Voor tab-brede lussen
  /// (geheugensweep, autosave) die over álle tabbladen lopen en niet mogen
  /// omvallen zodra er een documenttabblad tussen zit — anders dan [deckNotifier],
  /// dat bewust gooit op deck-only paden.
  DeckNotifier? get deckNotifierOrNull => switch (content) {
    DeckTabContent(:final deckNotifier) => deckNotifier,
    DocumentTabContent() => null,
  };

  /// Het bestandspad van dit tabblad, ongeacht de soort, of `null` als het niet
  /// (meer) is opgeslagen of de notifier al is opgeruimd. Voor soort-agnostische
  /// tab-logica zoals dubbele-open-detectie.
  String? get openFilePath => switch (content) {
    DeckTabContent(:final deckNotifier) =>
      deckNotifier.mounted ? deckNotifier.currentState.filePath : null,
    DocumentTabContent(:final documentNotifier) =>
      documentNotifier.mounted ? documentNotifier.currentState.filePath : null,
  };

  String get label =>
      serverFile?.name ??
      switch (content) {
        DeckTabContent(:final deckNotifier) => _deckTabLabel(deckNotifier),
        DocumentTabContent(:final documentNotifier) => _documentTabLabel(
          documentNotifier,
        ),
      };

  bool get isDirty => switch (content) {
    DeckTabContent(:final deckNotifier, :final editorNotifier) =>
      deckNotifier.mounted &&
          (deckNotifier.currentState.isDirty ||
              editorNotifier.currentState.hasMarkdownDraft),
    DocumentTabContent(:final documentNotifier) =>
      documentNotifier.mounted && documentNotifier.currentState.isDirty,
  };

  bool get isOpen => switch (content) {
    DeckTabContent(:final deckNotifier) =>
      deckNotifier.mounted && deckNotifier.currentState.isOpen,
    DocumentTabContent(:final documentNotifier) =>
      documentNotifier.mounted && documentNotifier.currentState.isOpen,
  };
}

/// Het opschrift van een presentatietabblad.
///
/// Rond het sluiten van een tab of het venster kan Riverpod de notifier al
/// hebben opgeruimd (de ProviderScope van de tab is dan ontmanteld) terwijl het
/// [TabInfo] nog één rebuild lang in beeld is. Lezen van een gedisposede
/// StateNotifier gooit; val dan terug op de neutrale [_newTabLabel]. Die volgt
/// de actieve taal en is geen kale literal — het is het eerste woord linksboven
/// in het venster (#576/#1251).
String _deckTabLabel(DeckNotifier deckNotifier) {
  if (!deckNotifier.mounted) return _newTabLabel;
  final st = deckNotifier.currentState;
  // A saved deck is identified by its file name — that is what the user
  // recognises, not the parsed first-slide title (which falls back to the
  // generic 'Presentatie').
  final path = st.filePath;
  if (path != null && path.isNotEmpty) {
    final name = p.basenameWithoutExtension(path);
    if (name.isNotEmpty) return name;
  }
  final deck = st.deck;
  return deck?.title.isNotEmpty == true ? deck!.title : _newTabLabel;
}

/// Het opschrift van een documenttabblad: de bestandsnaam, de voorgestelde
/// naam van een import of conversie (#2468), of [_newTabLabel] zolang het
/// document niet is opgeslagen (zelfde neutrale val als een deck).
String _documentTabLabel(DocumentNotifier documentNotifier) {
  if (!documentNotifier.mounted) return _newTabLabel;
  final st = documentNotifier.currentState;
  final path = st.filePath;
  if (path != null && path.isNotEmpty) {
    final name = p.basenameWithoutExtension(path);
    if (name.isNotEmpty) return name;
  }
  final suggested = st.suggestedName;
  if (suggested != null && suggested.trim().isNotEmpty) return suggested;
  return _newTabLabel;
}

// ── Tabs state ────────────────────────────────────────────────────────────────

class TabsState {
  final List<TabInfo> tabs;
  final int selectedIndex;

  const TabsState({required this.tabs, this.selectedIndex = 0});

  int get clampedIndex => selectedIndex.clamp(
    0,
    (tabs.length - 1).clamp(0, double.maxFinite.toInt()),
  );

  TabInfo? get current => tabs.isEmpty ? null : tabs[clampedIndex];

  bool get anyDirty => tabs.any((t) => t.isDirty);

  TabsState copyWith({List<TabInfo>? tabs, int? selectedIndex}) {
    return TabsState(
      tabs: tabs ?? this.tabs,
      selectedIndex: selectedIndex ?? this.selectedIndex,
    );
  }
}

/// Het opschrift van een tabblad zonder deck. Volgt de actieve interfacetaal
/// via [AppLocalizations.active] — niet de kale literal `'Nieuw'` die in alle
/// 31 talen Nederlands gaf (#576), en niet `const AppLocalizations(Locale('nl'))`,
/// waarvan de `Locale('nl')` een misleidend handvat is (#1251).
String get _newTabLabel => AppLocalizations.active.d('Nieuw');
