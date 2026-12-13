import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb, listEquals;

import 'package:path/path.dart' as p;

import 'duplicate_service.dart';
import '../utils/atomic_file.dart';
import '../utils/log.dart';

/// De desktoprunner kiest de prullenbak op het volume van de presentatie.
/// Windows-netwerkpaden hebben een afzonderlijke, expliciete verwijderactie.
class TrashService {
  final String? Function() _osHome;
  final bool _windows;
  final bool _useNativeTrash;
  final MethodChannel _channel = const MethodChannel('ocideck/trash');

  TrashService({String? Function()? osHome, bool? windows})
    : _osHome = osHome ?? _defaultHome,
      _windows = windows ?? (!kIsWeb && Platform.isWindows),
      _useNativeTrash =
          !kIsWeb &&
          (windows ??
              (osHome == null &&
                  (Platform.isWindows ||
                      Platform.isMacOS ||
                      Platform.isLinux)));

  static String? _defaultHome() =>
      Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];

  bool get isSupported =>
      !kIsWeb && (_useNativeTrash || _trashFilesDir() != null);

  /// De map waarin verwijderde items belanden, of null op een platform
  /// zonder ondersteunde prullenbak.
  String? _trashFilesDir() {
    final home = _osHome();
    if (home == null || home.trim().isEmpty) return null;
    if (Platform.isMacOS) return p.join(home, '.Trash');
    if (Platform.isLinux) {
      final data =
          Platform.environment['XDG_DATA_HOME'] ??
          p.join(home, '.local', 'share');
      return p.join(data, 'Trash', 'files');
    }
    return null;
  }

  /// Wat er voor het deck op [mdPath] de prullenbak in gaat: de hele
  /// projectmap wanneer die — zoals bij imports — naar het deck is vernoemd
  /// (`Demo/` of `Demo (2)/` bij `Demo.md`), anders alleen het bestand plus
  /// zijn sidecars (aantekeningen, notities). Zo verdwijnen geen bestanden
  /// van andere decks die toevallig in dezelfde map staan.
  static List<String> trashTargetsFor(String mdPath) {
    final dir = p.dirname(mdPath);
    final base = p.basenameWithoutExtension(mdPath);
    final dirName = p.basename(dir);
    final ownFolder = RegExp(
      '^${RegExp.escape(base)}( \\(\\d+\\))?\$',
    ).hasMatch(dirName);
    if (ownFolder) return [dir];

    return _deckFiles(mdPath);
  }

  static List<String> _deckFiles(String mdPath) {
    final targets = [mdPath];
    for (final ext in const [
      '.ink.json',
      '.user-notes.json',
      '.miauw.json',
      '.seal.json',
      '.dismissals.json',
    ]) {
      final sidecar = p.setExtension(mdPath, ext);
      if (File(sidecar).existsSync()) targets.add(sidecar);
    }
    return targets;
  }

  bool canPermanentlyDelete(String path) =>
      !kIsWeb && _windows && isWindowsNetworkDeck(path);

  List<String> permanentDeleteTargets(String path) =>
      canPermanentlyDelete(path) ? _deckFiles(path) : const [];

  static bool isWindowsNetworkDeck(String path) => networkDeckKey(path) != null;

  static String? networkDeckKey(String path) {
    final normalized = path.replaceAll('/', r'\');
    final String relative;
    if (normalized.toLowerCase().startsWith(r'\\?\unc\')) {
      relative = normalized.substring(8);
    } else if (normalized.startsWith(r'\\') &&
        !normalized.startsWith(r'\\?\') &&
        !normalized.startsWith(r'\\.\')) {
      relative = normalized.substring(2);
    } else {
      return null;
    }
    final parts = relative.split(r'\');
    final valid =
        parts.length >= 3 &&
        !const {'pipe', 'mailslot', r'ipc$'}.contains(parts[1].toLowerCase()) &&
        parts.every(
          (part) =>
              part.isNotEmpty &&
              !part.endsWith('.') &&
              !part.endsWith(' ') &&
              !part.contains(RegExp(r'[:*?"<>|\x00-\x1f]')),
        ) &&
        const {
          '.md',
          '.markdown',
        }.contains(p.windows.extension(relative).toLowerCase());
    return valid ? relative.toLowerCase() : null;
  }

  /// Hercontroleer de overblijvende kopie na het bevestigingsvenster.
  Future<String?> findSurvivingCopy(
    String path,
    Iterable<String> candidates,
  ) async {
    final distinct = <String>[];
    for (final candidate in candidates) {
      try {
        if (await FileSystemEntity.type(candidate, followLinks: false) ==
                FileSystemEntityType.file &&
            !await FileSystemEntity.identical(path, candidate)) {
          distinct.add(candidate);
        }
      } on FileSystemException {
        // Een onbereikbaar bestand telt niet als overblijvende kopie.
      }
    }
    return DuplicateService().findIdenticalCopy(path, distinct);
  }

  /// Confine permanent removal to the deck and its known sidecar files.
  /// Never recurse into an inferred project directory on a network share.
  Future<bool> permanentlyDeleteNetworkDeck(
    String mdPath,
    List<String> confirmedTargets,
  ) async {
    if (!canPermanentlyDelete(mdPath) || !Platform.isWindows) return false;
    try {
      final files = _deckFiles(mdPath);
      if (!listEquals(files, confirmedTargets)) return false;
      for (final path in files) {
        if (await FileSystemEntity.type(path, followLinks: false) !=
            FileSystemEntityType.file) {
          return false;
        }
      }
      for (final path in files.reversed) {
        await File(path).delete();
      }
      return true;
    } on FileSystemException catch (error, stack) {
      logError('TrashService: network deletion failed', error, stack);
      return false;
    }
  }

  /// Verplaats het deck op [mdPath] (bestand + sidecars, of zijn eigen
  /// projectmap — zie [trashTargetsFor]) naar de prullenbak. Geeft true
  /// wanneer alles is verplaatst.
  Future<bool> moveToTrash(String mdPath) async {
    if (kIsWeb || canPermanentlyDelete(mdPath)) return false;
    if (_useNativeTrash) {
      final targets = trashTargetsFor(mdPath);
      for (final target in _windows ? targets.reversed : targets) {
        if (FileSystemEntity.typeSync(target, followLinks: false) ==
            FileSystemEntityType.notFound) {
          continue;
        }
        try {
          final moved = await _channel.invokeMethod<bool>('recycle', {
            'path': p.absolute(target),
          });
          if (moved != true) return false;
        } catch (error, stack) {
          logError('TrashService: native recycle failed', error, stack);
          return false;
        }
      }
      return true;
    }
    final trashDir = _trashFilesDir();
    if (trashDir == null) return false;
    try {
      await Directory(trashDir).create(recursive: true);
      // Doorgaan na een mislukking, niet meteen terugkeren. `trashTargetsFor`
      // zet de `.md` vooraan en de sidecars (inkt, notities) erachter; brak het
      // hier af, dan lag het deck in de prullenbak terwijl zijn sidecars in de
      // oude map achterbleven — verweesd én onzichtbaar, want er verwijst geen
      // `.md` meer naar. De uitkomst blijft `false`, dus de aanroeper meldt nog
      // steeds dat het niet volledig is gelukt.
      var allMoved = true;
      for (final target in trashTargetsFor(mdPath)) {
        if (!await _moveOne(target, trashDir)) allMoved = false;
      }
      return allMoved;
    } catch (e, s) {
      logError('TrashService.moveToTrash: $mdPath', e, s);
      return false;
    }
  }

  Future<bool> _moveOne(String path, String trashDir) async {
    final dest = _uniqueDestination(trashDir, p.basename(path));
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    final FileSystemEntity entity = switch (type) {
      FileSystemEntityType.directory => Directory(path),
      FileSystemEntityType.file => File(path),
      _ => File(path),
    };
    if (type == FileSystemEntityType.notFound) return true; // al weg
    try {
      await entity.rename(dest);
    } on FileSystemException {
      // Andere schijf/volume: hernoemen kan niet over volumegrenzen heen.
      // Kopieer dan en verwijder pas ná een geslaagde kopie (fail-safe).
      await _copyRecursive(path, dest, type);
      await entity.delete(recursive: true);
    }
    await _writeLinuxTrashInfo(trashDir, path, dest);
    return true;
  }

  Future<void> _copyRecursive(
    String from,
    String to,
    FileSystemEntityType type,
  ) async {
    if (type == FileSystemEntityType.file) {
      await File(from).copy(to);
      return;
    }
    await Directory(to).create(recursive: true);
    await for (final child in Directory(
      from,
    ).list(recursive: false, followLinks: false)) {
      final childTo = p.join(to, p.basename(child.path));
      await _copyRecursive(
        child.path,
        childTo,
        child is Directory
            ? FileSystemEntityType.directory
            : FileSystemEntityType.file,
      );
    }
  }

  /// XDG-prullenbak vereist een `.trashinfo`-zusje zodat "terugzetten" weet
  /// waar het item vandaan kwam; macOS heeft zoiets niet nodig.
  Future<void> _writeLinuxTrashInfo(
    String trashDir,
    String originalPath,
    String dest,
  ) async {
    if (!Platform.isLinux) return;
    try {
      final infoDir = p.join(p.dirname(trashDir), 'info');
      await Directory(infoDir).create(recursive: true);
      final stamp = DateTime.now().toIso8601String().split('.').first;
      await writeStringAtomic(
        File(p.join(infoDir, '${p.basename(dest)}.trashinfo')),
        '[Trash Info]\n'
        'Path=${originalPath.split('/').map(Uri.encodeComponent).join('/').replaceAll("'", '%27').replaceAll('(', '%28').replaceAll(')', '%29').replaceAll('!', '%21').replaceAll('*', '%2A')}\n'
        'DeletionDate=$stamp\n',
      );
    } catch (e) {
      // Alleen metadata voor "terugzetten"; het item zelf is al veilig.
      logWarning('TrashService: .trashinfo schrijven mislukt', e);
    }
  }

  String _uniqueDestination(String trashDir, String name) {
    var dest = p.join(trashDir, name);
    var i = 2;
    while (FileSystemEntity.typeSync(dest) != FileSystemEntityType.notFound) {
      final ext = p.extension(name);
      final base = p.basenameWithoutExtension(name);
      dest = p.join(trashDir, '$base ($i)$ext');
      i++;
    }
    return dest;
  }
}
