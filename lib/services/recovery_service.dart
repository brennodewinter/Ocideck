import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/markdown_kind.dart';
import '../utils/atomic_file.dart';
import '../utils/chmod.dart';
import '../utils/json_depth_guard.dart';
import '../utils/log.dart';
import 'recovery_process_stub.dart'
    if (dart.library.ffi) 'recovery_process_io.dart';

/// Eén automatisch bewaard herstelbestand voor een (nog) niet-opgeslagen deck of
/// document.
class RecoverySnapshot {
  final String id;
  final DateTime savedAt;
  final String? filePath;
  final String label;
  final String markdown;

  /// Of deze momentopname een presentatie of een document is, zodat het herstel
  /// de juiste soort tabblad terugzet. Oude herstelbestanden dragen geen sleutel
  /// en vallen terug op [MarkdownKind.presentation] — backward compatible.
  final MarkdownKind kind;

  /// Of het document op schijf met een UTF-8-BOM begon. Reist mee omdat [markdown]
  /// er zonder komt: zonder dit herstelde een crash het document zonder BOM, en
  /// de eerstvolgende opslag schreef het zo over het origineel heen. Oude
  /// herstelbestanden dragen geen sleutel en vallen terug op `false`.
  final bool utf8Bom;

  /// Unapplied source-editor text. Kept separate from [markdown], which must
  /// remain parseable so recovery can always reopen the last valid deck.
  final String? markdownDraft;
  final String? markdownDraftScope;

  /// De doelindex in de bewaarde presentatie. Bij -1 ontbreekt de doeldia.
  final int? markdownDraftSlideIndex;

  /// JSON payload from [UserNotesCodec.encode], when the deck has user notes.
  final String? userNotes;

  /// JSON payload from [MiauwCodec.encode], when the deck carries a MIAUW
  /// disposition. Reist apart mee om dezelfde reden als [userNotes]: sinds
  /// 0.1.0 staat ze niet meer in de markdown, dus een momentopname die alleen
  /// de markdown bewaart zou de afspraken met de klant kwijtraken.
  final String? miauw;

  /// JSON-payload van [SealCodec.encode], als het deck is afgerond of een
  /// handtekening draagt. Reist mee om dezelfde reden als [userNotes]: sinds
  /// 0.1.0 staat het zegelblok niet meer in de markdown, en juist ná het
  /// verzegelen — wanneer het deck vuil is maar nog niet opgeslagen — zou een
  /// momentopname anders de zojuist gezette handtekening kwijtraken.
  final String? seal;

  /// JSON-payload van [AnnotationCodec.encode], als er tekeningen op de slides
  /// staan.
  ///
  /// Annotaties maken het deck vuil ([DeckNotifier.setAnnotations]), dus een
  /// deck waarin alleen getekend is komt hier terecht — en zonder dit veld gaf
  /// herstel het deck stil zonder die tekeningen terug. Ze leven op schijf in
  /// een eigen sidecar (`.ink.json`) en zitten dus níét in [markdown]; wie ze
  /// wil bewaren moet ze apart meenemen.
  final String? annotations;

  /// Welke app-sessie dit schreef (#2656). Alleen-informatief bij [toJson];
  /// [RecoveryService.loadAll] gebruikt het om momentopnames van een
  /// nóg-draaiend exemplaar over te slaan — dat werk is geen crash-rest.
  /// Oude bestanden dragen geen sleutel en vallen terug op `null`.
  final String? session;

  const RecoverySnapshot({
    required this.id,
    required this.savedAt,
    required this.filePath,
    required this.label,
    required this.markdown,
    this.kind = MarkdownKind.presentation,
    this.utf8Bom = false,
    this.markdownDraft,
    this.markdownDraftScope,
    this.markdownDraftSlideIndex,
    this.userNotes,
    this.miauw,
    this.seal,
    this.annotations,
    this.session,
  });

  Map<String, Object?> toJson() => {
    'id': id,
    'savedAt': savedAt.toIso8601String(),
    'filePath': filePath,
    'label': label,
    'markdown': markdown,
    'kind': kind.key,
    if (utf8Bom) 'utf8Bom': true,
    if (markdownDraft != null) 'markdownDraft': markdownDraft,
    if (markdownDraftScope != null) 'markdownDraftScope': markdownDraftScope,
    if (markdownDraftSlideIndex != null)
      'markdownDraftSlideIndex': markdownDraftSlideIndex,
    if (userNotes != null) 'userNotes': userNotes,
    if (miauw != null) 'miauw': miauw,
    if (seal != null) 'seal': seal,
    if (annotations != null) 'annotations': annotations,
    if (session != null) 'session': session,
  };

  static RecoverySnapshot fromJson(Map<String, Object?> json) {
    return RecoverySnapshot(
      id: json['id'] as String,
      savedAt:
          DateTime.tryParse(json['savedAt'] as String? ?? '') ?? DateTime.now(),
      filePath: json['filePath'] as String?,
      label: (json['label'] as String?) ?? 'Presentatie',
      markdown: (json['markdown'] as String?) ?? '',
      kind: MarkdownKindX.fromKey(json['kind'] as String?),
      utf8Bom: json['utf8Bom'] == true,
      markdownDraft: json['markdownDraft'] as String?,
      markdownDraftScope: json['markdownDraftScope'] as String?,
      markdownDraftSlideIndex: json['markdownDraftSlideIndex'] as int?,
      userNotes: json['userNotes'] as String?,
      miauw: json['miauw'] as String?,
      seal: json['seal'] as String?,
      annotations: json['annotations'] as String?,
      session: json['session'] as String?,
    );
  }
}

/// Schrijft en leest autosave-herstelbestanden. Elk dirty tabblad krijgt een
/// eigen `<id>.json` in de herstelmap; bij opslaan/sluiten wordt het gewist,
/// zodat resterende bestanden bij de volgende start op niet-opgeslagen werk
/// (een crash) wijzen.
class RecoveryService {
  /// Tests injecteren een tijdelijke map; in productie wordt de app-support-map
  /// gebruikt (path_provider).
  final Future<Directory> Function() _resolveDir;

  /// Levensvraag voor een vreemd sessielock (#2656). Tests injecteren een
  /// staaltje; productie gebruikt [_lockIsLive] — de heartbeat-mtime.
  final bool Function(File lock) _isLockLive;

  RecoveryService({Directory? baseDir, bool Function(File lock)? isLockLive})
    : _isLockLive = isLockLive ?? _lockIsLive,
      _resolveDir = baseDir != null ? (() async => baseDir) : _defaultDir;

  /// Identiteit van díze sessie, eigenaar van de eigen sessielock. Eén keer
  /// uitgedeeld per proces; `null` tot de herstelmap voor het eerst geraakt
  /// wordt.
  String? _sessionId;
  Future<void>? _sessionWrite;
  Timer? _heartbeat;

  /// Hoe vaak de eigenaar zijn sessielock ververst. Goedkoop (één `utimens`)
  /// en vaak genoeg dat [_lockGrace] drie gemiste tikken toelaat.
  static const _heartbeatInterval = Duration(seconds: 30);

  /// Een verouderde heartbeat kan van een vorige sessie met een intussen
  /// hergebruikte PID zijn. Een verse heartbeat is slechts een terugval als
  /// het besturingssysteem de processtatus niet kan bevestigen.
  static const _lockGrace = Duration(minutes: 2, seconds: 30);

  static bool _lockIsLive(File lock) {
    try {
      final age = DateTime.now().difference(lock.lastModifiedSync());
      if (age >= _lockGrace) return false;
    } catch (e) {
      return false;
    }
    try {
      final data = jsonDecodeGuarded(lock.readAsStringSync());
      final owner = data is Map ? data['pid'] : null;
      final creationTime = data is Map ? data['processCreationTime'] : null;
      if (owner is! int) return true;
      return recoveryProcessIsAlive(
            owner,
            creationTime: creationTime is int ? creationTime : null,
          ) ??
          true;
    } catch (e) {
      logWarning('RecoveryService: status van sessie-eigenaar onbekend', e);
      return true;
    }
  }

  /// Naam van het sessielock naast de momentopnames — herkenbaar aan de
  /// `.lock`-staart zodat `*.json`-lezers hem niet als snapshot oppikken.
  @visibleForTesting
  static String sessionLockName(String sessionId) => 'session-$sessionId.lock';

  /// #1953: een schrijffout naar de herstelmap mag niet stil blijven. De eerste
  /// fout in een sessie (of de eerste ná een geslaagde schrijfbeurt) meldt zich
  /// via deze callback aan de UI; daarna niet elke 25 s herhalen. Een geslaagde
  /// schrijfbeurt reset de vlag, zodat een volgende fout wélt meldt.
  void Function(Object error)? onWriteError;
  bool _lastWriteFailed = false;

  static Future<Directory> _defaultDir() async {
    final support = await getApplicationSupportDirectory();
    return Directory(p.join(support.path, 'recovery'));
  }

  Future<Directory> _dir() async {
    final dir = await _resolveDir();
    if (!dir.existsSync()) await dir.create(recursive: true);
    if (!kIsWeb && Platform.isLinux) {
      final hardened = await chmodPath('700', dir.path);
      if (!hardened) {
        throw FileSystemException(
          'Recovery directory could not be restricted to its owner',
          dir.path,
        );
      }
    }
    return dir;
  }

  /// Duidt deze sessie als eigenaar van de eigen momentopnames (#2656). Het
  /// lock draagt ons PID; de heartbeat op de mtime begrenst de geldigheid.
  /// Een restart die [loadAll] draait kan daarmee onderscheiden welke
  /// resten van een nog-draaiend exemplaar zijn (overslaan) en welke van een
  /// gestorvene (aanbieden). Schrijven is best-effort: zonder lock wordt ons
  /// werk door een gecrashte-parallele start vroeg aangeboden — de kwade kant
  /// van niet-schrijven is cosmetisch, niet verlies.
  ///
  /// Alleen [save] en [loadAll] duiden — de twee plekken waar eigenaarschap
  /// productie- of beslis-waarde heeft. Een `discard`/`prune` die zelf ook een
  /// lock zou schrijven, maakt van "wissen" per ongeluk "aanmaken".
  Future<void> _ensureSession(Directory dir) {
    if (_unavailable) return Future.value();
    _sessionId ??= const Uuid().v4();
    return _sessionWrite ??= () async {
      try {
        await writeStringAtomic(
          File(p.join(dir.path, sessionLockName(_sessionId!))),
          jsonEncode({
            'pid': pid,
            'startedAt': DateTime.now().toIso8601String(),
            if (recoveryProcessCreationTime() case final creationTime?)
              'processCreationTime': creationTime,
          }),
        );
        _heartbeat ??= Timer.periodic(_heartbeatInterval, (_) {
          try {
            File(
              p.join(dir.path, sessionLockName(_sessionId!)),
            ).setLastModifiedSync(DateTime.now());
          } catch (e) {
            logWarning('RecoveryService: sessielock-heartbeat mislukt', e);
          }
        });
      } catch (e) {
        logWarning('RecoveryService: sessielock schrijven mislukt', e);
      }
    }();
  }

  File _file(Directory dir, String id) => File(p.join(dir.path, '$id.json'));

  /// Per-id operation chains. The periodic autosave tick (`save`) and the
  /// "tab became clean" listener (`discard`) fire independently for the same
  /// id; without ordering, a save that was already in flight could land *after*
  /// a discard and leave a stale recovery file that falsely prompts to restore
  /// already-saved work. Serialising per id makes the later call win.
  final Map<String, Future<void>> _chains = {};

  Future<void> _enqueue(String id, Future<void> Function() op) {
    final next = (_chains[id] ?? Future<void>.value()).then((_) => op());
    _chains[id] = next;
    next.whenComplete(() {
      if (_chains[id] == next) _chains.remove(id);
    });
    return next;
  }

  /// Op web is er geen app-supportmap (path_provider/dart:io ontbreken): elke
  /// operatie is daar een stille no-op in plaats van een logregen aan
  /// UnsupportedErrors uit de dart:io-stubs.
  static bool get _unavailable => kIsWeb;

  /// Of crashherstel op dit platform überhaupt bestaat.
  ///
  /// Vraag dit in plaats van zelf `kIsWeb` te toetsen: de reden dat een tabblad
  /// in de browser geen herstelkopie krijgt is dat déze dienst er niets kan, en
  /// wie dat elders naschrijft laat de twee vanzelf uit elkaar lopen. De UI
  /// meldt aan de hand hiervan eenmalig dat er in de browser niets terugkomt na
  /// een crash — stilzwijgen is daar een valstrik, want op desktop wérkt het.
  bool get available => !_unavailable;

  /// Returns whether the snapshot reached disk, so a caller can retry failures.
  Future<bool> save(RecoverySnapshot snapshot) async {
    if (_unavailable) return false;
    var saved = false;
    await _enqueue(snapshot.id, () async {
      try {
        final dir = await _dir();
        await _ensureSession(dir);
        // Atomair: een crash midden in de autosave — precies het moment
        // waarvoor recovery bestaat — mag het vorige snapshot niet slopen.
        // De sessiestempel komt van de dienst, niet van de aanroeper: welke
        // sessie schreef is een feit, geen mening.
        await writeStringAtomic(
          _file(dir, snapshot.id),
          jsonEncode({...snapshot.toJson(), 'session': _sessionId}),
        );
        saved = true;
        _lastWriteFailed = false;
      } catch (e) {
        logWarning('RecoveryService.save: write recovery snapshot', e);
        // #1953: de eerste fout (of de eerste ná een geslaagde schrijfbeurt)
        // meldt zich één keer aan de UI; daarna niet elke 25 s herhalen.
        if (!_lastWriteFailed) {
          _lastWriteFailed = true;
          onWriteError?.call(e);
        }
        // Autosave mag nooit de app verstoren.
      }
    });
    return saved;
  }

  Future<void> discard(String id) {
    if (_unavailable) return Future.value();
    return _enqueue(id, () async {
      try {
        final file = _file(await _dir(), id);
        if (file.existsSync()) await file.delete();
      } catch (e) {
        logWarning('RecoveryService.discard: delete recovery file', e);
      }
    });
  }

  /// Recovery snapshots hold full deck markdown (and notes) in plaintext, so an
  /// orphaned one — left by a crash the user never followed up on — is a slow
  /// leak of possibly-classified content on disk. Cap how long that can
  /// linger: zeven dagen dekt "vorige week gecrasht, pas na het weekend weer
  /// geopend" ruim, zonder geclassificeerde restanten een maand te bewaren.
  static const Duration defaultMaxAge = Duration(days: 7);

  /// Wis álle herstelbestanden, ongeacht leeftijd (knop in Instellingen →
  /// Privacy). Best-effort; geeft het aantal verwijderde bestanden terug.
  Future<int> discardAll() => pruneOlderThan(Duration.zero);

  /// Wanneer er voor het laatst tijdens deze sessie is opgeruimd.
  DateTime? _lastPrune;

  /// Hoe vaak er tijdens het draaien wordt opgeruimd.
  ///
  /// Ruim genoeg dat het niets kost, vaak genoeg dat [defaultMaxAge] ook een
  /// grens is voor een machine die weken aan blijft staan.
  static const pruneInterval = Duration(hours: 1);

  /// Ruim verlopen herstelbestanden op terwijl de app draait.
  ///
  /// Zonder dit gold de houdbaarheid alleen bij het opstarten: wie zijn laptop
  /// niet afsluit, hield een momentopname van een crash van vorige maand op
  /// schijf, want alleen [loadAll] veegde. Een bewaartermijn die je pas
  /// handhaaft bij de volgende start, is geen bewaartermijn.
  ///
  /// Zelf-beperkend op [pruneInterval], zodat de autosave-tik hem elke 25
  /// seconden mag aanroepen zonder de map elke keer te doorlopen.
  Future<void> pruneIfDue() async {
    if (_unavailable) return;
    final last = _lastPrune;
    final now = DateTime.now();
    if (last != null && now.difference(last) < pruneInterval) return;
    _lastPrune = now;
    await pruneOlderThan(defaultMaxAge);
  }

  /// Delete recovery files last modified more than [maxAge] ago. Best-effort:
  /// failures are logged, never thrown. Returns the number of files removed.
  Future<int> pruneOlderThan(Duration maxAge) async {
    if (_unavailable) return 0;
    var removed = 0;
    try {
      final dir = await _dir();
      final now = DateTime.now();
      // Levende sessielocks (#2722): een momentopname van een exemplaar dat
      // nog draait is geen crash-rest. Een vuil tabblad dat zeven dagen niet
      // verandert schrijft niets nieuws weg — de momentopname is identiek —
      // en zou hier toch zijn enige veiligheidskopie verliezen.
      final liveSessions = <String>{};
      for (final entry in dir.listSync()) {
        if (entry is! File || !entry.path.endsWith('.lock')) continue;
        try {
          if (_isLockLive(entry)) {
            liveSessions.add(p.basenameWithoutExtension(entry.path));
          }
        } catch (e) {
          // Onleesbare lock telt als niet-levend: de leeftijdsregel geldt.
          logWarning('RecoveryService.pruneOlderThan: sessielock lezen', e);
        }
      }
      for (final entry in dir.listSync()) {
        // Een `.tmp` is het restant van een atomaire write die een crash niet
        // haalde; net zo goed plaintext-residu, dus dezelfde houdbaarheid. De
        // naam draagt sinds kort een teller (`.json.3.tmp`), dus matchen op het
        // achtervoegsel alleen.
        if (entry is! File ||
            !(entry.path.endsWith('.json') || entry.path.endsWith('.tmp'))) {
          continue;
        }
        try {
          final age = now.difference(entry.statSync().modified);
          if (age > maxAge &&
              !(await _belongsToLiveSession(entry, liveSessions))) {
            await entry.delete();
            removed++;
          }
        } catch (e) {
          logWarning('RecoveryService.pruneOlderThan: stat/delete', e);
        }
      }
    } catch (e) {
      logWarning('RecoveryService.pruneOlderThan: list recovery dir', e);
    }
    return removed;
  }

  /// Of [file] een momentopname is van een sessie met een levend lock —
  /// die hoort bij een exemplaar dat nog draait, niet bij een crash-rest.
  /// `.tmp`-resten en onleesbare of sessieloze bestanden tellen niet mee:
  /// voor hen geldt de gewone leeftijdsregel.
  Future<bool> _belongsToLiveSession(
    File file,
    Set<String> liveSessions,
  ) async {
    if (liveSessions.isEmpty || !file.path.endsWith('.json')) return false;
    try {
      final data = jsonDecodeGuarded(await file.readAsString());
      final session = data is Map ? data['session'] : null;
      return session is String && liveSessions.contains('session-$session');
    } catch (e) {
      logWarning('RecoveryService.pruneOlderThan: sessie lezen', e);
      return false;
    }
  }

  Future<List<RecoverySnapshot>> loadAll() async {
    if (_unavailable) return const [];
    // Bound plaintext residue: drop stale orphans before offering the rest.
    await pruneOlderThan(defaultMaxAge);
    try {
      final dir = await _dir();
      await _ensureSession(dir);
      // Levende eigenaren (#2656): welke sessielocks zijn nog in gebruik?
      // Een momentopname van zo'n eigenaar is geen crash-rest — het andere
      // exemplaar beheert die zelf en veegt hem bij afsluiten weg. Locks van
      // een gestorven eigenaar gaan hier al mee weg.
      final liveSessions = <String>{};
      for (final entry in dir.listSync()) {
        if (entry is! File || !entry.path.endsWith('.lock')) continue;
        try {
          if (_isLockLive(entry)) {
            liveSessions.add(p.basenameWithoutExtension(entry.path));
          } else {
            await entry.delete();
          }
        } catch (e) {
          logWarning('RecoveryService.loadAll: sessielock lezen', e);
        }
      }
      final out = <RecoverySnapshot>[];
      for (final entry in dir.listSync()) {
        if (entry is File && entry.path.endsWith('.json')) {
          try {
            final data = jsonDecodeGuarded(await entry.readAsString());
            if (data is! Map) {
              throw const FormatException('Recovery snapshot is not a map');
            }
            final snap = RecoverySnapshot.fromJson(
              Map<String, Object?>.from(data),
            );
            final session = snap.session;
            if (session != null &&
                session != _sessionId &&
                liveSessions.contains('session-$session')) {
              continue;
            }
            out.add(snap);
          } catch (e, s) {
            logError('RecoveryService.loadAll: decode recovery snapshot', e, s);
          }
        }
      }
      out.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return out;
    } catch (e, s) {
      // Opstart-veilige fallback: een StackOverflowError ontsnapt aan de
      // per-file try/catch (het is een Error, geen Exception) en kan de app
      // laten crashen vóór de UI op staat. De recovery-map hernoemen naar een
      // backup — niet verwijderen, de gebruiker wil misschien iets terughalen —
      // en normaal opstarten met een lege lijst. Recovery is een
      // gemaksfunctie, geen voorwaarde om te kunnen werken.
      logError(
        'RecoveryService.loadAll: fatal — quarantining recovery dir',
        e,
        s,
      );
      try {
        final dir = await _dir();
        final backup = Directory(
          '${dir.path}-corrupt-${DateTime.now().millisecondsSinceEpoch}',
        );
        await dir.rename(backup.path);
        logWarning(
          'RecoveryService.loadAll: recovery map hernoemd naar ${backup.path}',
        );
      } catch (e2) {
        logWarning(
          'RecoveryService.loadAll: kon recovery map niet hernoemen',
          e2,
        );
      }
      return const [];
    }
  }

  /// Wis precies deze herstelbestanden, op sleutel.
  ///
  /// De aanroeper wéét welke van hem zijn — de tabbladen van dit venster, of de
  /// momentopnames die zojuist in de herstelvraag zijn getoond — en zegt dat
  /// hier. Dat is het verschil met [clearAll], dat de hele map leegde: draaide
  /// er een tweede venster, dan gooide een nette afsluiting van het ene de
  /// crashbescherming van het andere weg. Zonder melding, en pas merkbaar
  /// wanneer dat andere venster daarna alsnog vastliep.
  Future<void> discardEach(Iterable<String> ids) async {
    if (_unavailable) return;
    for (final id in ids) {
      await discard(id);
    }
  }

  /// Nette afsluiting: heartbeat stilleggen en het eigen sessielock weg
  /// (#2656). Restanten van andere exemplaren blijft [loadAll] zelf opruimen.
  /// Een crash laat het lock achter; de procescontrole herkent dat bij de
  /// volgende start, ook zolang de mtime nog vers is.
  Future<void> endSession() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    if (_unavailable) return;
    final id = _sessionId;
    if (id == null) return;
    try {
      final dir = await _resolveDir();
      if (!dir.existsSync()) return;
      final file = File(p.join(dir.path, sessionLockName(id)));
      if (file.existsSync()) await file.delete();
    } catch (e) {
      logWarning('RecoveryService.endSession: sessielock wissen', e);
    }
  }

  /// Wis élk herstelbestand in de map, van welk venster ook. Alleen voor de
  /// uitdrukkelijke opruimknop in Instellingen → Privacy; een venster dat
  /// afsluit hoort [discardEach] te gebruiken.
  Future<void> clearAll() async {
    if (_unavailable) return;
    try {
      final dir = await _dir();
      for (final entry in dir.listSync()) {
        if (entry is! File) continue;
        final path = entry.path;
        if (path.endsWith('.json') ||
            path.endsWith('.tmp') ||
            path.endsWith('.lock')) {
          try {
            await entry.delete();
          } catch (e) {
            logWarning('RecoveryService.clearAll: delete recovery file', e);
          }
        }
      }
      // Ons eigen sessielock ging mee weg — opnieuw duiden, anders zijn de
      // momentopnames die deze sessie hierna schrijft voor een ander
      // exemplaar "eigenaarloos" en alsnog aangeboden.
      _sessionWrite = null;
      await _ensureSession(dir);
    } catch (e) {
      logWarning('RecoveryService.clearAll: list recovery dir', e);
    }
  }
}

final recoveryServiceProvider = Provider<RecoveryService>(
  (_) => RecoveryService(),
);
