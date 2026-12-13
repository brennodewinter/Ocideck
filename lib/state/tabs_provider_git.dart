part of 'tabs_provider.dart';

/// Het open- én opslaan-pad van de git-opslag (§9.1–9.2). Apart bestand omdat
/// `tabs_provider` tegen de regelratchet aan zit; de extensie zit in dezelfde
/// library, dus de gedeelde security-poort blijft bereikbaar.
///
/// Opslaan schrijft rechtstreeks naar de forge; is er geen verbinding, dan gaat
/// de tekst naar de werkkopie ([DeckMirror]) en het deck in de wachtrij
/// ([Outbox]), die [flushGit] via de [SyncEngine] leegloopt zodra het kan (§8.5).
extension TabsNotifierGit on TabsNotifier {
  /// Standaardnaam van het markdown-bestand binnen een deckmap (§6).
  static const String deckFileName = 'deck.md';

  /// Open het deck in [deckDir] op [branch] read-only in het huidige tabblad.
  ///
  /// Volgt bewust dezelfde route als elk ander bytes-open: de `.md` gaat door
  /// [_gateAndParseContent] — de gedeelde `MarkdownSafetyScanner`-poort die ook
  /// een URL-import en een gesleept bestand passeren (P5). Een forge is niet
  /// vertrouwder dan WebDAV; ophalen is een import, geen zegen.
  ///
  /// Het tabblad krijgt geen `filePath`: er staat lokaal niets. Opslaan is dus
  /// een download, precies zoals bij een URL-import.
  ///
  /// Gooit [GitForgeException] bij een netwerk-, auth- of vormfout; die hoort de
  /// aanroeper te vertalen naar een melding.
  Future<OpenResult> openDeckFromGit(
    GitForge forge, {
    required GitRepoConfig config,
    required String deckDir,
    required String branch,

    /// De verbinding waar dit deck bij hoort. Reist mee de [GitOrigin] in, zodat
    /// een volgende opslag terug kan naar dezelfde opdrachtgever zonder opnieuw
    /// te vragen. Leeg is toegestaan: dan valt de app terug op het vergelijken
    /// van de configuratie.
    String connectionId = '',
  }) async {
    final deckName = GitRepoLayout.deckNameOf(deckDir);
    if (deckName == null) {
      throw const GitForgeException(
        GitForgeError.malformed,
        'Pad is geen deckmap volgens de repo-layout',
      );
    }

    // Eerst de sha, dan de inhoud: zo draagt de tab de commit waar dit werk
    // daadwerkelijk tegenaan is gelezen. Andersom zou er tussen beide een
    // commit kunnen landen en zou de baseSha nieuwer zijn dan de bytes.
    final baseSha = await forge.headSha(branch);
    final bytes = await forge.readBlob(branch, '$deckDir/$deckFileName');
    if (bytes.length > FileService.maxDeckMarkdownBytes) {
      return OpenResult.unreadable;
    }

    final DecodedUtf8 decoded;
    try {
      decoded = decodeUtf8KeepingBomFlag(bytes);
    } on FormatException catch (e) {
      logWarning('openDeckFromGit: deck.md is geen geldige UTF-8', e);
      return OpenResult.unreadable;
    }

    final label = '${config.slug} · $deckName';
    final gated = _gateAndParseContent(decoded, sourceName: label);
    final parsed = gated.deck;
    if (parsed == null) return gated.failure;
    if (!mounted) return OpenResult.unreadable;

    final Deck withAssets;
    try {
      withAssets = await _withRepoAssets(
        parsed,
        AssetPool(forge: forge, branch: branch),
        sourceName: label,
      );
    } on WebAssetBudgetExceeded catch (e) {
      logWarning('openDeckFromGit: webgeheugen vol', e);
      return _failOpen(_ref, mounted, OpenFailure.memoryBudgetExceeded);
    }
    final sidecars = await withRepoSidecars(
      withAssets,
      deckDir: deckDir,
      read: repoFileReaderFor(forge, branch),
    );
    final deck = sidecars.deck;
    if (!mounted) return OpenResult.unreadable;
    _reportMissingChartData(_ref, sidecars.missingChartData);

    await warmDeckAnalysisBeforePlace(this, deck);
    if (!mounted) return OpenResult.unreadable;
    _placeDeckInTab(this, deck, remoteOrigin: label);
    currentState.current?.gitOrigin = GitOrigin(
      config: config,
      branch: branch,
      deckDir: deckDir,
      baseSha: baseSha,
      connectionId: connectionId,
    );
    refreshTabs();
    return OpenResult.opened;
  }

  /// Open release-versie [tag] van het deck in [deckDir] **read-only** (§9.4).
  /// Leest `deck.md` op de tag-ref, door dezelfde import-poort (P5) als elk
  /// ander open, en zet géén [GitOrigin]: een uitgebrachte versie is een
  /// momentopname om te bekijken, geen doel om overheen op te slaan. Wie hem wil
  /// herzien takt er een nieuwe ronde vanaf (dat is de gewone save-flow).
  Future<OpenResult> openVersionFromGit(
    GitForge forge, {
    required GitRepoConfig config,
    required String deckDir,
    required String tag,
  }) async {
    final read = await readVersionDeck(
      forge,
      config: config,
      deckDir: deckDir,
      tag: tag,
    );
    final deck = read.deck;
    if (deck == null) return read.failure;
    if (!mounted) return OpenResult.unreadable;

    await warmDeckAnalysisBeforePlace(this, deck);
    if (!mounted) return OpenResult.unreadable;
    _placeDeckInTab(this, deck, remoteOrigin: read.label);
    refreshTabs();
    return OpenResult.opened;
  }

  /// Lees het deck van een uitgebrachte versie, zónder het in een tabblad te
  /// plaatsen — de leeskant onder [openVersionFromGit] en onder het vergelijken
  /// van twee versies (§9.5).
  ///
  /// Loopt door dezelfde fail-closed importpoort als elk ander open uit een
  /// forge (P5): een versie is niet vertrouwder omdat er een tag op zit. Bij een
  /// blokkade is `deck` null en vertelt `failure` waarom.
  Future<({Deck? deck, OpenResult failure, String label})> readVersionDeck(
    GitForge forge, {
    required GitRepoConfig config,
    required String deckDir,
    required String tag,
  }) async {
    final deckName = GitRepoLayout.deckNameOf(deckDir);
    if (deckName == null) {
      throw const GitForgeException(
        GitForgeError.malformed,
        'Pad is geen deckmap volgens de repo-layout',
      );
    }
    final version = GitRepoLayout.versionOfTag(tag, deckName) ?? tag;
    final label = '${config.slug} · $deckName · $version';

    final bytes = await forge.readBlob(tag, '$deckDir/$deckFileName');
    if (bytes.length > FileService.maxDeckMarkdownBytes) {
      return (deck: null, failure: OpenResult.unreadable, label: label);
    }
    final DecodedUtf8 decoded;
    try {
      decoded = decodeUtf8KeepingBomFlag(bytes);
    } on FormatException catch (e) {
      logWarning('readVersionDeck: deck.md is geen geldige UTF-8', e);
      return (deck: null, failure: OpenResult.unreadable, label: label);
    }

    final gated = _gateAndParseContent(decoded, sourceName: label);
    final parsed = gated.deck;
    if (parsed == null) {
      return (deck: null, failure: gated.failure, label: label);
    }
    if (!mounted) {
      return (deck: null, failure: OpenResult.unreadable, label: label);
    }

    final Deck withAssets;
    try {
      withAssets = await _withRepoAssets(
        parsed,
        AssetPool(forge: forge, branch: tag),
        sourceName: label,
      );
    } on WebAssetBudgetExceeded catch (e) {
      logWarning('readVersionDeck: webgeheugen vol', e);
      _failOpen(_ref, mounted, OpenFailure.memoryBudgetExceeded);
      return (deck: null, failure: OpenResult.unreadable, label: label);
    }
    // Ook een uitgebrachte versie draagt dezelfde lagen: anders vergelijk je
    // straks twee versies met lege grafieken en elke notitie als "toegevoegd".
    final sidecars = await withRepoSidecars(
      withAssets,
      deckDir: deckDir,
      read: repoFileReaderFor(forge, tag),
    );
    return (deck: sidecars.deck, failure: OpenResult.opened, label: label);
  }

  /// Haal de `repo:`-afbeeldingen van [deck] uit de pool en geef het deck terug
  /// met de slidepaden herschreven naar hun `mem:`-pad (§9.2).
  ///
  /// Zelfde kern als de pakket-import: bytes de [WebAssetStore] in, paden
  /// herschreven. Dat werkt op desktop én web, want die store is in-memory en
  /// niet web-only.
  ///
  /// De `repo:`-verwijzing gaat daarbij niet verloren waar het op aankomt: hij
  /// ís de hash van de inhoud, dus bij het terugschrijven (Fase 2) levert
  /// opnieuw hashen dezelfde verwijzing op en ziet `AssetPool.existing` dat de
  /// blob er al staat. Content-adressering maakt de heenweg omkeerbaar.
  ///
  /// Een asset die niet op te halen is of geen afbeelding blijkt wordt
  /// overgeslagen, niet fataal: het deck opent met een placeholder waar het
  /// plaatje hoort, net als een pakket met een kapotte verwijzing. Het hele deck
  /// weigeren omdat één plaatje ontbreekt zou een slechtere ruil zijn.
  Future<Deck> _withRepoAssets(
    Deck deck,
    AssetPool pool, {
    required String sourceName,
  }) => resolveRepoAssetsToMem(deck, pool, sourceName: sourceName);

  /// Schrijf het deck van het huidige tabblad terug naar [deckDir] op [branch]
  /// als één commit (§9.1). Publiceert net zo goed een nieuw deck: dan is er nog
  /// geen [GitOrigin] en wordt [GitForge.headSha] de basis.
  ///
  /// De afbeeldingen gaan naar de gedeelde pool en `deck.md` verwijst ernaar
  /// (zie [buildDeckRepoFiles]) — de exacte omkering van [openDeckFromGit]. Bij
  /// succes draagt het tabblad de nieuwe commit als [GitOrigin.baseSha], zodat de
  /// volgende opslag een non-fast-forward kan detecteren.
  ///
  /// Gooit [GitForgeException] bij een onbruikbare [deckDir] (programmeerfout van
  /// de aanroeper). Netwerk-, auth- en conflict-uitkomsten komen als
  /// [GitSaveResult] terug — die hoort de UI te vertalen naar een melding.
  ///
  /// Krijgt het een [mirror] én een [outbox] mee, dan is verbinding kwijt geen
  /// verloren werk: bij een netwerkfout gaat de tekst naar de werkkopie en komt
  /// het deck in de wachtrij, die bij de volgende synchronisatie leegloopt (P2,
  /// §8.5). Zonder die twee is het pad online-only.
  /// De bestanden die deze opslag naar de repo schrijft.
  ///
  /// Gaat het netwerk op: `AssetPool.existing` vraagt de forge welke blobs er al
  /// staan. Dat is de reden dat de aanroeper hem in een `try` zet — stond deze
  /// stap erbuiten, dan vloog een netwerkfout langs de afhandeling heen en kwam
  /// het werk nooit in de wachtrij, precies het geval waarvoor die bestaat. En
  /// dat trof élk uit git geopend deck, want [_withRepoAssets] zet bij het
  /// openen alle verwijzingen om naar `mem:`, dus de pool wordt altijd geraadpleegd.
  ///
  /// Een uit git geopend deck houdt zijn afbeeldingen als `mem:` op élk platform;
  /// [ImageService.readSlideImageBytes] leest `mem:` alleen op web. Dus `mem:`
  /// eerst zelf, en pas daarna het bestandspad-pad. De pool leest van [branch]:
  /// de werkbranch takt daarvan af en deelt dus zijn boom, en daarmee de blobs.
  Future<RepoDeckFiles> _repoFilesFor(
    Deck deck,
    GitForge forge, {
    required String branch,
    required String deckDir,
  }) {
    return buildDeckRepoFiles(
      deck,
      md: _md,
      pool: AssetPool(forge: forge, branch: branch),
      deckDir: deckDir,
      resolveBytes: repoAssetBytes(deck.projectPath),
      read: repoFileReaderFor(forge, branch),
      scanAssetRights: _ref.read(assetRightsModuleEnabledProvider),
    );
  }

  /// Parkeert het werk in de wachtrij wanneer [e] een offline-fout is en er een
  /// wachtrij ís; anders null, en dan hoort de aanroeper de fout te laten staan.
  ///
  /// Verbinding kwijt is uitstel, geen mislukking (§8.5). Naast [network] telt
  /// ook [unknownHost] als offline: een op zichzelf correcte server-URL lost
  /// óók niet op zodra de machine geen netwerk heeft (`InternetAddress.lookup`
  /// mislukt → unknownHost, zie `NetGuard.resolveConfigured`). Auth-, forbidden-
  /// en vormfouten zijn géén uitstel: opnieuw proberen lost die niet op.
  Future<GitSaveResult?> _queueIfOffline(
    GitForgeException e,
    DeckMirror? mirror,
    Outbox? outbox,
    ({
      Deck deck,
      String deckDir,
      String branch,
      String message,
      String baseSha,
      String? forkFrom,
    })
    queue, {
    List<String> warnings = const [],
  }) {
    final offlineEligible =
        e.kind == GitForgeError.network || e.kind == GitForgeError.unknownHost;
    if (!offlineEligible || mirror == null || outbox == null) {
      return Future.value(null);
    }
    return _queueGitSave(
      mirror,
      outbox,
      deck: queue.deck,
      deckDir: queue.deckDir,
      branch: queue.branch,
      message: queue.message,
      baseSha: queue.baseSha,
      forkFrom: queue.forkFrom,
      warnings: warnings,
    );
  }

  Future<GitSaveResult> saveToGit(
    GitForge forge, {
    required GitRepoConfig config,
    required String deckDir,
    required String branch,
    required String message,
    DeckMirror? mirror,
    Outbox? outbox,

    /// De verbinding waar dit deck bij hoort. Reist mee de [GitOrigin] in, zodat
    /// een volgende opslag terug kan naar dezelfde opdrachtgever zonder opnieuw
    /// te vragen. Leeg is toegestaan: dan valt de app terug op het vergelijken
    /// van de configuratie.
    String connectionId = '',
    DateTime? now,
  }) async {
    final deckName = GitRepoLayout.deckNameOf(deckDir);
    if (deckName == null) {
      throw const GitForgeException(
        GitForgeError.malformed,
        'Pad is geen deckmap volgens de repo-layout',
      );
    }
    // Vóór het eerste wachtpunt vastzetten — zie [_mergeOnConflict] voor waarom.
    final tab = currentState.current;
    final deck = tab?.deckNotifier.currentState.deck;
    if (deck == null) return const GitSaveResult(status: GitSaveStatus.failed);

    // De zegelweigering die hier stond is ingetrokken (#541): git is een
    // bestandssysteem, geen enforcer — het zegel reist als sidecar mee (D13).

    // Welke branch dit wordt, en of we ervan aftakken: zie [workBranchFor].
    final origin = tab?.gitOrigin;
    final round = workBranchFor(
      origin: origin,
      config: config,
      deckDir: deckDir,
      deckName: deckName,
      branch: branch,
      now: now,
    );
    final workBranch = round.workBranch;
    final forkFrom = round.forkFrom;
    final midRound = round.midRound;

    // Een uit-git-geopend deck houdt zijn afbeeldingen als mem: op élk platform
    // (zie [_withRepoAssets]); [ImageService.readSlideImageBytes] leest mem:
    // alleen op web. Dus mem: eerst zelf, en pas daarna het bestandspad-pad. De
    // pool leest van [branch]: de werkbranch takt daarvan af en deelt dus zijn
    // boom, dus dezelfde blobs.
    // Wat het parkeren nodig heeft; het pad komt tweemaal langs.
    final queue = (
      deck: deck,
      deckDir: deckDir,
      branch: workBranch,
      message: message,
      baseSha: round.baseSha,
      forkFrom: forkFrom,
    );
    final RepoDeckFiles files;
    try {
      files = await _repoFilesFor(
        deck,
        forge,
        branch: branch,
        deckDir: deckDir,
      );
    } on GitForgeException catch (e) {
      // Het bouwen gaat zélf het netwerk op; zie [_repoFilesFor].
      final queued = await _queueIfOffline(e, mirror, outbox, queue);
      if (queued != null) return queued;
      rethrow;
    }

    try {
      final resolved = await roundBaseSha(
        forge,
        midRound: midRound,
        roundBase: round.baseSha,
        workBranch: workBranch,
        branch: branch,
      );
      final baseSha = resolved.baseSha;
      if (baseSha == null) {
        return GitSaveResult(
          status: GitSaveStatus.conflict,
          message: resolved.blocked,
          warnings: files.warnings,
        );
      }

      await forge.checkDeckNameForCommit(
        baseSha.isEmpty ? workBranch : baseSha,
        deckDir,
      );
      final result = await forge.commitFiles(
        branch: workBranch,
        message: message,
        upserts: files.upserts,
        deletes: files.deletes,
        baseSha: baseSha,
      );
      tab?.gitOrigin = GitOrigin(
        config: config,
        branch: workBranch,
        deckDir: deckDir,
        baseSha: result.sha,
        connectionId: connectionId,
      );
      refreshTabs();
      return GitSaveResult(
        status: GitSaveStatus.committed,
        sha: result.sha,
        warnings: files.warnings,
      );
    } on GitConflictException catch (e) {
      // Geen fout maar een uitkomst: iemand anders verzette de branch. Probeer
      // samen te voegen in plaats van de gebruiker terug te sturen met "herlaad
      // maar" (§8.6). Lukt dat niet, dan is het alsnog een conflict — maar het
      // werk is nooit weg.
      return _mergeOnConflict(
        forge,
        tab: tab,
        config: config,
        deckDir: deckDir,
        branch: workBranch,
        baseSha: round.baseSha,
        ours: deck,
        message: message,
        fallback: e.message,
        warnings: files.warnings,
        connectionId: connectionId,
      );
    } on GitForgeException catch (e) {
      // Verbinding kwijt is uitstel, geen mislukking: parkeer het werk als er
      // een wachtrij is (§8.5). De werkbranch bestaat dan misschien nog niet —
      // [forkFrom] reist mee zodat het flushen hem alsnog aanmaakt (D3). Auth- of
      // vormfouten blijven een echte mislukking; opnieuw proberen lost ze niet op.
      final queued = await _queueIfOffline(
        e,
        mirror,
        outbox,
        queue,
        warnings: files.warnings,
      );
      if (queued != null) return queued;
      logWarning('saveToGit: ${logName(deckDir)} niet opgeslagen', e);
      return GitSaveResult(
        status: GitSaveStatus.failed,
        message: e.message,
        warnings: files.warnings,
      );
    }
  }

  /// Een opslag botste: iemand anders verzette de branch sinds wij hem lazen.
  /// Voeg de twee samen in plaats van de gebruiker terug te sturen (§8.6).
  ///
  /// Drie punten: [baseSha] is de gemeenschappelijke voorouder (waar wij op
  /// begonnen), de branchkop is wat de ander ervan maakte, en [ours] is wat er
  /// in de editor staat. Wat de merge zelf kan beslissen beslist hij; de rest
  /// komt als [SlideConflict] terug.
  ///
  /// Hoe het afloopt, loopt het tabblad hoe dan ook bij naar hún staat als
  /// nieuwe basis: of de merge nu schoon was of niet, de volgende opslag botst
  /// niet meer op ditzelfde punt. Bij een schone merge slaat hij meteen door
  /// (de melding vertelt wat er van de ander bij kwam); bij een conflict blijft
  /// het samengevoegde deck in het tabblad staan met ónze kant voorop, zodat de
  /// gebruiker kan kiezen en daarna gewoon opnieuw opslaat.
  Future<GitSaveResult> _mergeOnConflict(
    GitForge forge, {

    /// Het tabblad waar dit deck in staat, vastgezet vóór het eerste wachtpunt.
    ///
    /// Een commit gaat over het netwerk en duurt; wisselt de gebruiker
    /// ondertussen van tabblad, dan wijst `currentState.current` daarna een
    /// ánder deck aan en landt de nieuwe [GitOrigin] — of, hier, een
    /// samengevoegd deck — bij het verkeerde tabblad. Dat tabblad committeert
    /// bij de volgende opslag zijn eigen inhoud over de deckmap van dit deck
    /// heen. [saveToWebdav] en [saveToS3] krijgen hun tabblad niet voor niets
    /// als parameter mee; het git-pad was de uitzondering.
    required TabInfo? tab,
    required GitRepoConfig config,
    required String deckDir,
    required String branch,
    required String baseSha,
    required Deck ours,
    required String message,
    required String fallback,
    required List<String> warnings,
    String connectionId = '',
  }) async {
    try {
      final outcome = await mergeIntoRemote(
        forge,
        deckDir: deckDir,
        branch: branch,
        baseSha: baseSha,
        ours: ours,
        message: message,
        md: _md,
        // Hun helper, niet nog een zesde kopie van dezelfde regel.
        resolveBytesFor: (merged) => repoAssetBytes(merged.projectPath),
        readDeckAt: (ref) async => (await readVersionDeck(
          forge,
          config: config,
          deckDir: deckDir,
          tag: ref,
        )).deck,
      );
      final merge = outcome.merge;
      if (merge == null) {
        // Geen voorouder, of een kant die niet door de poort kwam.
        return GitSaveResult(
          status: GitSaveStatus.conflict,
          message: fallback,
          warnings: warnings,
        );
      }
      if (!mounted) {
        return GitSaveResult(status: GitSaveStatus.failed, warnings: warnings);
      }

      final landedSha = outcome.sha;
      // Het samengevoegde deck ín het tabblad, met hún kop als nieuwe basis —
      // ook bij botsingen. De gebruiker kijkt vanaf nu naar een deck dat tegen
      // die kop is samengevoegd; bleef de oude basis staan, dan botste zijn
      // volgende opslag tegen een voorouder die hij allang voorbij is.
      tab?.deckNotifier.loadDeck(merge.merged);
      tab?.gitOrigin = GitOrigin(
        config: config,
        branch: branch,
        deckDir: deckDir,
        baseSha: landedSha ?? outcome.head ?? baseSha,
        connectionId: connectionId,
      );
      refreshTabs();

      if (landedSha == null) {
        // Botsingen die de gebruiker moet beslechten; opslaan gebeurt daarna
        // gewoon opnieuw.
        return GitSaveResult(
          status: GitSaveStatus.conflict,
          conflicts: merge.conflicts,
          warnings: warnings,
        );
      }

      // Schoon samengevoegd én geland; melden wat er van de ander bij kwam.
      return GitSaveResult(
        status: GitSaveStatus.merged,
        sha: landedSha,
        warnings: [...warnings, ...outcome.warnings],
      );
    } on GitConflictException {
      // De branch bewoog opnieuw terwijl we aan het samenvoegen waren.
      return GitSaveResult(
        status: GitSaveStatus.conflict,
        message: fallback,
        warnings: warnings,
      );
    } on GitForgeException catch (e) {
      logWarning('_mergeOnConflict: samenvoegen mislukt', e);
      return GitSaveResult(
        status: GitSaveStatus.conflict,
        message: e.message,
        warnings: warnings,
      );
    }
  }

  /// Parkeer een opslag in de wachtrij en vertaal de uitkomst naar wat de
  /// gebruiker te zien krijgt.
  ///
  /// Het werk zelf — de tekst naar de werkkopie, de intentie naar de outbox —
  /// staat in [queueDeckSave]. Hier blijft alleen wat werkelijk toestand is: de
  /// wachtrijteller ongeldig maken zodat de badge meebeweegt, en de
  /// waarschuwingen meegeven die bij dit ene opslagverzoek horen.
  Future<GitSaveResult> _queueGitSave(
    DeckMirror mirror,
    Outbox outbox, {
    required Deck deck,
    required String deckDir,
    required String branch,
    required String message,
    required String baseSha,
    required List<String> warnings,
    String? forkFrom,
  }) async {
    final result = await queueDeckSave(
      mirror,
      outbox,
      deck: deck,
      deckDir: deckDir,
      branch: branch,
      message: message,
      baseSha: baseSha,
      md: _md,
      forkFrom: forkFrom,
    );
    if (!result.queued) {
      return GitSaveResult(
        status: GitSaveStatus.failed,
        message: result.refusal,
      );
    }
    _ref.invalidate(gitQueueCountProvider);
    return GitSaveResult(status: GitSaveStatus.queued, warnings: warnings);
  }

  /// Loop de wachtrij leeg tegen de forge (§8.5) en werk de basis bij van elk
  /// open tabblad waarvan het deck landde, zodat een volgende opslag daar niet
  /// meteen op een conflict loopt. Poolt onderweg de offline toegevoegde
  /// afbeeldingen. Geeft per deck terug hoe het afliep.
  Future<List<SyncOutcome>> flushGit(
    SyncEngine engine,
    GitRepoConfig config,
  ) async {
    final outcomes = await engine.flush(
      prepare: (commit, stored) =>
          poolPendingDeck(engine.forge, commit, stored, md: _md),
    );
    var changed = false;
    for (final outcome in outcomes) {
      if (outcome.sha == null) continue;
      for (final tab in currentState.tabs) {
        final origin = tab.gitOrigin;
        if (origin != null &&
            origin.matchesRepo(config) &&
            origin.deckDir == outcome.deckDir) {
          tab.gitOrigin = origin.copyWith(baseSha: outcome.sha);
          changed = true;
        }
      }
    }
    if (changed) refreshTabs();
    return outcomes;
  }
}

/// Hoe een [TabsNotifierGit.saveToGit] afliep.
enum GitSaveStatus {
  /// Gecommit; [GitSaveResult.sha] is de nieuwe basis.
  committed,

  /// Geen verbinding: de tekst staat in de werkkopie en het deck in de
  /// wachtrij, en gaat mee bij de volgende synchronisatie (§8.5).
  queued,

  /// Iemand anders verzette de branch én de twee waren niet vanzelf samen te
  /// voegen. [GitSaveResult.conflicts] vertelt per slide wat er botst; het
  /// tabblad draagt intussen het samengevoegde deck met ónze kant voorop.
  conflict,

  /// Iemand anders had de branch verzet, maar de twee bewerkingen vielen samen
  /// te voegen — dat is gebeurd en meteen gecommit (§8.6).
  merged,

  /// Native: lokaal gecommit (duurzaam), maar publiceren naar de forge lukte
  /// niet om een reden die zichzelf niet oplost (token, rechten, certificaat).
  /// Anders dan [queued] gaat dit niet vanzelf mee — de gebruiker moet iets
  /// verhelpen. [GitSaveResult.pushError] draagt de reden voor de melding.
  pushFailed,

  /// Auth of forge deed het niet — of er was geen deck om op te slaan.
  failed,
}

class GitSaveResult {
  final GitSaveStatus status;

  /// De nieuwe commit-sha bij [GitSaveStatus.committed].
  final String? sha;

  /// Uitlegbare tekst bij [GitSaveStatus.conflict] en [GitSaveStatus.failed].
  final String? message;

  /// Bij [GitSaveStatus.pushFailed]: waaróm publiceren mislukte, zodat de UI de
  /// verhelpbare reden kan tonen naast de geruststelling dat het werk lokaal
  /// bewaard is.
  final GitForgeException? pushError;

  /// Verwijzingen die niet mee-gecommit zijn: onleesbaar, zonder bruikbare
  /// extensie of buiten het project (zie `poolAsset` in
  /// deck_repo_serializer.dart). Het deck sloeg wel op; de UI meldt dat niet
  /// alles meekon. Media als soort reist gewoon mee.
  final List<String> warnings;

  /// Bij [GitSaveStatus.conflict]: de slides waar beide kanten iets anders mee
  /// deden. Leeg wanneer er niet eens een driewegs-merge geprobeerd kon worden.
  final List<SlideConflict> conflicts;

  const GitSaveResult({
    required this.status,
    this.sha,
    this.message,
    this.pushError,
    this.warnings = const [],
    this.conflicts = const [],
  });
}

/// Meld de grafiekbronnen die niet te lezen waren.
///
/// Een grafiek zonder cijfers tekent leeg in plaats van het openen te laten
/// mislukken — dezelfde ruil als op schijf — maar dan hoort er wel iemand iets
/// te zeggen. Drie openpaden doen precies dit, dus staat het hier één keer, en
/// bewust búiten [TabsNotifier]: die klasse zit tegen haar plafond.
void _reportMissingChartData(Ref ref, List<String> missing) {
  if (missing.isEmpty) return;
  ref.read(chartDataWarningProvider.notifier).state = ChartDataWarning(missing);
}
