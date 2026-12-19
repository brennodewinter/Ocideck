import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../models/asset_origin.dart';
import '../models/deck.dart';
import '../models/markdown_document.dart';
import '../services/document_integrity.dart';
import '../services/file/ociserve_import_save.dart';
import '../services/file_service.dart';
import '../services/markdown_service.dart';
import '../utils/utf8_bom.dart';

typedef OciServeWriter = Future<int> Function(Uint8List bytes);

/// Wat er met de laatste opslagopdracht is gebeurd. De bestandsbalk toont dit
/// blijvend naast de naam, want een snackbar verdwijnt of verstopt zich achter
/// een andere melding — precies wanneer het antwoord telt.
enum OciServeSaveState { none, saving, saved, failed }

/// In het geheugen van één geopend bestand. Een mislukte opslag valt nooit
/// terug op het lokale bestandssysteem of een browserdownload.
class OciServeEdit {
  OciServeEdit._(this.name, this._source, [OciServeWriter? write])
    : _write = _source == null
          ? write
          : _source.canWrite
          ? _source.save
          : null;

  final String name;
  final OciServeFileSource? _source;
  // Ook als de import niet kan worden teruggeschreven, mag de eigenaar
  // de opgeslagen versie delen. Een schrijfrecht als gast volstaat nooit.
  Uri? get shareUri => _source?.shareUri;
  Uri? get filesUri => _source?.filesUri;
  Future<Uri?> keikoUri() async => _source?.keikoUri();
  OciServeWriter? _write;
  OciServeImportSave? _import;
  bool _unsupported = false;
  bool _hasBom = false;
  Set<String>? _members;
  bool busy = false;
  OciServeSaveState saveState = OciServeSaveState.none;

  /// Vertaalde gebruikerstekst bij [OciServeSaveState.failed], bijvoorbeeld
  /// waarom de server de opslag weigerde.
  String? saveDetail;

  bool get canWrite =>
      _write != null && !_unsupported && (_source?.canWrite ?? true);
  bool get unsupported => _unsupported && _write != null;

  /// De eigenaar gaf geen schrijfrecht, of het werd ingetrokken (#3711):
  /// de inhoud krijgt geen bewerkingsoppervlak. Een formaat- of
  /// importbeperking ([unsupported]) is wél lokaal bewerkbaar — dat werk
  /// kan de bron toch niet bereiken en mag de gebruiker zelf wegschrijven.
  bool get readOnly => !canWrite && !unsupported;
  bool get limited => canWrite && _import != null;
  bool get saveUnconfirmed => _source?.saveUnconfirmed ?? false;
  OciServeFileSource? get source => _source;

  /// Een structurele wijziging blijft lokaal staan, maar hoort niet stil naar
  /// de bron. De controle bij het opslaan blijft de laatste grens.
  bool editFits({Deck? deck, MarkdownDocument? document}) {
    final converter = _import;
    if (!canWrite || converter == null) return true;
    return converter.acceptsEdit(deck: deck, document: document);
  }

  factory OciServeEdit.open(
    String name,
    Uint8List bytes, {
    OciServeWriter? write,
    OciServeFileSource? source,
  }) {
    assert(source == null || write == null);
    final edit = OciServeEdit._(name, source, write);
    if (edit._write == null) return edit;
    final zip = FileService.looksLikeZipBytes(bytes);
    switch (p.posix.extension(name).toLowerCase()) {
      case '.md':
      case '.markdown':
      case '.txt':
        edit._unsupported = zip;
        edit._hasBom = startsWithUtf8Bom(bytes);
      case '.ocideckdoc':
      case '.ocideck':
      case '.zip':
        // Nooit een versleuteld origineel vervangen door een open pakket.
        edit._unsupported = !zip || FileService.isEncryptedPackage(bytes);
      default:
        edit._unsupported = true;
    }
    return edit;
  }

  /// Een conversie kan alleen terug naar haar eigen bronformaat. De
  /// omzetter controleert ook bij iedere bewerking of dat zonder verlies kan.
  factory OciServeEdit.imported(
    String name,
    Uint8List bytes, {
    required OciServeFileSource source,
    Deck? deck,
    MarkdownDocument? document,
  }) {
    final edit = OciServeEdit._(name, source);
    if (edit._write != null) {
      edit._import = OciServeImportSave.open(
        name,
        bytes,
        deck: deck,
        document: document,
      );
      edit._unsupported = edit._import == null;
    }
    return edit;
  }

  /// Niet alle leden van een pakket hoeven in de editor zichtbaar te zijn.
  /// Voorkom dat een tekstwijziging ongemerkt bijlagen laat verdwijnen.
  void rememberPackage(List<PackageEntry> entries) {
    if (!canWrite) return;
    if (entries.where((e) => e.name.toLowerCase().endsWith('.md')).length !=
        1) {
      _unsupported = true;
      return;
    }
    _members = _assets(entries);
  }

  static Set<String> _assets(List<PackageEntry> entries) => {
    for (final entry in entries)
      if (!entry.name.toLowerCase().endsWith('.md') &&
          entry.name != documentPackageManifest &&
          entry.name != 'theme.json' &&
          !RegExp(
            r'\.(ink|user-notes|miauw|seal|dismissals)\.json$',
          ).hasMatch(entry.name))
        DocumentIntegrity.hashBytes(entry.bytes),
  };

  Future<Uint8List?> encode(
    FileService files, {
    Deck? deck,
    MarkdownDocument? document,
  }) async {
    if (!canWrite) return null;
    final converter = _import;
    if (converter != null) {
      return converter.encode(deck: deck, document: document);
    }
    final assets = _members;
    if (assets != null) {
      final result = document != null
          ? await buildDocumentPackageBytes(
              document,
              title: p.posix.basenameWithoutExtension(name),
            )
          : await files.buildPackageBytes(deck!);
      final entries = files.decodePackageEntries(result, strictIntegrity: true);
      if (entries == null || !_assets(entries).containsAll(assets)) return null;
      return result;
    }
    if (document != null) {
      if (_memoryPath.hasMatch(document.source)) return null;
      return document.toBytes();
    }
    if (deck == null ||
        deckCarriesMemoryAssets(deck) ||
        deck.annotations.isNotEmpty ||
        deck.userNotes.isNotEmpty) {
      return null;
    }
    final markdown = MarkdownService().generateDeck(
      deck,
      inlineChartData: true,
    );
    if (_memoryPath.hasMatch(markdown)) return null;
    return encodeUtf8WithBom(markdown, hasBom: _hasBom);
  }

  static final _memoryPath = RegExp(
    r'\bmem:[a-f0-9-]{36}\b|media/ocideck-memory-',
  );

  Future<int> replace(Uint8List bytes) async {
    if (!canWrite) return 403;
    final status = await _write!(bytes);
    // 401 laat de koppeling staan: na opnieuw aanmelden kan dezelfde bron
    // weer schrijven. Intrekken of een ontbrekend bestand niet.
    if (const {403, 404, 410}.contains(status)) _write = null;
    return status;
  }
}
