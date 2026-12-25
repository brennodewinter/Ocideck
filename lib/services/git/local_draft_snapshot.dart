part of '../disk_traces.dart';

/// Controleer beide niveaus zonder een eventuele omleiding te volgen.
/// Een ontbrekende werkkopie is normaal. Andere fouten stoppen het wissen.
Future<Directory?> _gitDirectory(
  Directory support,
  String name,
  String slug,
) async {
  final parent = Directory(p.join(support.path, name));
  final root = Directory(p.join(parent.path, slug));
  for (final dir in [parent, root]) {
    final type = await FileSystemEntity.type(dir.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;
    if (type != FileSystemEntityType.directory) {
      throw const FileSystemException('Onveilige Git-werkmap');
    }
  }
  return root;
}

/// De REST-werkkopie kan al op schijf staan vóór het aanmaken van de
/// verzendopdracht. Ook afbeeldingen en losse bestanden kunnen uniek zijn.
/// De afdrukken blijven in het geheugen tot de dialoog is gesloten.
class _LocalDraftSnapshot {
  _LocalDraftSnapshot(this.root);

  final Directory root;
  final _files = <String, Digest>{};
  final _dirs = <Directory>[];
  final decks = <String>{};

  static Future<_LocalDraftSnapshot?> read(
    Directory support,
    String slug,
  ) async {
    final root = await _gitDirectory(support, DiskTraces.mirrorDirName, slug);
    if (root == null) return null;
    final copy = _LocalDraftSnapshot(root);
    await copy._inspect(root);
    return copy;
  }

  Future<void> _inspect(Directory dir) async {
    await for (final item in dir.list(followLinks: false)) {
      if (item is Directory) {
        await _inspect(item);
      } else if (item is File) {
        final parts = p.split(p.relative(item.path, from: root.path));
        final deck = parts.first == 'decks' && parts.length > 2
            ? 'decks/${parts[1]}'
            : parts.join('/');
        decks.add(deck);
        _files[item.path] = await _digest(item);
      } else {
        throw const FileSystemException('Onverwacht item in Git-werkmap');
      }
    }
    _dirs.add(dir);
  }

  // Een eerder gelezen map kan inmiddels door een link zijn vervangen.
  // Controleer vanaf git_mirror tot en met de map van het bestand.
  Future<void> _checkDirectory(Directory dir) async {
    final parent = root.parent;
    final segments = p.split(p.relative(dir.path, from: parent.path));
    var path = parent.parent.path;
    for (final segment in [p.basename(parent.path), ...segments]) {
      path = p.join(path, segment);
      if (await FileSystemEntity.type(path, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const FileSystemException('Git-werkmap gewijzigd');
      }
    }
  }

  /// Lees ook grote mediabestanden in delen. Een tijdstempel of lengte kan
  /// gelijk blijven terwijl de inhoud verandert.
  Future<Digest> _digest(File file) async {
    await _checkDirectory(file.parent);
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw const FileSystemException('Geen gewoon bestand in Git-werkmap');
    }
    return sha256.bind(file.openRead()).first;
  }

  /// Verwijder uitsluitend gecontroleerde bestanden. Als er intussen nieuw
  /// werk bijkomt, gaat het niet mee in een recursieve mapverwijdering.
  Future<void> remove() async {
    for (final entry in _files.entries) {
      final file = File(entry.key);
      if (await _digest(file) != entry.value) {
        throw const FileSystemException(
          'Git-concept gewijzigd tijdens opruimen',
        );
      }
      await _checkDirectory(file.parent);
      await file.delete();
    }
    for (final dir in _dirs) {
      await _checkDirectory(dir);
      await dir.delete();
    }
  }
}
