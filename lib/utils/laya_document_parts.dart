import 'dart:math' as math;

import '../models/laya_review_part.dart';
import '../models/markdown_outline.dart';
import 'text_search.dart';

/// Deelt één leesprojectie op via bronposities, zodat onderliggende koppen
/// bij hun hoofdstuk blijven en geen tekst dubbel wordt beoordeeld.
List<LayaReviewPart> buildLayaDocumentParts(
  String source,
  VisibleMarkdownText projection, {
  required String documentLabel,
  required String introductionLabel,
  required String sectionLabel,
}) {
  final headings = buildMarkdownOutline(_outlineSource(source));
  if (headings.isEmpty) {
    return List.unmodifiable([
      LayaReviewPart(label: documentLabel, text: projection.text.trim()),
    ]);
  }

  final first = headings.first;
  final highestLevel = headings
      .map((heading) => heading.level)
      .reduce(math.min);
  final firstIsDocumentTitle =
      first.level == 1 &&
      headings.where((heading) => heading.level == 1).length == 1 &&
      headings.any((heading) => heading.level == 2) &&
      _visibleRange(projection, 0, first.offset).isEmpty;
  final level = firstIsDocumentTitle ? 2 : highestLevel;
  final chapters = headings.where((heading) => heading.level == level).toList();
  final introduction = _visibleRange(projection, 0, chapters.first.offset);

  return List.unmodifiable([
    if (introduction.isNotEmpty)
      LayaReviewPart(label: introductionLabel, text: introduction),
    for (var index = 0; index < chapters.length; index++)
      _chapterPart(source, projection, chapters, index, sectionLabel),
  ]);
}

LayaReviewPart _chapterPart(
  String source,
  VisibleMarkdownText projection,
  List<MarkdownOutlineEntry> chapters,
  int index,
  String sectionLabel,
) {
  final start = chapters[index].offset;
  final lineBreak = source.indexOf('\n', start);
  final title = _visibleRange(
    projection,
    start,
    lineBreak < 0 ? source.length : lineBreak,
  );
  final end = index + 1 == chapters.length
      ? source.length
      : chapters[index + 1].offset;
  return LayaReviewPart(
    label: '${index + 1}. ${title.isEmpty ? sectionLabel : title}',
    text: _visibleRange(projection, start, end),
  );
}

String _visibleRange(VisibleMarkdownText projection, int start, int end) =>
    projection.text
        .substring(
          projection.visibleOffsetOf(start),
          projection.visibleOffsetOf(end),
        )
        .trim();

/// Commentaar kan schijnkoppen of een codehek bevatten. Maskeer alleen die
/// bronspans, met behoud van regelnummers en UTF-16-offsets voor de projectie.
String _outlineSource(String source) {
  if (!source.contains('<!--')) return source;
  final comments = <int, int>{};
  for (final range in markdownNonTextRanges(source)) {
    if (!source.startsWith('<!--', range.start)) continue;
    comments.update(
      range.start,
      (end) => math.max(end, range.end),
      ifAbsent: () => range.end,
    );
  }
  if (comments.isEmpty) return source;

  final codeUnits = source.codeUnits.toList();
  for (final comment in comments.entries) {
    for (var offset = comment.key; offset < comment.value; offset++) {
      if (codeUnits[offset] != 10 && codeUnits[offset] != 13) {
        codeUnits[offset] = 32;
      }
    }
  }
  return String.fromCharCodes(codeUnits);
}
