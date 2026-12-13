import '../utils/markdown_blocks.dart';
import 'slide_image_refs.dart';

final _protectedInline = RegExp(
  r'<!--[\s\S]*?(?:-->|$)|(?<!`)(`+)(?!`)[\s\S]*?(?<!`)\1(?!`)',
);

/// Herschrijf OciDeck-afbeeldingen in de documentbody, met behoud van
/// voorbeelden in code en HTML-commentaar.
String rewriteDocumentImageTargets(
  String body,
  String? Function(String path) map,
) {
  String? mapMarkdown(String target) {
    final path = target.startsWith('<') && target.endsWith('>')
        ? target.substring(1, target.length - 1)
        : target;
    return map(path);
  }

  return _rewriteDocumentProse(
    body,
    (text) =>
        rewriteHtmlImagePaths(rewriteInlineImagePaths(text, mapMarkdown), map),
  );
}

final _attachmentLink = RegExp(
  r"""(?<!!)(?<!\\)\[[^\]\n]*\]\(\s*(?:<([^>\r\n]+)>|([^\r\n)]+?))(\s+(?:"[^"\r\n]*"|'[^'\r\n]*'))?\s*\)""",
);

/// Herschrijf bestemmingen van inline Markdown-links en behoud de linktekst,
/// de optionele titel, URL-fragmenten en tekstvoorbeelden.
String rewriteDocumentAttachmentTargets(
  String body,
  String? Function(String target) map,
) => _rewriteDocumentProse(
  body,
  (text) => text.replaceAllMapped(_attachmentLink, (match) {
    final path = (match[1] ?? match[2]!).trim();
    final uri = Uri.tryParse(path);
    if (uri == null) return match[0]!;
    final replacement = map(uri.removeFragment().toString());
    if (replacement == null) return match[0]!;
    final full = uri.toString();
    final fragment = uri.hasFragment ? full.substring(full.indexOf('#')) : '';
    final label = match[0]!.substring(0, match[0]!.indexOf('](') + 2);
    return '$label$replacement$fragment${match[3] ?? ''})';
  }),
);

String _rewriteDocumentProse(String body, String Function(String) rewrite) {
  final output = StringBuffer();
  var start = 0;
  void writeProse(int end) {
    final text = body.substring(start, end);
    var cursor = 0;
    for (final match in _protectedInline.allMatches(text)) {
      output
        ..write(rewrite(text.substring(cursor, match.start)))
        ..write(match.group(0));
      cursor = match.end;
    }
    output.write(rewrite(text.substring(cursor)));
  }

  for (final fence in markdownFenceRanges(body)) {
    writeProse(fence.start);
    output.write(body.substring(fence.start, fence.end));
    start = fence.end;
  }
  writeProse(body.length);
  return output.toString();
}
