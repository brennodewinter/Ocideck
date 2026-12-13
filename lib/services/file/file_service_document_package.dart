part of '../file_service.dart';

const documentPackageExtension = 'ocideckdoc';
const documentPackageManifest = 'ocideck-document.json';
const _documentPackageVersion = 1;
const _documentPackageFormat = 'ocideck-document';

bool isDocumentPackagePath(String path) =>
    p.extension(path).toLowerCase() == '.$documentPackageExtension';

final _documentPackageImageName = RegExp(
  r'^images/image-[1-9][0-9]*\.(?:png|jpg|gif|bmp|webp|svg)$',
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
  final source = await _inlinePackageDocumentCharts(body, projectPath);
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
        decoded['version'] != _documentPackageVersion) {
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
    for (final entry in entries) {
      if (entry.name == documentPackageManifest || entry.name == name) {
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
    if (!referencesValid) return null;
    return (markdown: markdown, document: document, images: images);
  } on FormatException {
    return null;
  }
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
  return _extractPackageToDir(directory, [
    markdown,
    for (final image in images.entries) (name: image.key, bytes: image.value),
  ], markdown);
}
