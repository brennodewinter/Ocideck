import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml_events.dart';

import '../../models/deck.dart';
import '../../models/markdown_document.dart';
import '../../utils/markdown_paste_cleanup.dart';
import '../../utils/utf8_bom.dart';
import '../../utils/xml_escape.dart';
import '../import/document_import_service.dart';
import '../import/presentation_import_service.dart';
import '../import/utils/archive_utils.dart';
import '../import/utils/import_budget.dart';
import '../import/utils/xml_utils.dart';
import '../markdown_service.dart';

/// Een import is doorgaans een vereenvoudiging. Schrijf dus nooit de export
/// over de bron. Wijzig alleen bestaande, eenduidige tekstwaarden en laat de
/// oorspronkelijke importeur aantonen dat de hele bewerking terugkomt.
///
/// Deze klasse bevat géén autorisatie. De aanroeper koppelt de momentopname
/// aan één beschrijfbare OciServe-bron en gebruikt bij elke PUT diens ETag.
class OciServeImportSave {
  OciServeImportSave._(this._name, this._bytes, this._deck, this._document);

  final String _name;
  final Uint8List _bytes;
  final Deck? _deck;
  final MarkdownDocument? _document;
  String get _extension => _name.split('.').last.toLowerCase();

  static OciServeImportSave? open(
    String name,
    Uint8List original, {
    Deck? deck,
    MarkdownDocument? document,
  }) {
    if ((deck == null) == (document == null) || !name.contains('.')) {
      return null;
    }
    final ext = name.split('.').last.toLowerCase();
    if (deck != null && !const {'pptx', 'potx', 'odp'}.contains(ext)) {
      return null;
    }
    if (document != null &&
        !const {'docx', 'odt', 'xlsx', 'ods', 'csv'}.contains(ext)) {
      return null;
    }
    if (deck?.finalized == true ||
        deck?.playOnly == true ||
        document?.readOnly == true) {
      return null;
    }
    if (original.isEmpty || original.length > _budget.maxSourceBytes) {
      return null;
    }
    return OciServeImportSave._(
      name,
      Uint8List.fromList(original),
      deck,
      document,
    );
  }

  /// Zelfde grenzen als [encode], zonder de bronbytes te herschrijven.
  bool acceptsEdit({Deck? deck, MarkdownDocument? document}) {
    try {
      final first = _deck;
      if (first != null) {
        if (deck == null ||
            document != null ||
            deck.title != first.title ||
            deck.themeProfile != first.themeProfile ||
            deck.finalized ||
            deck.signature != null ||
            deck.provenance != null ||
            deck.dismissals != first.dismissals ||
            deck.miauw != first.miauw ||
            deck.annotations.isNotEmpty ||
            deck.userNotes.isNotEmpty ||
            first.slides.length != deck.slides.length) {
          return false;
        }
        for (var i = 0; i < first.slides.length; i++) {
          if (first.slides[i].id != deck.slides[i].id) return false;
        }
        final service = MarkdownService();
        final before = service.generateDeck(first, inlineChartData: true);
        final after = service.generateDeck(deck, inlineChartData: true);
        return before == after || _textChanges(before, after) != null;
      }
      if (document == null ||
          deck != null ||
          document.frontMatter != _document!.frontMatter ||
          document.hasUtf8Bom != _document.hasUtf8Bom) {
        return false;
      }
      return document.body == _document.body ||
          _textChanges(_document.body, document.body) != null;
    } on Exception {
      return false;
    }
  }

  /// Altijd vanaf de eerste versie rekenen, ook na een tweede keer opslaan.
  /// Zo kan ongedaan maken zelfs de exacte oorspronkelijke bytes herstellen.
  Future<Uint8List?> encode({Deck? deck, MarkdownDocument? document}) async {
    try {
      final String before;
      final String after;
      final first = _deck;
      if (first != null) {
        if (deck == null ||
            document != null ||
            deck.title != first.title ||
            deck.themeProfile != first.themeProfile ||
            deck.finalized ||
            deck.signature != null ||
            deck.provenance != null ||
            deck.dismissals != first.dismissals ||
            deck.miauw != first.miauw ||
            deck.annotations.isNotEmpty ||
            deck.userNotes.isNotEmpty ||
            first.slides.length != deck.slides.length) {
          return null;
        }
        for (var i = 0; i < first.slides.length; i++) {
          if (first.slides[i].id != deck.slides[i].id) return null;
        }
        final service = MarkdownService();
        before = service.generateDeck(first, inlineChartData: true);
        after = service.generateDeck(deck, inlineChartData: true);
      } else {
        if (document == null ||
            deck != null ||
            document.frontMatter != _document!.frontMatter ||
            document.hasUtf8Bom != _document.hasUtf8Bom) {
          return null;
        }
        before = _document.body;
        after = document.body;
      }
      if (before == after) return Uint8List.fromList(_bytes);
      final changes = _textChanges(before, after);
      if (changes == null || changes.isEmpty) return null;
      final candidate = _extension == 'csv'
          ? _patchCsv(_bytes, changes)
          : _patchOffice(_bytes, _extension, changes);
      if (candidate == null || candidate.length > _budget.maxSourceBytes) {
        return null;
      }
      if (deck != null) {
        final imported = await PresentationImportService(
          budget: _budget,
        ).importBytes(candidate, filename: _name);
        final result = imported.deck;
        if (result == null) return null;
        // Bij een ontbrekende documenttitel geeft de importeur het tabblad
        // de titel van de eerste dia. Een wijziging van die dia mag die
        // afgeleide naam veranderen, maar nooit een gekozen documenttitel.
        // Ook het bij openen gekozen app-profiel is geen deel van de bron.
        final checked = result.copyWith(
          title: deck.title,
          themeProfile: deck.themeProfile,
        );
        if (MarkdownService().generateDeck(checked, inlineChartData: true) !=
            after) {
          return null;
        }
      } else {
        final imported = importDocumentBytes(
          candidate,
          filename: _name,
          budget: _budget,
        );
        if (imported.markdown != after) return null;
      }
      return candidate;
    } on Exception {
      // Onleesbaar of niet exact terug te lezen. Bewaar de lokale bewerking.
      return null;
    }
  }
}

// Bij controle komen het origineel, de nieuwe ZIP en de herimport tegelijk
// voor. Begrens het geheugen daarom strenger dan bij enkel openen.
const _budget = ImportBudget(
  maxSourceBytes: 32 * 1024 * 1024,
  maxUncompressedEntry: 32 * 1024 * 1024,
  maxUncompressedTotal: 64 * 1024 * 1024,
  maxXmlPartBytes: 8 * 1024 * 1024,
);

final _prefix = RegExp(r'^(?:#{1,6}|[-*+]|\d+[.)]) +');
final _invalid = RegExp(r'[\x00-\x1f\ufffe\uffff]');
final _officeEscape = RegExp(r'_[xX][0-9a-fA-F]{4}_');
final _emphasis = RegExp(r'\*+');

/// Een alinea of tabelcel kan afzonderlijke cursieve of vette tekstdelen
/// bevatten. Knip uitsluitend langs de bestaande opmaakmarkeringen. De
/// herimport controleert ook dat die markeringen op hun plek zijn gebleven.
List<String> _fields(String line) {
  final table =
      line.length >= 4 && line.startsWith('| ') && line.endsWith(' |');
  final body = table
      ? line.substring(2, line.length - 2)
      : line.replaceFirst(_prefix, '');
  final cells = table ? body.split(' | ') : [body];
  return [
    for (final cell in cells)
      if (cell.contains(r'\*')) cell else ...cell.split(_emphasis),
  ];
}

/// Accepteer alleen een bewerking binnen een bestaande regel of tabelcel.
/// Een nieuwe rij, kop of formule mag geen ander element gaan vervangen.
Map<String, String>? _textChanges(String before, String after) {
  final oldLines = before.split('\n');
  final newLines = after.split('\n');
  if (oldLines.length != newLines.length) return null;
  final changes = <String, String>{};
  for (var i = 0; i < oldLines.length; i++) {
    final oldLine = oldLines[i];
    final newLine = newLines[i];
    if (oldLine == newLine) continue;
    if (oldLine.startsWith('<!--')) return null;
    final oldFields = _fields(oldLine);
    final newFields = _fields(newLine);
    if (oldFields.length != newFields.length) return null;
    for (var j = 0; j < oldFields.length; j++) {
      if (oldFields[j] == newFields[j]) continue;
      final oldValue = unescapeMarkdownEscapes(oldFields[j]);
      final newValue = unescapeMarkdownEscapes(newFields[j]);
      if (oldValue.isEmpty ||
          newValue.trim().isEmpty ||
          changes.containsKey(oldValue) ||
          _invalid.hasMatch(newValue) ||
          _officeEscape.hasMatch(newValue)) {
        return null;
      }
      changes[oldValue] = newValue;
    }
  }
  return changes;
}

typedef _Edit = ({int start, int end, String text});

/// De onveranderde delen blijven bytegetrouw, inclusief aanhalingstekens,
/// regeleindes, witruimte, XML-voorvoegsels en eventuele BOM.
Uint8List? _apply(DecodedUtf8 source, List<_Edit> edits) {
  final result = StringBuffer();
  var pos = 0;
  edits.sort((a, b) => a.start.compareTo(b.start));
  for (final edit in edits) {
    if (edit.start < pos) return null;
    result.write(source.text.substring(pos, edit.start));
    result.write(edit.text);
    pos = edit.end;
  }
  result.write(source.text.substring(pos));
  return encodeUtf8WithBom(result.toString(), hasBom: source.hasBom);
}

Uint8List? _patchCsv(Uint8List original, Map<String, String> changes) {
  final source = decodeUtf8KeepingBomFlag(original);
  final edits = <_Edit>[];
  final separator = RegExp(r'[,;\t\r\n"]');
  final formula = RegExp(r'^[=+@\-＝＋＠－]');
  final found = <String>{};
  // Eén doorgang. Alleen een cel met een eenduidige tekst tussen grenzen
  // kan worden aangepast. De CSV-importeur beoordeelt het hele resultaat.
  for (final span in RegExp(r'[^,;\t\r\n"]+').allMatches(source.text)) {
    final old = span.group(0)!;
    final value = changes[old];
    if (value == null) continue;
    if (!found.add(old) ||
        separator.hasMatch(value) ||
        formula.hasMatch(old.trimLeft()) ||
        formula.hasMatch(value.trimLeft())) {
      return null;
    }
    edits.add((start: span.start, end: span.end, text: value));
  }
  if (found.length != changes.length) return null;
  return _apply(source, edits);
}

final _slide = RegExp(r'^ppt/(slides/slide|notesSlides/notesSlide)\d+\.xml$');
final _sheet = RegExp(r'^xl/worksheets/[^/]+\.xml$');
final _number = RegExp(r'^-?(?:0|[1-9]\d*)(?:\.\d+)?$');

bool _editablePart(String extension, String path) => switch (extension) {
  'docx' => path == 'word/document.xml',
  'pptx' || 'potx' => _slide.hasMatch(path),
  'xlsx' => path == 'xl/sharedStrings.xml' || _sheet.hasMatch(path),
  'odp' || 'odt' || 'ods' => path == 'content.xml',
  _ => false,
};

Uint8List? _patchOffice(
  Uint8List original,
  String extension,
  Map<String, String> changes,
) {
  final archive = safeDecodeZip(original, budget: _budget);
  // Een decoder kan dubbele namen samenvoegen. Herverpakken zou dan een
  // bestand verliezen. Ook digitaal ondertekende pakketten blijven intact.
  if (readZipEntryCount(original) != archive.length) return null;
  final found = <String>{};
  final parts = <ArchiveFile>[];
  final shared = _SharedStrings();
  for (final file in archive) {
    final path = file.name;
    final lower = path.toLowerCase();
    if (lower.contains('signature') || lower.endsWith('vbaproject.bin')) {
      return null;
    }
    if (path == 'mimetype') file.compression = CompressionType.none;
    final editable = _editablePart(extension, path);
    if (!editable &&
        !const {
          'word/settings.xml',
          'xl/workbook.xml',
          'ppt/presentation.xml',
          'META-INF/manifest.xml',
        }.contains(path)) {
      continue;
    }
    if (file.size > _budget.maxXmlPartBytes) return null;
    final source = decodeUtf8KeepingBomFlag(file.content);
    final edits = <_Edit>[];
    requireXmlDepth(source.text);
    final formulaCells = Set<XmlStartElementEvent>.identity();
    final selectedCells = Set<XmlStartElementEvent>.identity();
    for (final event in parseEvents(
      source.text,
      withLocation: true,
      withParent: true,
      withNamespace: true,
      validateDocument: true,
      validateNesting: true,
    )) {
      if (event is XmlDoctypeEvent) return null;
      if (event is XmlDeclarationEvent &&
          event.attributes.any(
            (a) => a.name == 'encoding' && a.value.toLowerCase() != 'utf-8',
          )) {
        return null;
      }
      if (event is XmlStartElementEvent) {
        if (_isProtected(event)) return null;
        if (path == 'xl/sharedStrings.xml' && event.localName == 'si') {
          shared.index++;
        }
        if (event.localName == 'f' && event.parent?.localName == 'c') {
          formulaCells.add(event.parent!);
        }
      }
      if (!editable || event is! XmlTextEvent) continue;
      if (extension == 'xlsx') shared.count(event);
      final replacement = changes[event.value];
      if (replacement == null ||
          !_canReplace(event, extension, replacement, selectedCells)) {
        continue;
      }
      if (!found.add(event.value)) return null;
      if (path == 'xl/sharedStrings.xml') shared.edited.add(shared.index);
      edits.add((
        start: event.start!,
        end: event.stop!,
        text: xmlEscape(replacement),
      ));
    }
    if (selectedCells.any(formulaCells.contains)) return null;
    if (edits.isNotEmpty) {
      final bytes = _apply(source, edits);
      if (bytes == null || bytes.length > _budget.maxXmlPartBytes) return null;
      parts.add(ArchiveFile.bytes(path, bytes));
    }
  }
  if (found.length != changes.length || !shared.unambiguous) return null;
  for (final part in parts) {
    archive.add(part);
  }
  return ZipEncoder().encodeBytes(archive);
}

/// Eén XML-tekst kan de waarde van meerdere cellen leveren, ook in een blad
/// dat de importeur niet toont. Schrijf dan nooit in die gedeelde tekst.
class _SharedStrings {
  int index = -1;
  final edited = <int>{};
  final _uses = <int, int>{};
  bool get unambiguous => edited.every((i) => i >= 0 && _uses[i] == 1);

  void count(XmlTextEvent text) {
    final value = text.parent;
    final cell = value?.parent;
    if (value?.localName != 'v' ||
        cell == null ||
        cell.localName != 'c' ||
        _attribute(cell, 't') != 's') {
      return;
    }
    final id = int.parse(text.value.trim());
    _uses.update(id, (n) => n + 1, ifAbsent: () => 1);
  }
}

bool _isProtected(XmlStartElementEvent event) =>
    const {
      'documentProtection',
      'writeProtection',
      'trackRevisions',
      'workbookProtection',
      'sheetProtection',
      'modifyVerifier',
      'encryption-data',
    }.contains(event.localName) ||
    event.attributes.any(
      (attribute) =>
          attribute.localName == 'protected' &&
          const {'true', '1'}.contains(attribute.value),
    );

String? _attribute(XmlStartElementEvent event, String key) =>
    event.attributes.where((a) => a.localName == key).firstOrNull?.value;

bool _canReplace(
  XmlTextEvent event,
  String extension,
  String replacement,
  Set<XmlStartElementEvent> selectedCells,
) {
  final node = event.parent;
  if (node == null) return false;
  final name = node.localName;
  final parent = node.parent;
  if (extension == 'docx' || extension == 'pptx' || extension == 'potx') {
    return name == 't' &&
        parent?.localName == 'r' &&
        node.namespaceUri ==
            (extension == 'docx'
                ? 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
                : 'http://schemas.openxmlformats.org/drawingml/2006/main');
  }
  if (extension == 'xlsx') {
    if (node.namespaceUri !=
        'http://schemas.openxmlformats.org/spreadsheetml/2006/main') {
      return false;
    }
    final holder = parent?.localName == 'r' ? parent?.parent : parent;
    if (name == 't' && holder?.localName == 'si') return true;
    final cell = name == 't' && holder?.localName == 'is'
        ? holder?.parent
        : parent;
    if (cell == null || cell.localName != 'c') return false;
    final type = _attribute(cell, 't') ?? 'n';
    selectedCells.add(cell);
    if (name == 't') return type == 'inlineStr';
    return name == 'v' &&
        type == 'n' &&
        _number.hasMatch(event.value) &&
        _number.hasMatch(replacement);
  }
  if (node.namespaceUri != 'urn:oasis:names:tc:opendocument:xmlns:text:1.0' ||
      !const {'p', 'h', 'span'}.contains(name)) {
    return false;
  }
  if (extension != 'ods') return true;
  for (var cell = parent; cell != null; cell = cell.parent) {
    if (cell.localName == 'table-cell') {
      return (_attribute(cell, 'value-type') ?? 'string') == 'string' &&
          _attribute(cell, 'formula') == null &&
          _attribute(cell, 'string-value') == null &&
          _attribute(cell, 'value') == null;
    }
  }
  return false;
}
