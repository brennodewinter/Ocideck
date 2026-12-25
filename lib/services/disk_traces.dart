import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb, mapEquals;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/storage_connection.dart';
import '../utils/private_file_system.dart';
import '../utils/log.dart';
import 'asset_staging.dart';
import 'git/draft_store_web.dart' show PrefsDraftStore;
import 'git/outbox.dart';

part 'git/local_draft_snapshot.dart';

/// Wat er van OciDeck op déze schijf achterblijft, en hoe je het weghaalt.
///
/// Eén plek, omdat de lijst anders niet klopt. Elke voorziening die iets
/// wegschrijft — de werkkopie van een repo, een geïmporteerd logo, de zandbak
/// waarin `git` draait — koos zijn eigen map, en niemand hield bij wat er dan
/// weer weg moest. Het gevolg was een belofte in `docs/PRIVACY.md` die de code
/// niet waarmaakte: een verbinding verwijderen liet de volledige repo-inhoud
/// mét historie gewoon staan.
///
/// De opruimacties zijn stuk voor stuk *best effort*: een map die niet weg wil
/// levert een logregel op, nooit een uitzondering. Opruimen mag het werk van de
/// gebruiker niet in de weg zitten.
class DiskTraces {
  /// Tests injecteren mappen; in productie komen ze van `path_provider` — zelfde
  /// patroon als `RecoveryService(baseDir:)`.
  DiskTraces({Directory? supportDir, Directory? tempDir})
    : _resolveSupport = supportDir != null
          ? (() async => supportDir)
          : _defaultSupport,
      _resolveTemp = tempDir != null ? (() async => tempDir) : _defaultTemp;

  final Future<Directory?> Function() _resolveSupport;
  final Future<Directory?> Function() _resolveTemp;

  /// De submap van de app-supportmap waarin een native clone terechtkomt.
  static const cloneDirName = 'git_clone';

  /// De submap waarin de werkkopie (draft store) van een repo staat.
  static const mirrorDirName = 'git_mirror';

  /// De submap waarin logo's van geïmporteerde stijlprofielen belanden.
  static const styleLogosDirName = 'style_logos';

  /// De submap met de logbestanden (zie `services/diagnostics/log_file.dart`).
  static const logsDirName = 'logs';

  /// De lege map die `git` als HOME krijgt (zie `GitCli`). Staat in de
  /// tijdelijke map van het OS, niet onder app-support.
  static const gitSandboxDirName = 'ocideck_git_sandbox';

  Future<Directory?> _support() => _resolveSupport();

  Future<Directory?> _temp() => _resolveTemp();

  static Future<Directory?> _defaultSupport() async {
    if (kIsWeb) return null;
    try {
      return await getApplicationSupportDirectory();
    } catch (e) {
      logWarning('DiskTraces: app-supportmap niet beschikbaar', e);
      return null;
    }
  }

  static Future<Directory?> _defaultTemp() async {
    if (kIsWeb) return null;
    try {
      return await getTemporaryDirectory();
    } catch (e) {
      logWarning('DiskTraces: tijdelijke map niet beschikbaar', e);
      return null;
    }
  }

  String _version(SharedPreferences prefs, String key) =>
      sha256.convert(utf8.encode(prefs.getString(key)!)).toString();

  /// Ook een losse werkkopie of onleesbare opdracht kan uniek werk zijn.
  Future<PendingGitWork> pendingGitWorkFor(String slug) async {
    return _pendingGitWorkFor(slug, await _support());
  }

  Future<PendingGitWork> _pendingGitWorkFor(
    String slug,
    Directory? support,
  ) async {
    if (slug.isEmpty ||
        slug == '.' ||
        slug == '..' ||
        RegExp(r'[:/\\]').hasMatch(slug)) {
      throw ArgumentError('Ongeldige Git-werkmap');
    }
    if (support == null && !kIsWeb) {
      throw const FileSystemException('App-map niet beschikbaar');
    }
    final local = support == null
        ? null
        : await _LocalDraftSnapshot.read(support, slug);
    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) await prefs.reload();
    final queue = Outbox(scope: slug, prefs: prefs);
    final drafts = PrefsDraftStore(scope: slug, prefs: prefs);
    final commits = await queue.pending();
    final extra = {
      ...?local?.decks,
      ...queue.corruptDeckDirs,
      ...await drafts.storedDeckDirs(),
    }..removeAll(commits.map((commit) => commit.deckDir));
    // Een bevestiging geldt alleen voor de versies die toen zichtbaar waren.
    // Bewaar geen concepttekst in de bevestiging.
    final versions = {
      for (final key in _gitKeys(prefs))
        if (key.startsWith('git_outbox::$slug::') ||
            key.startsWith('git_draft::$slug::'))
          key: _version(prefs, key),
    };
    return PendingGitWork._(commits, extra, versions, local);
  }

  /// Ruim alles op wat [connection] op dit apparaat heeft achtergelaten.
  ///
  /// Geef de gebruiker eerst de gelegenheid om wachtend werk te behouden.
  /// Met [confirmedGitWork] geldt de toestemming alleen voor de versies die
  /// toen zichtbaar waren. [discardPendingWork] geldt voor de huidige stand.
  ///
  /// Een lokale verbinding wijst naar een map van de gebruiker zélf. Daar blijft
  /// dit vanaf: "verbinding verwijderen" betekent "uit de lijst", niet "gooi
  /// mijn presentaties weg".
  ///
  /// Het geheim in de sleutelbos blijft ook staan — dat hoort bij het account en
  /// niet bij deze ene verbinding, en een tweede verbinding naar dezelfde server
  /// heeft het nog nodig. Dat staat zo in `docs/PRIVACY.md`.
  Future<TraceRemoval> removeTracesOf(
    StorageConnection connection, {
    bool discardPendingWork = false,
    PendingGitWork? confirmedGitWork,
  }) async {
    if (connection is! GitConnection) return const TraceRemoval.nothingToDo();
    return removeGitTraces(
      connection.repo.storageSlug,
      discardPendingWork: discardPendingWork,
      confirmedGitWork: confirmedGitWork,
    );
  }

  /// De opruiming voor één repo, op zijn `storageSlug`.
  Future<TraceRemoval> removeGitTraces(
    String slug, {
    bool discardPendingWork = false,
    PendingGitWork? confirmedGitWork,
  }) async {
    if (slug.isEmpty) return const TraceRemoval.nothingToDo();
    try {
      // Instellingen geeft de daadwerkelijk getoonde versies door. Bij
      // rechtstreeks weggooien geldt de stand bij de aanroep als grens.
      final approved =
          confirmedGitWork ??
          (discardPendingWork ? await pendingGitWorkFor(slug) : null);
      return await _removeGitCopy(slug, approved);
    } catch (error) {
      // SharedPreferences wijzigt de cache al vóór de backend antwoordt.
      // Een volgende poging moet het werk dat bleef staan weer kunnen zien.
      logWarning('DiskTraces: Git-opruiming onvolledig', error.runtimeType);
      try {
        await (await SharedPreferences.getInstance()).reload();
      } catch (reloadError) {
        logWarning('DiskTraces: herladen mislukt', reloadError.runtimeType);
      }
      return const TraceRemoval(cleanupIncomplete: true);
    }
  }

  Future<TraceRemoval> _removeGitCopy(
    String slug,
    PendingGitWork? approved,
  ) async {
    final support = await _support();
    // Vergelijk de inhoud bij het opslaan met de getoonde versies.
    final current = await _pendingGitWorkFor(slug, support);
    if (current.isNotEmpty && (approved == null || !approved.covers(current))) {
      return TraceRemoval(
        refusedPendingCommits: current.commits.length,
        refusedOtherDecks: current.otherDecks.length,
      );
    }
    final removed = <String>[];
    if (support != null) {
      final clone = await _gitDirectory(support, cloneDirName, slug);
      final local = current._local;
      if (local != null) {
        await local.remove();
        removed.add(local.root.path);
      }
      if (clone != null) {
        if (!await _deleteDir(clone)) {
          return TraceRemoval(removedPaths: removed, cleanupIncomplete: true);
        }
        removed.add(clone.path);
      }
    }
    if (approved == null) {
      final latest = await _pendingGitWorkFor(slug, support);
      return TraceRemoval(
        removedPaths: removed,
        cleanupIncomplete: latest.isNotEmpty,
      );
    }
    final prefs = await SharedPreferences.getInstance();
    // Wis alleen de goedgekeurde sleutels. Eerst de opdrachten zodat een
    // geweigerde opdrachtverwijdering de bijbehorende tekst intact laat.
    var commands = 0;
    var drafts = 0;
    for (final prefix in ['git_outbox::', 'git_draft::']) {
      for (final entry in current._versions.entries) {
        final key = entry.key;
        if (!key.startsWith(prefix)) continue;
        if (kIsWeb) await prefs.reload();
        if (!prefs.containsKey(key)) continue;
        if (_version(prefs, key) != entry.value || !await prefs.remove(key)) {
          throw StateError('Git-werk gewijzigd of niet verwijderd');
        }
        if (prefix == 'git_outbox::') {
          commands++;
        } else {
          drafts++;
        }
      }
    }
    // Controleer ook de feitelijke opslag, buiten de geheugen-cache om.
    if (!kIsWeb) await prefs.reload();
    if ((await pendingGitWorkFor(slug)).isNotEmpty) {
      return TraceRemoval(removedPaths: removed, cleanupIncomplete: true);
    }
    return TraceRemoval(
      removedPaths: removed,
      removedOutboxKeys: commands,
      removedDraftKeys: drafts,
    );
  }

  /// Gooi precies deze logo's weg — de bestanden waar zojuist het laatste
  /// stijlprofiel van af is gehaald.
  ///
  /// De nauwkeurige helft van het opruimen: de aanroeper wéét welke paden er uit
  /// zijn lijst zijn verdwenen. Paden buiten `style_logos/` worden genegeerd,
  /// want een logo kan ook gewoon in de projectmap van de gebruiker liggen en
  /// dat is niet van ons.
  Future<int> removeStyleLogos(Iterable<String> paths) async {
    if (kIsWeb) return 0;
    final support = await _support();
    if (support == null) return 0;
    final root = p.join(support.path, styleLogosDirName);
    var removed = 0;
    for (final raw in paths) {
      final path = p.normalize(raw.trim());
      if (path.isEmpty || !p.isWithin(root, path)) continue;
      try {
        final file = File(path);
        if (file.existsSync()) {
          file.deleteSync();
          removed++;
        }
      } catch (e) {
        logWarning('DiskTraces: logo niet verwijderd', e);
      }
    }
    return removed;
  }

  /// Hoe lang een niet-aangehaald logo mag blijven liggen voordat de veger hem
  /// meeneemt.
  ///
  /// De veger is de grove helft van het opruimen en draait bij het opstarten,
  /// met de profielenlijst van dít venster. Draait er een tweede venster dat
  /// zojuist een stijl heeft geïmporteerd, dan staat dat logo nog niet in de
  /// lijst die hier binnenkomt. De ondergrens maakt dat onschadelijk: een vers
  /// bestand blijft altijd staan, hoe de twee vensters ook uit de pas lopen.
  static const orphanLogoGrace = Duration(days: 7);

  /// Gooi logo's weg die bij geen enkel bewaard stijlprofiel meer horen.
  ///
  /// [referenced] zijn de `logoPath`-waarden van de profielen die de gebruiker
  /// nú heeft. Een profiel verwijderen liet zijn logo achter, en dat kan het
  /// bedrijfslogo van een opdrachtgever zijn — een bestand dat verraadt voor wie
  /// er gewerkt is, lang nadat de klus voorbij is.
  ///
  /// De vergelijking gaat over paden en niet over namen: twee profielen mogen
  /// dezelfde naam dragen, hun logo's hebben altijd een eigen uuid.
  Future<int> pruneOrphanStyleLogos(
    Iterable<String> referenced, {
    Duration? minAge,
  }) async {
    if (kIsWeb) return 0;
    final support = await _support();
    if (support == null) return 0;
    final grace = minAge ?? orphanLogoGrace;
    final keep = {
      for (final path in referenced)
        if (path.trim().isNotEmpty) p.normalize(path.trim()),
    };
    final dir = Directory(p.join(support.path, styleLogosDirName));
    if (!dir.existsSync()) return 0;
    final now = DateTime.now();
    var removed = 0;
    try {
      for (final entry in dir.listSync()) {
        if (entry is! File) continue;
        if (keep.contains(p.normalize(entry.path))) continue;
        try {
          if (now.difference(entry.statSync().modified) <= grace) continue;
          entry.deleteSync();
          removed++;
        } catch (e) {
          logWarning('DiskTraces: verweesd logo niet verwijderd', e);
        }
      }
    } catch (e) {
      logWarning('DiskTraces: style_logos niet doorlopen', e);
    }
    return removed;
  }

  /// Gooi de git-zandbak weg.
  ///
  /// `GitCli` geeft `git` een lege map als HOME zodat de configuratie en de
  /// hooks van de gebruiker buiten spel staan. Die map bleef daarna staan, met
  /// wat `git` er zelf in achterliet. Bij het opstarten is er zeker geen `git`
  /// van ons aan het werk, dus dat is het veilige moment om hem op te ruimen.
  Future<bool> clearGitSandbox() async {
    if (kIsWeb) return false;
    final temp = await _temp();
    if (temp == null) return false;
    return _deleteDir(Directory(p.join(temp.path, gitSandboxDirName)));
  }

  /// Zet de mappen waar OciDeck schrijft op "alleen de eigenaar".
  ///
  /// `docs/PRIVACY.md` zegt over de herstelbestanden dat ze niet versleuteld
  /// zijn en leunen op de accountbescherming van het besturingssysteem. Op macOS
  /// klopt dat vanzelf — `~/Library` staat op 0700 en `$TMPDIR` is per gebruiker.
  /// Op Linux niet: `getApplicationSupportDirectory()` en de stagingmap in `/tmp`
  /// worden met de gewone umask aangemaakt, en dan kan elke andere lokale
  /// gebruiker de deckinhoud en de foto's van een niet-opgeslagen presentatie
  /// gewoon lezen. Dan is de tekst in de documentatie onwaar, en dát is het
  /// probleem — niet dat er geen versleuteling is.
  ///
  /// Voer de beperking op Linux best effort uit, buiten het opstartpad.
  Future<int> restrictToOwner() async {
    if (kIsWeb || !Platform.isLinux) return 0;
    final staging = AssetStaging.rootPath;
    final dirs = <Directory?>[
      await _support(),
      if (staging != null) Directory(staging),
    ];
    var hardened = 0;
    for (final dir in dirs) {
      if (dir == null || !await dir.exists()) continue;
      try {
        if (await restrictLinuxDirectory(dir)) hardened++;
      } catch (e) {
        logWarning('DiskTraces: map niet op eigenaar-alleen gezet', e);
      }
    }
    return hardened;
  }

  /// Alleen voor inventarisatie. De stores zelf beheren hun eigen sleutels.
  Iterable<String> _gitKeys(SharedPreferences prefs) => prefs.getKeys().where(
    (key) => key.startsWith('git_outbox::') || key.startsWith('git_draft::'),
  );

  Iterable<String> _gitDeckKeys(SharedPreferences prefs) =>
      _gitKeys(prefs).map((key) => key.substring(key.indexOf('::') + 2));

  /// Tel ieder deck één keer, ook als zowel het concept als de opdracht
  /// nog bestaat. Ook werk van verdwenen verbindingen telt vóór een reset.
  Future<int> pendingCommitCount() async {
    final prefs = await SharedPreferences.getInstance();
    if (kIsWeb) await prefs.reload();
    return _gitDeckKeys(prefs).toSet().length;
  }

  /// Werk buiten de huidige verbindingen blijft bewaard, ook na het wijzigen
  /// van een URL of branch. Toon het als herstelwerk in plaats van het stil te
  /// verbergen of aan een andere repo toe te wijzen.
  Future<bool> hasUnattachedGitWork(Set<String> activeScopes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_gitDeckKeys(prefs).any((rest) {
        final separator = rest.indexOf('::');
        return separator < 0 ||
            !activeScopes.contains(rest.substring(0, separator));
      })) {
        return true;
      }
      final support = await _support();
      if (support == null) return false;
      for (final name in [cloneDirName, mirrorDirName]) {
        final root = Directory(p.join(support.path, name));
        if (!await root.exists()) continue;
        await for (final entry in root.list(followLinks: false)) {
          final basename = p.basename(entry.path);
          final scope = basename.endsWith('.pem')
              ? basename.substring(0, basename.length - 4)
              : basename;
          if (!activeScopes.contains(scope)) return true;
        }
      }
      return false;
    } catch (e) {
      logWarning('DiskTraces: oude git-gegevens niet te controleren', e);
      return true;
    }
  }

  /// Gooi de hele logomap weg. Alleen voor de terugzetknop; het gewone opruimen
  /// loopt via [removeStyleLogos] en [pruneOrphanStyleLogos].
  Future<bool> clearStyleLogos() async {
    if (kIsWeb) return false;
    final support = await _support();
    if (support == null) return false;
    return _deleteDir(Directory(p.join(support.path, styleLogosDirName)));
  }

  /// Gooi de logbestanden weg. Voor de terugzetknop: het log zegt wanneer de
  /// app draaide en wat er misging, en "alles terug" hoort dat mee te nemen.
  ///
  /// Alleen de `.log`-bestanden. De sessiemarkering van de lopende sessie blijft
  /// staan: deze sessie loopt nog, en een crash straks moet de volgende start
  /// nog steeds kunnen melden. De logregels die hierna komen, beginnen een
  /// nieuw bestand.
  Future<int> clearLogs() async {
    if (kIsWeb) return 0;
    final support = await _support();
    if (support == null) return 0;
    final dir = Directory(p.join(support.path, logsDirName));
    var removed = 0;
    try {
      if (!await dir.exists()) return 0;
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.endsWith('.log')) {
          await entity.delete();
          removed++;
        }
      }
    } catch (e) {
      logWarning('DiskTraces: logbestanden niet (allemaal) verwijderd', e);
    }
    return removed;
  }

  /// Gooi élke git-werkkopie weg, van welke verbinding ook, plus de hele
  /// wachtrij. Voor de terugzetknop in Instellingen; de aanroeper heeft de
  /// gebruiker al gevraagd.
  Future<int> clearAllGitWorkingCopies() async {
    if (kIsWeb) return 0;
    final support = await _support();
    var removed = 0;
    if (support != null) {
      for (final name in const [cloneDirName, mirrorDirName]) {
        if (await _deleteDir(Directory(p.join(support.path, name)))) removed++;
      }
    }
    // Zonder scope raakt `clear()` alleen de ongescopede sleutels; hier moet
    // álles weg, dus eerst per gevonden scope en dan de oude, ongescopede rest.
    final scopeless = Outbox();
    for (final slug in await scopeless.knownScopes()) {
      await Outbox(scope: slug).clear();
    }
    await scopeless.clear();
    return removed;
  }

  Future<bool> _deleteDir(Directory dir) async {
    try {
      if (!await dir.exists()) return false;
      await dir.delete(recursive: true);
      return true;
    } catch (e) {
      logWarning('DiskTraces: map niet verwijderd (${dir.path})', e);
      return false;
    }
  }
}

/// Toon ook de deckmappen waarvoor geen leesbare verzendopdracht bestaat.
class PendingGitWork {
  const PendingGitWork._(
    this.commits,
    this.otherDecks,
    this._versions,
    this._local,
  );
  final _LocalDraftSnapshot? _local;
  final Map<String, String> _versions;

  /// Een eerdere, gedeeltelijk geslaagde wisactie mag opnieuw. Voor
  /// toegevoegd of gewijzigd werk is een nieuwe toestemming nodig.
  bool covers(PendingGitWork current) =>
      mapEquals(
        _local?._files ?? const {},
        current._local?._files ?? const {},
      ) &&
      current._versions.entries.every(
        (entry) => _versions[entry.key] == entry.value,
      );

  final List<PendingCommit> commits;
  final Set<String> otherDecks;

  bool get isNotEmpty => commits.isNotEmpty || otherDecks.isNotEmpty;
}

/// Wat een opruimpoging heeft gedaan — of juist bewust niet.
class TraceRemoval {
  const TraceRemoval({
    this.removedPaths = const [],
    this.removedOutboxKeys = 0,
    this.removedDraftKeys = 0,
    this.refusedPendingCommits = 0,
    this.refusedOtherDecks = 0,
    this.cleanupIncomplete = false,
  });

  /// Er viel niets op te ruimen voor deze verbinding.
  const TraceRemoval.nothingToDo() : this();

  /// De mappen die daadwerkelijk zijn verwijderd.
  final List<String> removedPaths;

  /// Het aantal gewiste wachtrij-sleutels.
  final int removedOutboxKeys;

  /// Het aantal gewiste concepten in browseropslag.
  final int removedDraftKeys;

  /// Meer dan nul wanneer er níets is opgeruimd omdat er nog werk wachtte.
  final int refusedPendingCommits;

  /// Aantal overige deckmappen dat de opruiming tegenhield.
  final int refusedOtherDecks;

  /// Een controle of wisactie is mislukt. Meld geen volledige verwijdering.
  final bool cleanupIncomplete;

  /// Of het opruimen is tegengehouden door wachtend werk.
  bool get refused => refusedPendingCommits > 0 || refusedOtherDecks > 0;
}
