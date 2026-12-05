// Part of the markdown_service library — see ../markdown_service.dart.
// Split out for navigability (het per-slide directive-blok: de `<!-- ... -->`
// comments die de parser vóór de generieke regelwandeling oplicht). Verhuisd
// zonder gedragswijziging; alle imports leven in het hoofdbestand.
part of '../markdown_service.dart';

/// Wat [_MarkdownParseDirectives._parseBlockDirectives] uit één slideblok
/// haalt: de body zonder richtlijnen, plus elke richtlijn die erin stond.
/// De waarde na [prefix] in [content], maar alleen als [current] nog leeg is —
/// eerste vondst wint (#1162). De serialiser zet zo'n richtlijn bovenaan, dus een
/// gelijknamige regel verderop staat in de dia-tekst en mag de waarde niet
/// overschrijven. Top-level zodat `_parseBlockDirectives` niet verder groeit.
String _firstDirective(String content, String prefix, String current) =>
    current.isNotEmpty ? current : content.substring(prefix.length).trim();

typedef _BlockDirectives = ({
  String cssClass,
  String remaining,
  String notes,
  List<String> preservedMarpLines,
  MarpStyle marpStyle,
  double advanceDuration,
  bool skipped,
  bool isDetail,
  TlpLevel tlp,
  PrivacyDisposition? privacy,
  QualityDisposition quality,
  String styleName,
  List<String> bullets,
  List<String> bullets2,
  ListStyle listStyle,
  int? timelineAnimationMs,
  int? timelineCurrentIndex,
  bool showChecklistProgress,
  bool continueNumbering,
  bool continuesSplit,
  bool titleImageOverlay,
  String titleTextColorOverride,
  BulletMarker? bulletMarkerOverride,
  String columnTitle1,
  String columnTitle2,
  int styleImageWidth,
  DisplayWindowSpec? viewLimit,
  String improvementTemplateId,
  String improvementLayout,
  String anchor,
  String nextAnchor,
  String ganttScale,
  bool ganttSections,
  List<bool> tableNumberColumns,
});

/// Neemt [content] op in het notitieblok en haalt het uit de body.
///
/// Sprekersnotities schrijft de serialiser altijd over meerdere regels (`<!--`,
/// de tekst, `-->`); élke richtlijn past op één regel. Dat verschil is het enige
/// waaraan notities te herkennen zijn, en zonder die toets ging het twee kanten
/// op mis: een door de auteur getypte opmerking in de tekst verdween uit de body
/// en dook op ín de notities, en een notitie die toevallig met `skip` of `tlp:`
/// begon werd als richtlijn opgegeten. Beide zonder melding.
///
/// Een `_`-voorvoegsel blijft een Marp-richtlijn en gaat er nog steeds uit; wat
/// verder op één regel staat en niet herkend wordt, is van de auteur en blijft
/// staan waar het staat.
/// Of een onbekend commentaar van één regel als sprekersnotitie telt.
///
/// Alleen wanneer er verder niets meer volgt op de slide ([tail] is leeg op
/// eventuele andere commentaren na). In een handgeschreven `.md` is een
/// commentaarregel onderaan de gangbare afspraak voor een notitie, en die blijft
/// zo werken.
///
/// Staat het commentaar middenín de tekst, dan is het een opmerking van de
/// auteur en hoort het te blijven staan waar het staat. Vroeger werd het uit de
/// body gehaald en bij de notities gezet: inhoud die van plek verspringt zonder
/// dat iemand erom vroeg, en op de plek zelf niet meer terug te vinden.
bool _isTailNote(String tail) =>
    tail.replaceAll(_reHtmlComment, '').trim().isEmpty;

typedef _NoteSpan = void Function(Match);

String _takeNote(
  StringBuffer notes,
  String content, [
  _NoteSpan? note,
  Match? match,
]) {
  if (match != null) note?.call(match);
  notes.write(notes.isEmpty ? content : '\n$content');
  return '';
}

({String cssClass, String remaining}) _classForNoteScan(
  String block,
  _NoteSpan? note,
) {
  final parsed = _stripClassDirective(block);
  if (note == null) return parsed;
  return (
    cssClass: parsed.cssClass,
    remaining: block.replaceFirstMapped(
      _reClassDirective,
      (match) => match.group(0)!.replaceAll(RegExp(r'[^\r\n]'), ' '),
    ),
  );
}

({String cssClass, String remaining}) _stripClassDirective(String block) {
  final match = _reClassDirective.firstMatch(block);
  if (match == null) return (cssClass: '', remaining: block);
  return (
    cssClass: match.group(1) ?? '',
    remaining: block.replaceFirst(match.group(0)!, '').trim(),
  );
}

double _parseAdvanceDuration(String content) {
  // `tryParse` accepts Infinity/NaN/overflow, which would later throw in the
  // auto-advance timer. Clamp to the deck target's fail-closed 24-hour bound.
  final value = double.tryParse(content.substring(8).trim()) ?? 0;
  return value.isFinite && value > 0 ? value.clamp(0, 86400) : 0;
}

({String remaining, String notes}) _finishDirectives(
  String remaining,
  List<String> preservedMarpLines,
  StringBuffer notes,
) {
  final passThrough = unsupportedMarpImageLines(remaining);
  preservedMarpLines.addAll(passThrough.preserved);
  return (
    remaining: passThrough.remaining,
    notes: _unescapeNotes(notes.toString().trim()),
  );
}

extension _MarkdownParseDirectives on MarkdownService {
  /// Parse the leading `<!-- _class -->` marker and every other `<!-- ... -->`
  /// directive comment (advance/skip/tlp/_style/two-bullets/timeline/list-style/
  /// checklist/title-image/title-colour/bullet-marker), accumulating presenter
  /// notes from any non-directive comment. Returns the stripped body plus all
  /// the decoded directive values.
  _BlockDirectives _parseBlockDirectives(String block, [_NoteSpan? note]) {
    final classDirective = _classForNoteScan(block, note);
    final cssClass = classDirective.cssClass;
    var remaining = classDirective.remaining;

    // Extract presenter notes and advance timing from HTML comments
    final notesBuffer = StringBuffer();
    final preservedMarpLines = <String>[];
    var marpStyle = marpImageStyleFromSource(remaining);
    double advanceDuration = 0;
    bool skipped = false;
    bool isDetail = false;
    TlpLevel slideTlp = TlpLevel.none;
    PrivacyDisposition? slidePrivacy;
    var slideQuality = QualityDisposition.warn;
    var styleName = '';
    final bullets = <String>[];
    var bullets2 = <String>[];
    var listStyle = ListStyle.bullets;
    int? timelineAnimationMs;
    int? timelineCurrentIndex;
    var showChecklistProgress = false;
    var continueNumbering = false;
    var continuesSplit = false;
    var titleImageOverlay = true;
    var titleTextColorOverride = '';
    BulletMarker? bulletMarkerOverride;
    var columnTitle1 = '';
    var columnTitle2 = '';
    // bulletsImage slides store their panel width in `<!-- _style:
    // --image-width: N%; -->`; capture it before the comment is stripped.
    int styleImageWidth = 0;
    var improvementTemplateId = '';
    var improvementLayout = '';
    var anchor = '';
    var nextAnchor = '';
    var ganttScale = 'auto';
    var ganttSections = false;
    var tableNumberColumns = const <bool>[];
    final viewComments = <String, String>{};
    final source = remaining;
    remaining = source.replaceAllMapped(_reHtmlComment, (m) {
      final raw = m.group(1)!;
      final content = raw.trim();
      if (PositionedSlide.isLayoutComment(content)) return m.group(0)!;
      // Meerregelig is altijd een notitieblok — richtlijnen passen op één regel.
      if (raw.contains('\n')) return _takeNote(notesBuffer, content, note, m);
      if (content.startsWith('advance:')) {
        advanceDuration = _parseAdvanceDuration(content);
      } else if (content == 'skip') {
        skipped = true;
      } else if (content == 'ocideck_detail') {
        isDetail = true;
      } else if (content.startsWith('tlp:')) {
        slideTlp = TlpLevelX.fromKey(content.substring(4));
      } else if (content.startsWith('ocideck_privacy:')) {
        slidePrivacy = PrivacyDispositionX.fromKey(content.substring(16));
      } else if (content.startsWith('ocideck_quality:')) {
        slideQuality = QualityDispositionX.fromKey(content.substring(16));
      } else if (content.startsWith('ocideck_style:')) {
        // De stijlwissel (#2996): eerste vondst wint zoals bij elk directief —
        // de serialiser zet hem bovenaan, een gelijknamige regel in de
        // dia-tekst hoort bij de inhoud.
        styleName = _firstDirective(content, 'ocideck_style:', styleName);
      } else if (content.startsWith('_style:')) {
        final w = _reImageWidthStyle.firstMatch(content);
        if (w != null) styleImageWidth = int.tryParse(w.group(1)!) ?? 0;
      } else if (content.startsWith('ocideck_two_bullets_left:')) {
        bullets
          ..clear()
          ..addAll(_decodeBullets(content.substring(25)));
      } else if (content.startsWith('ocideck_two_bullets_left_title:')) {
        columnTitle1 = _decodeText(content.substring(31));
      } else if (content.startsWith('ocideck_two_bullets_right_title:')) {
        columnTitle2 = _decodeText(content.substring(32));
      } else if (content.startsWith('ocideck_two_bullets_right:')) {
        bullets2 = _decodeBullets(content.substring(26));
      } else if (content.startsWith('ocideck_timeline_')) {
        final t = _parseTimelineDirective(
          content,
          animationMs: timelineAnimationMs,
          currentIndex: timelineCurrentIndex,
        );
        timelineAnimationMs = t.animationMs;
        timelineCurrentIndex = t.currentIndex;
      } else if (content.startsWith('ocideck_list_style:')) {
        listStyle = _listStyleFrom(content.substring(19));
      } else if (content.startsWith('ocideck_checklist_progress:')) {
        showChecklistProgress = _flagAfter(
          content,
          'ocideck_checklist_progress:',
        );
      } else if (content.startsWith('ocideck_continue_numbering:')) {
        continueNumbering = _flagAfter(content, 'ocideck_continue_numbering:');
      } else if (content.startsWith('ocideck_continue_split:')) {
        continuesSplit = _flagAfter(content, 'ocideck_continue_split:');
      } else if (content.startsWith('ocideck_title_image_overlay:')) {
        titleImageOverlay = _flagAfter(
          content,
          'ocideck_title_image_overlay:',
          defaultTrue: true,
        );
      } else if (content.startsWith('ocideck_title_text_color:')) {
        titleTextColorOverride = content
            .substring('ocideck_title_text_color:'.length)
            .trim();
      } else if (content.startsWith('ocideck_bullet_marker:')) {
        bulletMarkerOverride =
            _bulletMarkerFrom(content.substring(22)) ?? bulletMarkerOverride;
      } else if (content.startsWith('ocideck_template:')) {
        // Eerste vondst wint, zoals bij de groepskoppeling: de serialiser zet
        // deze richtlijn bovenaan, dus een gelijknamige regel verderop staat in
        // de tékst van de dia en mag de waarde niet overschrijven.
        if (improvementTemplateId.isEmpty) {
          improvementTemplateId = content
              .substring('ocideck_template:'.length)
              .trim();
        }
      } else if (content.startsWith('ocideck_layout:')) {
        if (improvementLayout.isEmpty) {
          improvementLayout = content
              .substring('ocideck_layout:'.length)
              .trim();
        }
      } else if (content.startsWith('ocideck_gantt_scale:')) {
        if (ganttScale == 'auto') {
          ganttScale = content.substring('ocideck_gantt_scale:'.length).trim();
        }
      } else if (content.startsWith('ocideck_gantt_sections:')) {
        ganttSections =
            content.substring('ocideck_gantt_sections:'.length).trim() ==
            'true';
      } else if (content.startsWith('ocideck_slide_anchor:')) {
        anchor = _firstDirective(content, 'ocideck_slide_anchor:', anchor);
      } else if (content.startsWith('ocideck_next:')) {
        nextAnchor = _firstDirective(content, 'ocideck_next:', nextAnchor);
      } else if (content.startsWith('ocideck_table_num_cols:')) {
        final raw = content.substring('ocideck_table_num_cols:'.length).trim();
        tableNumberColumns = _parseNumCols(raw);
      } else if (content.startsWith('ocideck_view_')) {
        _collectViewComment(viewComments, content);
      } else {
        final marp = parseMarpStyleDirective(content, marpStyle);
        if (marp.handled) {
          marpStyle = marp.style;
          if (marp.preserve) preservedMarpLines.add(m.group(0)!);
          return '';
        }
        // Een onbekend `ocideck_*`-directief is per definitie een directief,
        // geen notitie — het mag niet in de notities van de gebruiker landen
        // (#1810). Bewaar het onveranderd via dezelfde doorgeeflus als Marp-
        // regels: preservedMarpLines wordt in _writeSlideDirectives exact
        // zo teruggeschreven als het binnenkwam.
        if (content.startsWith('ocideck_')) {
          preservedMarpLines.add(m.group(0)!);
          return '';
        }
        // Geen richtlijn die wij kennen: notitie of opmerking? Zie [_isTailNote].
        if (_isTailNote(source.substring(m.end))) {
          return _takeNote(notesBuffer, content, note, m);
        }
        return m.group(0)!;
      }
      return '';
    }).trim();
    final done = _finishDirectives(remaining, preservedMarpLines, notesBuffer);
    return (
      cssClass: cssClass,
      remaining: done.remaining,
      notes: done.notes,
      preservedMarpLines: preservedMarpLines,
      marpStyle: marpStyle,
      advanceDuration: advanceDuration,
      skipped: skipped,
      isDetail: isDetail,
      tlp: slideTlp,
      privacy: slidePrivacy,
      quality: slideQuality,
      styleName: styleName,
      bullets: bullets,
      bullets2: bullets2,
      listStyle: listStyle,
      timelineAnimationMs: timelineAnimationMs,
      timelineCurrentIndex: timelineCurrentIndex,
      showChecklistProgress: showChecklistProgress,
      continueNumbering: continueNumbering,
      continuesSplit: continuesSplit,
      titleImageOverlay: titleImageOverlay,
      titleTextColorOverride: titleTextColorOverride,
      bulletMarkerOverride: bulletMarkerOverride,
      columnTitle1: columnTitle1,
      columnTitle2: columnTitle2,
      styleImageWidth: styleImageWidth,
      viewLimit: viewComments.isEmpty
          ? null
          : DisplayWindowSpec.fromComments(viewComments),
      improvementTemplateId: improvementTemplateId,
      improvementLayout: improvementLayout,
      anchor: anchor,
      nextAnchor: nextAnchor,
      ganttScale: ganttScale,
      ganttSections: ganttSections,
      tableNumberColumns: tableNumberColumns,
    );
  }

  /// De twee timeline-directives: animatieduur en het gemarkeerde event.
  ///
  /// Het bestand bewaart het mensvriendelijke, 1-gebaseerde eventnummer; alles
  /// buiten bereik wordt genegeerd (fail-safe: dan geen markering).
  ({int? animationMs, int? currentIndex}) _parseTimelineDirective(
    String content, {
    required int? animationMs,
    required int? currentIndex,
  }) {
    if (content.startsWith('ocideck_timeline_duration:')) {
      final ms = int.tryParse(content.substring(26).trim());
      if (ms != null) {
        return (
          animationMs: clampTimelineDuration(ms),
          currentIndex: currentIndex,
        );
      }
    } else if (content.startsWith('ocideck_timeline_current:')) {
      final n = int.tryParse(
        content.substring('ocideck_timeline_current:'.length).trim(),
      );
      if (n != null && n >= 1 && n <= timelineMaxEvents) {
        return (animationMs: animationMs, currentIndex: n - 1);
      }
    }
    return (animationMs: animationMs, currentIndex: currentIndex);
  }

  /// De waarde van een boolean-directive: `<!-- prefix true -->`.
  ///
  /// [defaultTrue] keert de betekenis om voor directives die alleen worden
  /// weggeschreven om iets *uit* te zetten (dan is alles behalve `false` waar).
  bool _flagAfter(String content, String prefix, {bool defaultTrue = false}) {
    final value = content.substring(prefix.length).trim();
    return defaultTrue ? value != 'false' : value == 'true';
  }

  /// De lijststijl uit een `ocideck_list_style:`-directive.
  ///
  /// Een onbekende naam wordt een gewone opsomming: een deck uit een nieuwere
  /// versie hoort leesbaar te blijven, niet leeg.
  ListStyle _listStyleFrom(String raw) {
    final name = raw.trim();
    return ListStyle.values.firstWhere(
      (style) => style.name == name,
      orElse: () => ListStyle.bullets,
    );
  }

  /// De bulletmarkering uit een `ocideck_bullet_marker:`-directive, of `null`
  /// als de naam onbekend is — dan blijft de themastandaard staan.
  BulletMarker? _bulletMarkerFrom(String raw) {
    return bulletMarkerFromToken(raw.trim());
  }
}

/// Eén `ocideck_view_*`-commentaar in de verzamelmap, of niets.
///
/// Zonder dubbele punt is er geen waarde: overslaan, niet struikelen. Een
/// optioneel, negeerbaar aanwijzinkje mag nooit het hele bestand gijzelen —
/// een RangeError hier maakte parseDeck null en daarmee het deck onopenbaar
/// (bewaker-bevinding op #672).
void _collectViewComment(Map<String, String> viewComments, String content) {
  final colon = content.indexOf(':');
  if (colon > 0) {
    viewComments[content.substring(0, colon).trim()] = content
        .substring(colon + 1)
        .trim();
  }
}

/// Parseert `ocideck_table_num_cols: 1,3` naar een bool-lijst. Indexen zijn
/// 0-gebaseerd; de lijst wordt opgerekt tot de hoogste index met `false`.
List<bool> _parseNumCols(String raw) {
  if (raw.isEmpty) return const [];
  final indices = raw
      .split(',')
      .map((s) => int.tryParse(s.trim()))
      .where((n) => n != null && n >= 0)
      .map((n) => n!)
      .toSet();
  if (indices.isEmpty) return const [];
  final maxIdx = indices.reduce((a, b) => a > b ? a : b);
  final result = List<bool>.filled(maxIdx + 1, false);
  for (final i in indices) {
    result[i] = true;
  }
  return result;
}

extension MarkdownSpeakerNoteRanges on MarkdownService {
  /// Dezelfde notitieherkenning als importeren, met posities in de ongewijzigde bron.
  List<({int start, int end})> speakerNoteSourceRanges(String block) =>
      _speakerNoteSourceRanges(this, block);
}

List<({int start, int end})> _speakerNoteSourceRanges(
  MarkdownService parser,
  String block,
) {
  if (requiresWholeMarpBlockPreservation(block)) return const [];
  final ranges = <({int start, int end})>[];
  final focus = parser._parseImageFocus(block);
  final alt = parser._parseImageAlt(focus.block);
  final lifted = parser._parseFindingLink(alt.block).block;
  final retained = <String, int>{};
  for (final match in _reHtmlComment.allMatches(lifted)) {
    retained.update(match.group(0)!, (count) => count + 1, ifAbsent: () => 1);
  }
  final positioned = block.replaceAllMapped(_reHtmlComment, (match) {
    final raw = match.group(0)!;
    final count = retained[raw] ?? 0;
    if (count > 0) {
      retained[raw] = count - 1;
      return raw;
    }
    return raw.replaceAll(RegExp(r'[^\r\n]'), ' ');
  });
  parser._parseBlockDirectives(positioned, (match) {
    ranges.add((start: match.start + 4, end: match.end - 3));
  });
  return ranges;
}
