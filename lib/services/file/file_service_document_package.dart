part of '../file_service.dart';

const documentPackageExtension = 'ocideckdoc';
const documentPackageManifest = 'ocideck-document.json';
const _documentPackageVersion = 2;
const _documentPackageFormat = 'ocideck-document';

bool isDocumentPackagePath(String path) =>
    p.extension(path).toLowerCase() == '.$documentPackageExtension';

final _documentPackageImageName = RegExp(
  r'^images/image-[1-9][0-9]*\.(?:png|jpg|gif|bmp|webp|svg)$',
);
final _documentPackageAttachmentName = RegExp(
  r'^attachments/[1-9][0-9]*-[A-Za-z0-9_-]{1,60}(?:\.[A-Za-z0-9]{1,12})?$',
);
final _documentPackageAudioName = RegExp(
  r'^media/transcript-audio(?:\.[A-Za-z0-9]{1,12})?$',
);
final _memoryTranscriptAudioName = RegExp(
  r'^media/ocideck-memory-([a-f0-9-]{36})(?:\.[A-Za-z0-9]{1,12})?$',
);
final _documentPackageMdName = RegExp(
  r'^[\p{L}\p{N}_-]{1,60}\.md$',
  unicode: true,
);
final _windowsDeviceStem = RegExp(
  r'^(?:con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³])$',
  caseSensitive: false,
);

String documentPackageFileName(String title) =>
    '${_documentPackageStem(title)}.$documentPackageExtension';

String _documentPackageStem(String title) {
  final safe = sanitizeFilename(title, fallback: 'document');
  final stem = String.fromCharCodes(safe.runes.take(60));
  return _windowsDeviceStem.hasMatch(stem) ? '_$stem' : stem;
}

/// Een lokale verwijzing kon niet worden opgenomen. De export schrijft pas
/// nadat alle vereiste leden zijn gelezen en gecontroleerd.
class DocumentPackageAssetUnavailable implements Exception {
  const DocumentPackageAssetUnavailable(this.path);

  final String path;
}

extension FileServiceDocumentPackage on FileService {
  Future<String?> pickDocumentPackageDestination(
    String title, {
    String? initialDirectory,
  }) => _saveDestination(
    dialogTitle: _d('Pakket exporteren'),
    fileName: documentPackageFileName(title),
    initialDirectory: initialDirectory,
  );
}

Future<Uint8List> buildDocumentPackageBytes(
  MarkdownDocument document, {
  required String title,
  String? projectPath,
}) async {
  if (_providedContentOverCap(document.source)) {
    throw const PackageBudgetExceeded(
      usedBytes: 0,
      limitBytes: FileService.maxDeckMarkdownBytes,
    );
  }
  if (MarkdownService().sniffFrontmatter(document.source).marp ||
      MarkdownSafetyScanner.scan(document.source).isNotEmpty) {
    throw const FormatException('Expected safe document Markdown');
  }
  final imageService = ImageService();
  final archive = Archive();
  final budget = _PackageBudget(FileService.maxPackageBytes);
  final mdName = '${_documentPackageStem(title)}.md';
  void add(String name, List<int> bytes) {
    if (archive.length >= FileService.maxPackageEntries) {
      throw const FormatException('Too many document package members');
    }
    budget.reserve(bytes.length);
    archive.add(ArchiveFile(name, bytes.length, bytes));
  }

  add(
    documentPackageManifest,
    utf8.encode(
      jsonEncode({
        'format': _documentPackageFormat,
        'version': _documentPackageVersion,
        'document': mdName,
      }),
    ),
  );
  final paths = <String>{};
  rewriteDocumentImageTargets(document.body, (path) {
    if (!_portableImageTarget(path)) paths.add(path);
    return null;
  });
  final packed = <String, String>{};
  for (final path in paths) {
    final mem = WebAssetStore.isMemPath(path);
    final sourceName = mem ? WebAssetStore.nameFor(path) ?? path : path;
    final imageRoot =
        !kIsWeb && projectPath == null && AssetStaging.isStagedPath(path)
        ? AssetStaging.rootPath
        : projectPath;
    final raw = mem
        ? WebAssetStore.bytesFor(path)
        : await imageService.readSlideAssetBytes(
            path,
            projectPath: imageRoot,
            maxBytes: min(
              ImageService.maxImageBytes,
              budget.limitBytes - budget._used,
            ),
          );
    final bytes = raw == null
        ? null
        : prepareImportedImageBytes(raw, name: sourceName);
    if (bytes == null) throw DocumentPackageAssetUnavailable(path);
    final mime = ImageService.imageMimeFromBytes(bytes);
    final extension = mime == null
        ? 'svg'
        : ImageService.extensionForImageMime(mime);
    final name = 'images/image-${packed.length + 1}.$extension';
    add(name, bytes);
    packed[path] = name;
  }
  final body = rewriteDocumentImageTargets(
    document.body,
    (path) => packed[path],
  );
  final withAttachments = await _packDocumentAttachments(
    body,
    projectPath,
    budget,
    add,
  );
  final withAudio = await _packDocumentAudio(
    withAttachments,
    projectPath,
    budget,
    add,
  );
  final source = await _inlinePackageDocumentCharts(withAudio, projectPath);
  final markdown = document.withBody(source).toBytes();
  if (markdown.length > FileService.maxDeckMarkdownBytes) {
    throw const PackageBudgetExceeded(
      usedBytes: 0,
      limitBytes: FileService.maxDeckMarkdownBytes,
    );
  }
  add(mdName, markdown);
  final zip = await _zipPackageArchive(archive, null);
  if (zip.length > FileService.maxPackageBytes) {
    throw const PackageBudgetExceeded(
      usedBytes: 0,
      limitBytes: FileService.maxPackageBytes,
    );
  }
  return zip;
}

/// Lees uitsluitend de door het manifest aangewezen bron. [entryCount]
/// komt uit de ZIP-directory en telt ook leden die de decoder samenvoegt
/// of overslaat. Zo kan een onvolledig archief geen geldig pakket worden.
({
  PackageEntry markdown,
  MarkdownDocument document,
  Map<String, Uint8List> images,
  Map<String, Uint8List> attachments,
})?
readDocumentPackage(List<PackageEntry> entries, {required int? entryCount}) {
  if (entries.length != entryCount) return null;
  final byName = {for (final entry in entries) entry.name: entry};
  final manifest = byName[documentPackageManifest];
  if (manifest == null || manifest.bytes.length > 4096) return null;

  try {
    final decoded = jsonDecode(utf8.decode(manifest.bytes));
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != _documentPackageFormat ||
        decoded['version'] is! int ||
        (decoded['version'] != 1 &&
            decoded['version'] != _documentPackageVersion)) {
      return null;
    }
    final name = decoded['document'];
    if (name is! String ||
        !_documentPackageMdName.hasMatch(name) ||
        _windowsDeviceStem.hasMatch(p.posix.basenameWithoutExtension(name))) {
      return null;
    }
    final markdown = byName[name];
    if (markdown == null ||
        markdown.bytes.length > FileService.maxDeckMarkdownBytes) {
      return null;
    }
    final source = decodeUtf8KeepingBomFlag(markdown.bytes);
    if (MarkdownService().sniffFrontmatter(source.text).marp) return null;
    final images = <String, Uint8List>{};
    final attachments = <String, Uint8List>{};
    for (final entry in entries) {
      if (entry.name == documentPackageManifest || entry.name == name) {
        continue;
      }
      if (decoded['version'] == _documentPackageVersion &&
          (_documentPackageAttachmentName.hasMatch(entry.name) ||
              _documentPackageAudioName.hasMatch(entry.name))) {
        attachments[entry.name] = entry.bytes;
        continue;
      }
      if (!_documentPackageImageName.hasMatch(entry.name)) return null;
      final img = prepareImportedImageBytes(entry.bytes, name: entry.name);
      if (img == null) return null;
      images[entry.name] = img;
    }
    final document = MarkdownDocument.parse(
      source.text,
      hasUtf8Bom: source.hasBom,
    );
    var referencesValid = true;
    rewriteDocumentImageTargets(document.body, (path) {
      if (!_portableImageTarget(path) && !images.containsKey(path)) {
        referencesValid = false;
      }
      return null;
    });
    if (decoded['version'] == _documentPackageVersion) {
      final referenced = <String>{};
      rewriteDocumentAttachmentTargets(document.body, (target) {
        final path = _localDocumentAttachmentPath(target);
        if (path != null) referenced.add(path);
        return null;
      });
      final audio = _documentTranscriptWithAudio(document.body)?.audioPath;
      if (audio != null) {
        if (!_documentPackageAudioName.hasMatch(audio)) return null;
        referenced.add(audio);
      }
      if (referenced.length != attachments.length ||
          !referenced.every(attachments.containsKey)) {
        return null;
      }
    }
    if (!referencesValid) return null;
    return (
      markdown: markdown,
      document: document,
      images: images,
      attachments: attachments,
    );
  } on FormatException {
    return null;
  }
}

/// A relative file link or one backed by the browser asset store.
String? _localDocumentAttachmentPath(String target) {
  if (WebAssetStore.isMemPath(target)) return target;
  final uri = Uri.tryParse(target);
  if (uri == null || uri.hasScheme || uri.hasAuthority || uri.path.isEmpty) {
    return null;
  }
  return Uri.decodeComponent(uri.path);
}

Future<String> _packDocumentAttachments(
  String body,
  String? projectPath,
  _PackageBudget budget,
  void Function(String, List<int>) add,
) async {
  final references = <String, String>{};
  rewriteDocumentAttachmentTargets(body, (target) {
    final path = _localDocumentAttachmentPath(target);
    if (path != null) references[target] = path;
    return null;
  });
  final packed = <String, String>{};
  final assets = ImageService();
  for (final path in references.values.toSet()) {
    final inMemory = WebAssetStore.isMemPath(path);
    final bytes = inMemory
        ? WebAssetStore.bytesFor(path)
        : await assets.readSlideAssetBytes(
            path,
            projectPath: projectPath,
            maxBytes: budget.limitBytes - budget._used,
          );
    if (bytes == null) throw DocumentPackageAssetUnavailable(path);
    final assetName = inMemory ? WebAssetStore.nameFor(path) ?? path : path;
    final basename = _documentAttachmentBasename(assetName);
    final stem = p
        .basenameWithoutExtension(basename)
        .replaceAll(RegExp('[^A-Za-z0-9_-]+'), '_');
    final shortStem = stem.isEmpty
        ? 'bestand'
        : stem.substring(0, min(60, stem.length));
    final name =
        'attachments/${packed.length + 1}-$shortStem'
        '${_portableAttachmentExtension(basename)}';
    add(name, bytes);
    packed[path] = name;
  }
  return rewriteDocumentAttachmentTargets(
    body,
    (target) => packed[references[target]],
  );
}

bool isDocumentPackageAudio(String path) =>
    _documentPackageAudioName.hasMatch(path) ||
    _memoryTranscriptAudioName.hasMatch(path);

/// Een interne browserverwijzing behoudt de relatieve vorm van de marker.
String? documentPackageAudioMemoryPath(String path) {
  final id = _memoryTranscriptAudioName.firstMatch(path)?[1];
  return id == null ? null : 'mem:$id';
}

TranscriptMarker? _documentTranscriptWithAudio(String body) {
  final transcript = detectTranscript(body);
  return transcript is ValidTranscript && transcript.marker.audioPath != null
      ? transcript.marker
      : null;
}

String _replaceTranscriptAudio(
  String body,
  TranscriptMarker marker,
  String path,
) {
  final line = marker.line.replaceFirst(
    'audio="${marker.audioPath}"',
    'audio="$path"',
  );
  return body.replaceFirst(marker.line, line);
}

Future<String> _packDocumentAudio(
  String body,
  String? projectPath,
  _PackageBudget budget,
  void Function(String, List<int>) add,
) async {
  final marker = _documentTranscriptWithAudio(body);
  if (marker == null) return body;
  final path = marker.audioPath!;
  final memoryPath = documentPackageAudioMemoryPath(path);
  final bytes = memoryPath == null
      ? await ImageService().readSlideAssetBytes(
          path,
          projectPath: projectPath,
          maxBytes: budget.limitBytes - budget._used,
        )
      : WebAssetStore.bytesFor(memoryPath);
  if (bytes == null) throw DocumentPackageAssetUnavailable(path);
  final name = 'media/transcript-audio${_portableAttachmentExtension(path)}';
  add(name, bytes);
  return _replaceTranscriptAudio(body, marker, name);
}

String materializeDocumentPackageAudio(
  String body,
  Map<String, Uint8List> attachments,
) {
  final marker = _documentTranscriptWithAudio(body);
  final path = marker?.audioPath;
  final bytes = path == null ? null : attachments[path];
  if (marker == null || path == null || bytes == null) return body;
  final key = WebAssetStore.put(bytes, name: path);
  final id = key.substring(WebAssetStore.scheme.length);
  return _replaceTranscriptAudio(
    body,
    marker,
    'media/ocideck-memory-$id${_portableAttachmentExtension(path)}',
  );
}

String _portableAttachmentExtension(String path) {
  final extension = p.extension(path);
  return RegExp(r'^\.[A-Za-z0-9]{1,12}$').hasMatch(extension) ? extension : '';
}

String _documentAttachmentBasename(String path) {
  final basename = p.posix.basename(path.replaceAll('\\', '/'));
  if (!_documentPackageAttachmentName.hasMatch(path)) return basename;
  return basename.substring(basename.indexOf('-') + 1);
}

/// Bied een aangeklikte pakketbijlage als bestand aan. Het bestand wordt pas
/// op verzoek gekopieerd of gedownload, zodat openen geen extern proces start.
Future<bool> offerDocumentPackageAttachment(
  String href, {
  String? projectPath,
}) async {
  final target = href.replaceFirst(RegExp(r"""\s+(?:"[^"]*"|'[^']*')$"""), '');
  final uri = Uri.tryParse(target);
  if (uri == null) return false;
  final reference = uri.removeFragment().toString();
  final path = documentPackageAudioMemoryPath(reference) ?? reference;
  final inMemory = WebAssetStore.isMemPath(path);
  if (!inMemory &&
      !_documentPackageAttachmentName.hasMatch(path) &&
      !_documentPackageAudioName.hasMatch(path)) {
    return false;
  }
  final bytes = inMemory
      ? WebAssetStore.bytesFor(path)
      : await ImageService().readSlideAssetBytes(
          path,
          projectPath: projectPath,
          maxBytes: FileService.maxPackageBytes,
        );
  if (bytes == null) return true;
  final name = _documentAttachmentBasename(
    inMemory ? WebAssetStore.nameFor(path) ?? path : path,
  );
  if (deliversByDownload) {
    deliverAsDownload([(name: name, bytes: bytes)], bundleName: name);
    return true;
  }
  try {
    final location = await getSaveLocation(suggestedName: name);
    if (location != null) await writeBytesAtomic(File(location.path), bytes);
  } on FileSystemException catch (error, stack) {
    logError('Saving a document attachment failed', error, stack);
  }
  return true;
}

bool _portableImageTarget(String path) =>
    path.startsWith('//') ||
    isBundledAssetPath(path) ||
    const {
      'http',
      'https',
      'data',
    }.contains(Uri.tryParse(path)?.scheme.toLowerCase());

Future<String> _inlinePackageDocumentCharts(
  String body,
  String? projectPath,
) async {
  final output = StringBuffer();
  var end = 0;
  for (final fence in markdownFenceRanges(body)) {
    final contentEnd = fence.contentEnd;
    if (fence.language != 'chart' || contentEnd == null) continue;
    final content = body.substring(fence.contentStart, contentEnd);
    final spec = ChartSpec.parse(content);
    final path = spec.source;
    if (path == null) continue;
    var filled = spec;
    if (!spec.hasInlineData) {
      final bytes = await ImageService().readSlideAssetBytes(
        path,
        projectPath: projectPath,
        maxBytes: FileService.maxChartDataBytes,
      );
      if (bytes == null) throw DocumentPackageAssetUnavailable(path);
      filled = spec.withData(utf8.decode(bytes), path: path);
      if (!filled.hasInlineData) throw DocumentPackageAssetUnavailable(path);
    }
    final newline = content.endsWith('\r\n') ? '\r\n' : '\n';
    output
      ..write(body.substring(end, fence.contentStart))
      ..write(
        filled.copyWith(clearSource: true).toBlock().replaceAll('\n', newline),
      )
      ..write(newline);
    end = contentEnd;
    if (output.length > FileService.maxDeckMarkdownBytes) {
      throw const PackageBudgetExceeded(
        usedBytes: 0,
        limitBytes: FileService.maxDeckMarkdownBytes,
      );
    }
  }
  return end == 0 ? body : (output..write(body.substring(end))).toString();
}

Future<ImportOutcome> _extractDocumentPackage(
  String parent,
  PackageEntry markdown,
  Map<String, Uint8List> images,
  Map<String, Uint8List> attachments,
) async {
  final Directory directory;
  try {
    await Directory(parent).create(recursive: true);
    // Claim de directory atomair. Twee imports van hetzelfde document krijgen
    // elk een werkbestand, ook als ze tegelijk uitpakken.
    final stem = p.posix.basenameWithoutExtension(markdown.name);
    directory = await Directory(parent).createTemp('$stem-');
  } on FileSystemException catch (error) {
    return ImportOutcome.failed(_classifyWriteFailure(error));
  }
  final assets = {...images, ...attachments};
  return _extractPackageToDir(directory, [
    markdown,
    for (final asset in assets.entries) (name: asset.key, bytes: asset.value),
  ], markdown);
}
