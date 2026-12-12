import '../../utils/log.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/git_settings.dart';
import '../file_service.dart';
import '../../utils/atomic_file.dart';
import 'draft_store.dart';

/// De werkkopie op desktop: echte bestanden onder de app-support-map, in exact
/// de repo-layout van §6 — want dat ís de repo, zodra Fase 3 er een clone van
/// maakt.
DraftStore createDraftStore({String scope = ''}) =>
    FileDraftStore(scope: scope);

/// Repo-paden mogen ook via bestaande symlinks niet buiten de werkkopie komen.
/// Ontbrekende segmenten zijn toegestaan voor nieuwe bestanden en mappen.
Future<String?> containedGitWorktreePath(
  Directory root,
  String repoPath,
) async {
  if (!GitRepoLayout.isSafeRepoPath(repoPath)) return null;
  final base = p.absolute(root.path);
  final abs = p.normalize(p.join(base, p.joinAll(repoPath.split('/'))));
  if (!p.isWithin(base, abs)) return null;
  if (await FileSystemEntity.type(base, followLinks: false) ==
      FileSystemEntityType.link) {
    return null;
  }
  final realBase = await Directory(base).resolveSymbolicLinks();
  var current = base;
  for (final segment in p.split(p.relative(abs, from: base))) {
    current = p.join(current, segment);
    final type = await FileSystemEntity.type(current, followLinks: false);
    if (type == FileSystemEntityType.link) {
      return null;
    }
    if (type == FileSystemEntityType.notFound) continue;
    final real = type == FileSystemEntityType.directory
        ? await Directory(current).resolveSymbolicLinks()
        : await File(current).resolveSymbolicLinks();
    if (!p.isWithin(realBase, real)) return null;
  }
  return abs;
}

class FileDraftStore implements DraftStore {
  /// [scope] is `GitRepoConfig.storageSlug`: de werkkopie van elke repo krijgt
  /// een eigen submap. Zonder dat deelden twee repo's met een gelijknamig deck
  /// dezelfde bestanden. Genegeerd wanneer [baseDir] wordt meegegeven — dan is
  /// de map al gekozen (de native mirror doet dat, en die scoopt zelf al).
  FileDraftStore({
    Directory? baseDir,
    String scope = '',
    this.maxPackageBytes = FileService.maxPackageBytes,
    this.maxPackageEntries = FileService.maxPackageEntries,
  }) : _scope = baseDir != null ? '' : scope,
       _resolveDir = baseDir != null
           ? (() async => baseDir)
           : (() => _defaultDir(scope));

  /// Leeg wanneer de map van buiten kwam: dan scoopt de aanroeper al.
  final String _scope;
  final int maxPackageBytes;
  final int maxPackageEntries;

  final Future<Directory> Function() _resolveDir;
  Directory? _cached;

  static Future<Directory> _defaultDir(String scope) async {
    final support = await getApplicationSupportDirectory();
    final root = p.join(support.path, 'git_mirror');
    return Directory(scope.isEmpty ? root : p.join(root, scope));
  }

  @override
  bool get isDurable => true;

  /// De oude, ongescopede werkkopie lag rechtstreeks in `git_mirror/`. Verhuis
  /// wat daar los staat naar de submap van deze repo. Mappen die zelf een scope
  /// zijn blijven staan — die horen al bij iemand.
  ///
  /// Alleen zinvol wanneer deze store zijn eigen map koos; kreeg hij er een
  /// mee ([_scope] leeg), dan is er niets te verhuizen.
  @override
  Future<int> adoptLegacyEntries() async {
    final scope = _scope;
    if (scope.isEmpty) return 0;
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(support.path, 'git_mirror'));
    if (!await root.exists()) return 0;
    final target = await _base();
    var moved = 0;
    await for (final entity in root.list(followLinks: false)) {
      final name = p.basename(entity.path);
      if (name == scope) continue; // de eigen submap
      if (entity is! Directory) continue;
      // Een deckmap heet `decks`; alles daarbuiten is een andere scope of iets
      // wat wij niet hebben neergezet, en blijft met rust.
      if (name != GitRepoLayout.decksRoot) continue;
      final dest = Directory(p.join(target.path, name));
      if (await dest.exists()) continue; // nieuwe werkkopie wint
      await entity.rename(dest.path);
      moved++;
    }
    return moved;
  }

  Future<Directory> _base() async {
    final hit = _cached;
    if (hit != null) return hit;
    final dir = await _resolveDir();
    await dir.create(recursive: true);
    _cached = dir;
    return dir;
  }

  /// Het absolute pad voor een repo-relatief pad, of null wanneer het buiten de
  /// wortel zou vallen. Laatste vangnet: de aanroeper heeft al gecontroleerd,
  /// maar hier gaan echte bytes naar een echt bestandssysteem.
  Future<String?> _absolute(String repoPath) async {
    final base = await _base();
    return containedGitWorktreePath(base, repoPath);
  }

  Future<List<FileSystemEntity>> _deckEntries(String deckDir) async {
    final abs = await _absolute(deckDir);
    if (abs == null) throw DraftStoreUnsupported('Onveilig pad: $deckDir');
    final dir = Directory(abs);
    if (!await dir.exists()) return [];
    final entries = <FileSystemEntity>[];
    await for (final entry in dir.list(recursive: true, followLinks: false)) {
      if (entry is Link) {
        throw DraftStoreUnsupported('Symbolische link in deck: ${entry.path}');
      }
      if (entries.length == maxPackageEntries) {
        throw DraftStoreUnsupported(
          'Te veel onderdelen in deck: meer dan $maxPackageEntries',
        );
      }
      entries.add(entry);
    }
    return entries;
  }

  void _checkBudget(int entries, int bytes) {
    if (entries > maxPackageEntries) {
      throw DraftStoreUnsupported(
        'Te veel bestanden in deck: $entries (maximum $maxPackageEntries)',
      );
    }
    if (bytes > maxPackageBytes) {
      throw DraftStoreUnsupported(
        'Deck is te groot: $bytes bytes (maximum $maxPackageBytes)',
      );
    }
  }

  @override
  Future<void> writeDeck(String deckDir, Map<String, Uint8List> files) async {
    var bytes = 0;
    for (final file in files.values) {
      bytes += file.length;
    }
    _checkBudget(files.length, bytes);
    // Eerst alle paden oplossen, dan pas schrijven: een deck half wegschrijven
    // en dan stranden op één slecht pad is erger dan niets schrijven.
    final targets = <String, Uint8List>{};
    final paths = <String>{};
    for (final entry in files.entries) {
      final abs = await _absolute(entry.key);
      if (abs == null) {
        throw DraftStoreUnsupported('Onveilig pad: ${entry.key}');
      }
      if (!paths.add(abs.toLowerCase())) {
        throw DraftStoreUnsupported('Dubbel bestandspad: ${entry.key}');
      }
      targets[abs] = entry.value;
    }
    await _deckEntries(deckDir);
    // Vervang de map in z'n geheel: een lid dat in deze versie niet meer bestaat
    // hoort ook niet meer op schijf te staan, anders zou een verwijderde slide
    // z'n asset laten rondslingeren.
    //
    // Eerst schrijven, dan pas opruimen. Andersom — en zo stond het hier — is er
    // een moment waarop de oude werkkopie al weg is en de nieuwe nog niet
    // bestaat. Een crash of een volle schijf in dat gat kostte het wachtende
    // offline werk: de wachtrij verwees dan naar een lege map, en het legen
    // daarvan leest dat als "deck verworpen" en meldt succes.
    for (final entry in targets.entries) {
      final file = File(entry.key);
      await file.parent.create(recursive: true);
      await writeBytesAtomic(file, entry.value);
    }
    await _removeStrayMembers(
      deckDir,
      Platform.isWindows ? paths : targets.keys.toSet(),
    );
  }

  /// Ruimt op wat er nog in de deckmap ligt maar niet in [keep] staat.
  ///
  /// De tegenhanger van het "vervang de map in z'n geheel"-gedrag, maar dan
  /// zonder het gat: de nieuwe versie staat er al voordat hier iets verdwijnt.
  Future<void> _removeStrayMembers(String deckDir, Set<String> keep) async {
    for (final entry in await _deckEntries(deckDir)) {
      if (entry is! File) continue;
      final path = Platform.isWindows ? entry.path.toLowerCase() : entry.path;
      if (keep.contains(path)) continue;
      // Een tijdelijk bestand van een schrijfbeurt die nog loopt, laten staan.
      if (entry.path.endsWith('.tmp')) continue;
      try {
        entry.deleteSync();
      } catch (e) {
        logWarning('DraftStore: restant niet verwijderd', e);
      }
    }
  }

  @override
  Future<Map<String, Uint8List>> readDeck(String deckDir) async {
    final base = await _base();
    final out = <String, Uint8List>{};
    final entries = (await _deckEntries(deckDir)).whereType<File>().toList();
    var bytes = 0;
    for (final entity in entries) {
      bytes += await entity.length();
      _checkBudget(entries.length, bytes);
    }
    for (final entity in entries) {
      final rel = p.relative(entity.path, from: base.path);
      out[p.posix.joinAll(p.split(rel))] = await entity.readAsBytes();
    }
    return out;
  }

  @override
  Future<bool> hasDeck(String deckDir) async {
    final abs = await _absolute(deckDir);
    if (abs == null) return false;
    return Directory(abs).exists();
  }

  @override
  Future<void> discardDeck(String deckDir) async {
    final abs = await _absolute(deckDir);
    if (abs == null) return;
    await _deckEntries(deckDir);
    final dir = Directory(abs);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  @override
  Future<List<String>> deckDirs() async {
    final base = await _base();
    final decksPath = await containedGitWorktreePath(
      base,
      GitRepoLayout.decksRoot,
    );
    if (decksPath == null) {
      throw const DraftStoreUnsupported('Symbolische link bij deckmappen');
    }
    final decks = Directory(decksPath);
    if (!await decks.exists()) return [];
    final out = <String>[];
    await for (final entity in decks.list(followLinks: false)) {
      if (entity is! Directory) continue;
      final name = p.basename(entity.path);
      final dir = GitRepoLayout.deckDir(name);
      if (dir != null) out.add(dir);
    }
    out.sort();
    return out;
  }
}
