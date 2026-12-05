// Part of the file_service library — see file_service.dart.
// Split out for navigability (zelfstandig `.ocideckstyle`-stijlprofiel); all
// imports live in the main library file. Publieke extension:
// buildStyleProfileBytes/exportStyleProfile/importStyleProfileBytes/
// importStyleProfile worden buiten de library aangeroepen (settings_dialog).
part of '../file_service.dart';

/// Herkenningsmarker van een zelfstandig stijlprofiel-bestand. Een import die
/// deze niet ziet weigert het bestand: zonder marker is willekeurige JSON (of
/// een ander OciDeck-bestand) niet te onderscheiden van een profiel.
const _styleProfileMarker = 'style-profile';

/// Versie van het envelope-formaat. Een hoger nummer in een bestand komt uit
/// een nieuwere OciDeck en wordt geweigerd in plaats van half gelezen.
const _styleProfileFormatVersion = 3;

/// Leesbare JSON (2-spatie indent) voor handmatig bewerkbare `.ocideckstyle`-
/// bestanden. `jsonDecode` aan de import-kant leest zowel compacte als pretty
/// JSON, dus de round-trip blijft heel.
const _styleProfileEncoder = JsonEncoder.withIndent('  ');

enum StyleAssetPart {
  logo,
  logoDark,
  documentLogo,
  brandStrip,
  titleBackground,
  contentBackground,
  closingImage,
  bodyFont,
  headingFont,
}

enum StyleAssetReason { unavailable, tooLarge, invalid, notRestored, external }

typedef StyleAssetIssue = ({
  StyleAssetPart part,
  StyleAssetReason reason,
  String? detail,
});

StyleAssetIssue _styleIssue(
  StyleAssetPart part,
  StyleAssetReason reason, [
  String? detail,
]) => (part: part, reason: reason, detail: detail);

final _styleLocalWindowsPath = RegExp(r'^[A-Za-z]:[\\/]');

Iterable<String> _closingImageSources(String markdown) => {
  ...inlineImagePaths(markdown),
  ...htmlImagePaths(markdown),
};

String _rewriteClosingImages(String markdown, String? Function(String) map) =>
    rewriteHtmlImagePaths(rewriteInlineImagePaths(markdown, map), map);

bool _isLocalClosingImage(String source) {
  final path = source.startsWith('<') && source.endsWith('>')
      ? source.substring(1, source.length - 1)
      : source;
  if (_styleLocalWindowsPath.hasMatch(path)) return true;
  final scheme = Uri.tryParse(path)?.scheme.toLowerCase();
  return scheme == null ||
      scheme.isEmpty ||
      scheme == 'file' ||
      scheme == 'mem';
}

/// Waarom een stijlprofiel-bestand geen profiel opleverde. [cancelled] is een
/// bewuste keuze van de gebruiker (geen melding tonen); de rest verdient uitleg
/// in de UI in plaats van een stil mislukken. Spiegelt [ImageImportFailure].
enum StyleProfileImportFailure {
  cancelled,
  tooLarge,
  invalid,
  unsupportedVersion,
  memoryBudgetExceeded,

  /// Het gekozen bestand kon niet worden gelezen — geen toegang of weggevallen
  /// — los van [invalid], dat zegt "de inhoud deugt niet" (#2884).
  unreadable,
}

/// Uitkomst van een import: het [profile] bij succes, anders een [failure].
class StyleProfileImportOutcome {
  final ThemeProfile? profile;
  final StyleProfileImportFailure? failure;

  /// True wanneer een ingesloten stijlafbeelding niet kon worden teruggezet.
  /// Het profiel is dan bruikbaar, maar mist een logo of merkstrook.
  final bool logoOmitted;
  final List<StyleAssetIssue> assetIssues;

  const StyleProfileImportOutcome.success(
    this.profile, {
    this.logoOmitted = false,
    this.assetIssues = const [],
  }) : failure = null;

  const StyleProfileImportOutcome.failed(this.failure)
    : profile = null,
      logoOmitted = false,
      assetIssues = const [];
}

Future<({String? path, bool budgetExceeded})> _materializeStyleLogoSafely(
  Future<String?> Function() materialize,
) async {
  try {
    return (path: await materialize(), budgetExceeded: false);
  } on WebAssetBudgetExceeded catch (e) {
    logWarning('FileService: webgeheugen voor stijllogo vol', e);
    return (path: null, budgetExceeded: true);
  }
}

/// Uitkomst van een export.
class StyleProfileExportOutcome {
  /// False wanneer de gebruiker de opslaan-dialoog afbrak — of, op web, wanneer
  /// de browser de download niet aannam. Zie [downloadRefused] voor het
  /// verschil: het eerste is een besluit, het tweede een fout.
  final bool saved;

  /// True wanneer de browser de download weigerde (#1902). Afbreken is stil;
  /// dit hoort de gebruiker te horen, want hij heeft niets afgebroken.
  final bool downloadRefused;

  /// True wanneer het profiel een eigen stijlafbeelding had die niet kon worden
  /// ingesloten (bestand weg, of de mem:-store leeg na een herlaad).
  final bool logoOmitted;
  final List<StyleAssetIssue> assetIssues;

  const StyleProfileExportOutcome({
    required this.saved,
    this.logoOmitted = false,
    this.downloadRefused = false,
    this.assetIssues = const [],
  });
}

/// De bytes van een profielbestand plus of een stijlafbeelding moest ontbreken.
class StyleProfileBytes {
  final Uint8List bytes;
  final bool logoOmitted;

  final List<StyleAssetIssue> assetIssues;

  const StyleProfileBytes(
    this.bytes, {
    required this.logoOmitted,
    this.assetIssues = const [],
  });
}

bool _withinLogoCap(Uint8List? bytes) =>
    bytes != null &&
    bytes.isNotEmpty &&
    bytes.length <= FileService.maxStyleProfileLogoBytes;

/// De ingesloten logo-bytes uit een envelope, of null wanneer er geen zijn of
/// ze niet deugen. Het meegestuurde `mime`-veld wordt genegeerd: het type komt
/// uit de bytes zelf, zodat een bestand geen ander formaat kan voorwenden.
({Uint8List bytes, String mime})? _embeddedLogo(Object? raw) {
  if (raw is! Map) return null;
  final data = raw['data'];
  if (data is! String) return null;
  try {
    final bytes = base64.decode(data);
    if (!_withinLogoCap(bytes)) return null;
    final mime = ImageService.imageMimeFromBytes(bytes);
    if (mime == null) return null;
    return (bytes: bytes, mime: mime);
  } catch (e) {
    logWarning('FileService: ingesloten logo onleesbaar', e);
    return null;
  }
}

/// Leest een door de gebruiker vertrouwd stijllogo voor een render/export.
/// Anders dan documentafbeeldingen mag dit buiten de projectmap staan.
Future<Uint8List?> readStyleLogoBytes(
  String path, {
  String? projectPath,
}) async {
  try {
    if (WebAssetStore.isMemPath(path)) {
      final bytes = WebAssetStore.bytesFor(path);
      return _withinLogoCap(bytes) ? bytes : null;
    }
    if (kIsWeb) return null;
    final resolved = resolveTrustedAssetPath(path, projectPath);
    if (resolved == null) return null;
    final file = File(resolved);
    if (!await file.exists() ||
        await file.length() > FileService.maxStyleProfileLogoBytes) {
      return null;
    }
    final bytes = await file.readAsBytes();
    return _withinLogoCap(bytes) ? bytes : null;
  } catch (e) {
    logWarning('FileService: logo voor stijlprofiel-export onleesbaar', e);
    return null;
  }
}

Future<({Map<String, Object?>? embedded, StyleAssetReason? reason})>
_encodeStyleLogo(String? path, String? projectPath) async {
  final trimmed = path?.trim();
  if (trimmed == null || trimmed.isEmpty) return (embedded: null, reason: null);
  if (isBundledAssetPath(trimmed)) {
    try {
      await rootBundle.load(bundledAssetKey(trimmed));
      return (embedded: null, reason: null);
    } catch (e) {
      return (embedded: null, reason: StyleAssetReason.unavailable);
    }
  }
  try {
    final resolved = resolveTrustedAssetPath(trimmed, projectPath);
    if (resolved != null && !WebAssetStore.isMemPath(trimmed)) {
      final file = File(resolved);
      if (await file.exists() &&
          await file.length() > FileService.maxStyleProfileLogoBytes) {
        return (embedded: null, reason: StyleAssetReason.tooLarge);
      }
    }
  } on FileSystemException {
    return (embedded: null, reason: StyleAssetReason.unavailable);
  }
  final bytes = await readStyleLogoBytes(trimmed, projectPath: projectPath);
  if (bytes == null) {
    return (embedded: null, reason: StyleAssetReason.unavailable);
  }
  final mime = ImageService.imageMimeFromBytes(bytes);
  return mime == null
      ? (embedded: null, reason: StyleAssetReason.invalid)
      : (embedded: {'mime': mime, 'data': base64.encode(bytes)}, reason: null);
}

Future<String?> _materializeStyleLogo(
  Uint8List bytes,
  String mime,
  String profileName,
  Directory? baseDir,
) async {
  final ext = ImageService.extensionForImageMime(mime);
  if (kIsWeb) {
    return WebAssetStore.put(
      bytes,
      name: '${sanitizeFilename(profileName, fallback: 'stijlprofiel')}.$ext',
    );
  }
  try {
    final base = baseDir ?? await getApplicationSupportDirectory();
    final dir = Directory(p.join(base.path, 'style_logos'));
    await dir.create(recursive: true);
    final target = File(p.join(dir.path, '${const Uuid().v4()}.$ext'));
    await writeBytesAtomic(target, bytes);
    return target.path;
  } catch (e) {
    logWarning('FileService: logo van stijlprofiel niet weggeschreven', e);
    return null;
  }
}

StyleProfileBytes _encodeStyleProfileEnvelope(
  Map<String, Object?> envelope,
  List<StyleAssetIssue> issues,
) {
  final profile = envelope['profile']! as Map<String, Object?>;
  Uint8List encode() {
    if (issues.isNotEmpty) {
      envelope['assetIssues'] = [
        for (final issue in issues)
          {
            'part': issue.part.name,
            'reason': issue.reason.name,
            'detail': ?issue.detail,
          },
      ];
    }
    return Uint8List.fromList(
      utf8.encode(_styleProfileEncoder.convert(envelope)),
    );
  }

  var bytes = encode();
  if (bytes.length > FileService.maxStyleProfileBytes) {
    final closing = profile['closingSlideMarkdown']! as String;
    final replaced = _rewriteClosingImages(closing, (path) {
      if (!path.startsWith('data:image/')) return null;
      issues.add(
        _styleIssue(StyleAssetPart.closingImage, StyleAssetReason.tooLarge),
      );
      return 'style-omitted:closing-image';
    });
    profile['closingSlideMarkdown'] = replaced;
    if (replaced != closing) bytes = encode();
  }
  const removable = {
    'logoDark': StyleAssetPart.logoDark,
    'documentLogo': StyleAssetPart.documentLogo,
    'brandStrip': StyleAssetPart.brandStrip,
  };
  for (final entry in removable.entries) {
    if (bytes.length <= FileService.maxStyleProfileBytes) break;
    if (envelope.remove(entry.key) == null) continue;
    issues.add(_styleIssue(entry.value, StyleAssetReason.tooLarge));
    bytes = encode();
  }
  final backgrounds = bytes.length > FileService.maxStyleProfileBytes
      ? envelope.remove('slideBackgroundImages')
      : null;
  if (backgrounds is Map) {
    for (final key in backgrounds.keys) {
      issues.add(
        _styleIssue(_backgroundPart(key), StyleAssetReason.tooLarge, '$key'),
      );
    }
    bytes = encode();
  }
  final fontFamilies = envelope['fontFamilies'];
  if (bytes.length > FileService.maxStyleProfileBytes && fontFamilies is Map) {
    for (final (key, part) in [
      ('heading', StyleAssetPart.headingFont),
      ('body', StyleAssetPart.bodyFont),
    ]) {
      if (bytes.length <= FileService.maxStyleProfileBytes) break;
      if (fontFamilies.remove(key) == null) continue;
      issues.add(_styleIssue(part, StyleAssetReason.tooLarge));
      bytes = encode();
    }
  }
  if (bytes.length > FileService.maxStyleProfileBytes &&
      envelope.remove('logo') != null) {
    issues.add(_styleIssue(StyleAssetPart.logo, StyleAssetReason.tooLarge));
    bytes = encode();
  }
  return StyleProfileBytes(
    bytes,
    logoOmitted: issues.any(
      (issue) =>
          issue.part != StyleAssetPart.bodyFont &&
          issue.part != StyleAssetPart.headingFont,
    ),
    assetIssues: List.unmodifiable(issues),
  );
}

StyleAssetPart _backgroundPart(Object? slot) => slot == 'title'
    ? StyleAssetPart.titleBackground
    : StyleAssetPart.contentBackground;

Future<String> _embedClosingImages(
  String markdown,
  String? projectPath,
  List<StyleAssetIssue> issues,
) async {
  final replacements = <String, String>{};
  for (final source in _closingImageSources(markdown)) {
    if (!_isLocalClosingImage(source)) continue;
    var path = source.startsWith('<') && source.endsWith('>')
        ? source.substring(1, source.length - 1)
        : source;
    if (Uri.tryParse(path) case final uri? when uri.isScheme('file')) {
      try {
        path = uri.toFilePath();
      } on UnsupportedError {
        path = '';
      } on ArgumentError {
        path = '';
      }
    }
    final asset = await _encodeStyleLogo(path, projectPath);
    final embedded = asset.embedded;
    if (embedded == null) {
      issues.add(
        _styleIssue(
          StyleAssetPart.closingImage,
          asset.reason ?? StyleAssetReason.unavailable,
          p.posix.basename(path.replaceAll('\\', '/')),
        ),
      );
      replacements[source] = 'style-omitted:closing-image';
    } else {
      replacements[source] =
          'data:${embedded['mime']};base64,${embedded['data']}';
    }
  }
  return _rewriteClosingImages(markdown, (path) => replacements[path]);
}

List<StyleAssetIssue> _readStyleIssues(Object? value) {
  if (value is! List) return [];
  final issues = <StyleAssetIssue>[];
  for (final issue in value.take(50).whereType<Map<Object?, Object?>>()) {
    final part = StyleAssetPart.values
        .where((part) => part.name == issue['part'])
        .firstOrNull;
    final reason = StyleAssetReason.values
        .where((reason) => reason.name == issue['reason'])
        .firstOrNull;
    if (part == null || reason == null) continue;
    final detail = issue['detail'];
    final label = detail is String
        ? String.fromCharCodes(detail.runes.take(80))
        : null;
    issues.add(_styleIssue(part, reason, label));
  }
  return issues;
}

Future<String?> _materializeImportedStyleLogo(
  Uint8List bytes,
  String profileName,
) async {
  if (!_withinLogoCap(bytes)) return null;
  final mime = ImageService.imageMimeFromBytes(bytes);
  if (mime == null) return null;
  return _materializeStyleLogo(bytes, mime, profileName, null);
}

Future<({String? path, bool omitted, bool budgetExceeded})> _restoreStyleImage(
  String? path,
  Object? raw,
  String name,
  Directory? baseDir,
) async {
  final embedded = _embeddedLogo(raw);
  if (embedded != null) {
    final materialized = await _materializeStyleLogoSafely(
      () => _materializeStyleLogo(embedded.bytes, embedded.mime, name, baseDir),
    );
    return (
      path: materialized.path,
      omitted: materialized.path == null,
      budgetExceeded: materialized.budgetExceeded,
    );
  }
  if (raw != null) return (path: null, omitted: true, budgetExceeded: false);
  final source = path?.trim();
  if (source == null || source.isEmpty) {
    return (path: path, omitted: false, budgetExceeded: false);
  }
  if (isBundledAssetPath(source) &&
      (await _encodeStyleLogo(source, null)).reason == null) {
    return (path: source, omitted: false, budgetExceeded: false);
  }
  return (path: null, omitted: true, budgetExceeded: false);
}

Future<ThemeProfile?> _restoreStyleImages(
  ThemeProfile profile,
  Map<String, Object?> envelope,
  Directory? baseDir,
  List<StyleAssetIssue> issues,
) async {
  final parts = [
    ('logo', profile.logoPath, StyleAssetPart.logo),
    ('logoDark', profile.logoDarkPath, StyleAssetPart.logoDark),
    ('documentLogo', profile.documentLogoPath, StyleAssetPart.documentLogo),
    ('brandStrip', profile.brandStripPath, StyleAssetPart.brandStrip),
  ];
  var restored = profile;
  for (final (key, path, part) in parts) {
    final asset = await _restoreStyleImage(
      path,
      envelope[key],
      '${profile.name} $key',
      baseDir,
    );
    if (asset.budgetExceeded) return null;
    if (asset.omitted) {
      issues.add(_styleIssue(part, StyleAssetReason.notRestored));
    }
    restored = switch (part) {
      StyleAssetPart.logo => restored.copyWith(
        logoPath: asset.path,
        clearLogo: asset.path == null,
      ),
      StyleAssetPart.logoDark => restored.copyWith(
        logoDarkPath: asset.path,
        clearLogoDark: asset.path == null,
      ),
      StyleAssetPart.documentLogo => restored.copyWith(
        documentLogoPath: asset.omitted ? '' : asset.path,
      ),
      StyleAssetPart.brandStrip => restored.copyWith(
        brandStripPath: asset.path,
        clearBrandStrip: asset.path == null,
      ),
      _ => restored,
    };
  }
  return restored;
}

Future<StyleProfileBytes> _buildStyleProfileBytes(
  ThemeProfile profile,
  String? projectPath,
) async {
  final json = profile.toJson();
  final backgrounds = <String, Object?>{};
  final issues = <StyleAssetIssue>[];
  for (final entry in profile.slideBackgroundImages.entries) {
    final asset = await _encodeStyleLogo(entry.value, projectPath);
    if (asset.embedded != null) backgrounds[entry.key] = asset.embedded;
    if (asset.reason case final reason?) {
      issues.add(_styleIssue(_backgroundPart(entry.key), reason, entry.key));
    }
  }
  final bundledBackgrounds = profile.mapSlideBackgroundImages(
    (path) => isBundledAssetPath(path) ? path : null,
  );
  if (bundledBackgrounds.isEmpty) {
    json.remove('slideBackgroundImages');
  } else {
    json['slideBackgroundImages'] = bundledBackgrounds;
  }
  final logo = await _encodeStyleLogo(profile.logoPath, projectPath);
  final logoDark = await _encodeStyleLogo(profile.logoDarkPath, projectPath);
  final brandStrip = await _encodeStyleLogo(
    profile.brandStripPath,
    projectPath,
  );
  final documentLogo = await _encodeStyleLogo(
    profile.documentLogoPath,
    projectPath,
  );
  if (profile.logoPath?.trim().isNotEmpty == true &&
      !isBundledAssetPath(profile.logoPath!.trim())) {
    json['logoPath'] = null;
  }
  if (profile.logoDarkPath?.trim().isNotEmpty == true &&
      !isBundledAssetPath(profile.logoDarkPath!.trim())) {
    json['logoDarkPath'] = null;
  }
  if (profile.brandStripPath?.trim().isNotEmpty == true &&
      !isBundledAssetPath(profile.brandStripPath!.trim())) {
    json['brandStripPath'] = null;
  }
  if (profile.documentLogoPath?.trim().isNotEmpty == true &&
      !isBundledAssetPath(profile.documentLogoPath!.trim())) {
    json['documentLogoPath'] = '';
  }
  final envelope = <String, Object?>{
    'ocideck': _styleProfileMarker,
    'version': brandStrip.embedded == null ? 1 : 2,
    'profile': json,
    'logo': ?logo.embedded,
    'logoDark': ?logoDark.embedded,
    'documentLogo': ?documentLogo.embedded,
    'brandStrip': ?brandStrip.embedded,
    if (backgrounds.isNotEmpty) 'slideBackgroundImages': backgrounds,
  };
  final imageIssues = {
    StyleAssetPart.logo: logo.reason,
    StyleAssetPart.logoDark: logoDark.reason,
    StyleAssetPart.documentLogo: documentLogo.reason,
    StyleAssetPart.brandStrip: brandStrip.reason,
  };
  for (final entry in imageIssues.entries) {
    if (entry.value case final reason?) {
      issues.add(_styleIssue(entry.key, reason));
    }
  }
  json['closingSlideMarkdown'] = await _embedClosingImages(
    profile.closingSlideMarkdown,
    projectPath,
    issues,
  );
  if (_closingImageSources(
    json['closingSlideMarkdown']! as String,
  ).any((path) => path.startsWith('data:image/'))) {
    envelope['version'] = _styleProfileFormatVersion;
  }
  final fonts = await _collectStyleFonts(profile, json, issues);
  if (fonts.isNotEmpty) {
    envelope['fontFamilies'] = fonts;
    envelope['version'] = _styleProfileFormatVersion;
  }
  return _encodeStyleProfileEnvelope(envelope, issues);
}

Future<StyleProfileImportOutcome> _restoreStyleBackgrounds(
  ThemeProfile profile,
  Map<dynamic, dynamic> envelope,
  Directory? logoBaseDir,
  bool logoOmitted,
  List<StyleAssetIssue> issues,
) async {
  final rawBackgrounds = envelope['slideBackgroundImages'];
  final backgrounds = profile.mapSlideBackgroundImages(
    (path) => isBundledAssetPath(path) ? path : null,
  );
  if (rawBackgrounds is Map) {
    for (final slot in ThemeProfile.slideBackgroundSlots) {
      if (!rawBackgrounds.containsKey(slot)) continue;
      final embedded = _embeddedLogo(rawBackgrounds[slot]);
      if (embedded == null) {
        issues.add(
          _styleIssue(
            _backgroundPart(slot),
            StyleAssetReason.notRestored,
            slot,
          ),
        );
        logoOmitted = true;
        continue;
      }
      final materialized = await _materializeStyleLogoSafely(
        () => _materializeStyleLogo(
          embedded.bytes,
          embedded.mime,
          '${profile.name} achtergrond $slot',
          logoBaseDir,
        ),
      );
      if (materialized.budgetExceeded) {
        return const StyleProfileImportOutcome.failed(
          StyleProfileImportFailure.memoryBudgetExceeded,
        );
      }
      if (materialized.path case final path?) {
        backgrounds[slot] = path;
      } else {
        issues.add(
          _styleIssue(
            _backgroundPart(slot),
            StyleAssetReason.notRestored,
            slot,
          ),
        );
        logoOmitted = true;
      }
    }
  }
  return StyleProfileImportOutcome.success(
    profile.copyWith(slideBackgroundImages: backgrounds),
    logoOmitted: logoOmitted,
    assetIssues: List.unmodifiable(issues),
  );
}

Map<String, ThemeProfile> _resolveSlideStyleProfiles(
  FileService files,
  List<Slide> slides, {
  String? projectPath,
  Map<String, ThemeProfile> seed = const {},
}) {
  final names = usedSlideStyleNames(slides);
  if (names.isEmpty) return const {};
  final resolved = <String, ThemeProfile>{};
  final available = files._themeProfiles();
  for (final name in names) {
    final seeded = seed[name];
    if (seeded != null) {
      resolved[name] = seeded;
      continue;
    }
    for (final profile in available) {
      if (profile.name == name) {
        resolved[name] = files.resolveThemeProfile(
          profile,
          projectPath: projectPath,
        );
        break;
      }
    }
  }
  return resolved;
}

extension FileServiceStyleProfile on FileService {
  /// De stijlprofielen uit de instellingen — de namen waarnaar een
  /// stijlmarkering (`Slide.styleName`, #2996) kan wijzen.
  List<ThemeProfile> get themeProfiles => _themeProfiles();

  /// Resolveert de profielen waar de stijlmarkeringen van [slides] naar wijzen
  /// — de [Deck.slideStyles]-map.
  ///
  /// [seed] zijn al opgeloste profielen: de meegedragen stijlen van een pakket
  /// (`ocideck-styles.json`), of de map van het vorige deck na een herparse.
  /// Zij winnen van de instellingenlijst — een deck dat zijn eigen stijl
  /// meedroeg behoudt die, ook als hier geen gelijknamig profiel bestaat. Een
  /// naam die niets raakt komt niet in de map; zijn dia's vallen bij het
  /// renderen op de deckstijl terug, net als bij `resolveDocumentStyleProfile`.
  Map<String, ThemeProfile> resolveSlideStyles(
    List<Slide> slides, {
    String? projectPath,
    Map<String, ThemeProfile> seed = const {},
  }) => _resolveSlideStyleProfiles(
    this,
    slides,
    projectPath: projectPath,
    seed: seed,
  );

  /// Bestandsnaam-veilige variant van een profielnaam. Gedeelde sanitizer uit
  /// `lib/utils/safe_filename.dart`; een profielnaam is vrije invoer, dus `/`
  /// en `..` moeten weg voordat hij een pad wordt.
  String _safeProfileFileName(String name) =>
      sanitizeFilename(name, fallback: 'stijlprofiel');

  /// Bewaar logo-bytes uit een presentatie via dezelfde duurzame route als
  /// een geïmporteerd `.ocideckstyle`-bestand. Zo belandt op desktop geen
  /// tijdelijk `mem:`-pad in de instellingen en blijft het profiel na een
  /// herstart bruikbaar.
  Future<String?> materializeImportedStyleLogo(
    Uint8List bytes, {
    required String profileName,
  }) => _materializeImportedStyleLogo(bytes, profileName);

  /// Bouw de bytes van een `.ocideckstyle`-bestand: het profiel als JSON in een
  /// envelope met marker en versie.
  ///
  /// Een eigen logo reist als ingesloten base64 mee en `logoPath` gaat leeg het
  /// bestand in — het lokale pad zegt de ontvanger niets en zou de gebruikersnaam
  /// van de afzender lekken. Een ingebouwd `asset:`-logo blijft juist een
  /// verwijzing: elke installatie draagt dezelfde bundel.
  Future<StyleProfileBytes> buildStyleProfileBytes(
    ThemeProfile profile, {
    String? projectPath,
  }) => _buildStyleProfileBytes(profile, projectPath);

  /// Schrijf [profile] weg als `.ocideckstyle`. Op web biedt de browser het
  /// bestand als download aan; op desktop kiest de gebruiker een bestemming en
  /// schrijven we atomisch (zelfde splitsing als de pakket-export).
  Future<StyleProfileExportOutcome> exportStyleProfile(
    ThemeProfile profile, {
    String? projectPath,
    Future<bool> Function(List<StyleAssetIssue>)? confirmPartial,
  }) async {
    final built = await buildStyleProfileBytes(
      profile,
      projectPath: projectPath,
    );
    if (built.bytes.length > FileService.maxStyleProfileBytes) {
      throw const FormatException(
        'Style profile exceeds the export size limit',
      );
    }
    if (built.assetIssues.isNotEmpty &&
        confirmPartial != null &&
        !await confirmPartial(built.assetIssues)) {
      return StyleProfileExportOutcome(
        saved: false,
        assetIssues: built.assetIssues,
      );
    }
    const ext = FileService.styleProfileExtension;
    final name = '${_safeProfileFileName(profile.name)}.$ext';

    if (deliversByDownload) {
      final delivered = deliverAsDownload([
        (name: name, bytes: built.bytes),
      ], bundleName: bundleNameFor(name));
      return StyleProfileExportOutcome(
        saved: delivered != null,
        logoOmitted: built.logoOmitted,
        assetIssues: built.assetIssues,
        downloadRefused: delivered == null,
      );
    }
    final dest = await _saveDestination(
      dialogTitle: _d('Stijlprofiel exporteren'),
      fileName: name,
    );
    if (dest == null) {
      return StyleProfileExportOutcome(
        saved: false,
        logoOmitted: built.logoOmitted,
        assetIssues: built.assetIssues,
      );
    }
    final target = withExtension(dest, '.$ext');
    await writeBytesAtomic(File(target), built.bytes);
    return StyleProfileExportOutcome(
      saved: true,
      logoOmitted: built.logoOmitted,
      assetIssues: built.assetIssues,
    );
  }

  /// Lees een `.ocideckstyle`-envelope naar een profiel. Doet géén naam-uniek-
  /// making: dat regelt `saveThemeProfile` al bij het opslaan.
  ///
  /// [logoBaseDir] overschrijft de app-support-map waar een ingesloten logo
  /// belandt (tests), net als `RecoveryService(baseDir:)`.
  Future<StyleProfileImportOutcome> importStyleProfileBytes(
    List<int> bytes, {
    Directory? logoBaseDir,
  }) async {
    if (bytes.isEmpty || bytes.length > FileService.maxStyleProfileBytes) {
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.tooLarge,
      );
    }
    final Map<String, Object?> envelope;
    try {
      final decoded = jsonDecodeGuarded(utf8.decode(bytes));
      if (decoded is! Map<String, Object?>) {
        return const StyleProfileImportOutcome.failed(
          StyleProfileImportFailure.invalid,
        );
      }
      envelope = decoded;
    } catch (e) {
      logWarning('FileService: stijlprofiel-bestand onleesbaar', e);
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.invalid,
      );
    }

    if (envelope['ocideck'] != _styleProfileMarker) {
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.invalid,
      );
    }
    final version = envelope['version'];
    if (version is! num || version > _styleProfileFormatVersion) {
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.unsupportedVersion,
      );
    }
    final raw = envelope['profile'];
    if (raw is! Map<String, Object?>) {
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.invalid,
      );
    }

    // fromJson is de gehardende poort: kleuren en lettertypes uit een vreemd
    // bestand komen nooit ongevalideerd in de CSS terecht.
    var profile = ThemeProfile.fromJson(raw);
    final issues = _readStyleIssues(envelope['assetIssues']);
    final unsafe = _closingImageSources(
      profile.closingSlideMarkdown,
    ).where(_isLocalClosingImage).toSet();
    if (unsafe.isNotEmpty) {
      profile = profile.copyWith(
        closingSlideEnabled: false,
        closingSlideMarkdown: _rewriteClosingImages(
          profile.closingSlideMarkdown,
          (path) =>
              unsafe.contains(path) ? 'style-omitted:closing-image' : null,
        ),
      );
      issues.add(
        _styleIssue(StyleAssetPart.closingImage, StyleAssetReason.notRestored),
      );
    }
    final images = await _restoreStyleImages(
      profile,
      envelope,
      logoBaseDir,
      issues,
    );
    if (images == null) {
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.memoryBudgetExceeded,
      );
    }
    profile = images;
    final logoOmitted = issues.any(
      (issue) =>
          issue.reason == StyleAssetReason.notRestored &&
          const {
            StyleAssetPart.logo,
            StyleAssetPart.logoDark,
            StyleAssetPart.documentLogo,
            StyleAssetPart.brandStrip,
          }.contains(issue.part),
    );
    profile = await _restoreStyleFonts(
      profile,
      envelope['fontFamilies'],
      logoBaseDir,
      issues,
    );
    return _restoreStyleBackgrounds(
      profile,
      envelope,
      logoBaseDir,
      logoOmitted,
      issues,
    );
  }

  /// Kies een `.ocideckstyle`-bestand en lees het uit. `readAsBytes` levert op
  /// web én desktop bytes, zodat één pad volstaat (web kent geen bestandspad).
  ///
  /// FileType.any, geen `allowedExtensions`: dat filter grijst de zelfverzonnen
  /// `.ocideckstyle` juist úit op macOS (geen UTI) — zelfde reden als bij
  /// [FileService.pickPackageFile]. [importStyleProfileBytes] toetst daarna de
  /// JSON-envelop met de `ocideck`-marker.
  Future<StyleProfileImportOutcome> importStyleProfile() async {
    final PlatformFile file;
    try {
      // Zie _pickPathsGated: een gefaald kiezerproces is "niets gekozen",
      // geen ongegrepene fout in het instellingenvenster.
      final picked = await FilePicker.pickFile(
        dialogTitle: _d('Stijlprofiel importeren'),
        type: FileType.any,
      );
      if (picked == null) {
        return const StyleProfileImportOutcome.failed(
          StyleProfileImportFailure.cancelled,
        );
      }
      file = picked;
    } catch (e) {
      logWarning('FileService.importStyleProfile: kiezer faalde', e);
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.unreadable,
      );
    }
    // Stat en lees onder één vangst: verdwijnt het bestand tussen kiezen en
    // lezen — of weigert de toegang — dan ontsnapte hier een
    // FileSystemException uit de instellingenknop (#2884).
    try {
      // file_picker 13 onderscheidt een echt leeg bestand van een mislukte
      // lengtemeting. Bij die laatste mogen we niet alsnog onbegrensd inlezen:
      // dit pad bewaakt de geheugencap en faalt daarom dicht.
      final length = file.lengthSync() ?? await file.length();
      if (length == null) {
        return const StyleProfileImportOutcome.failed(
          StyleProfileImportFailure.invalid,
        );
      }
      if (length > FileService.maxStyleProfileBytes) {
        return const StyleProfileImportOutcome.failed(
          StyleProfileImportFailure.tooLarge,
        );
      }
      final bytes = await file.readAsBytes();
      return await importStyleProfileBytes(bytes);
    } on FileSystemException catch (e) {
      logWarning('FileService.importStyleProfile: bron niet leesbaar', e);
      return const StyleProfileImportOutcome.failed(
        StyleProfileImportFailure.unreadable,
      );
    }
  }
}
