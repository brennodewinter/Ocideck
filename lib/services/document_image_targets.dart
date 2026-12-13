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

  String rewrite(String text) =>
      rewriteHtmlImagePaths(rewriteInlineImagePaths(text, mapMarkdown), map);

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
