/// De gedeelde ` ```chart `-fence van de documentmodus.
///
/// Hij woont hier — in `utils/`, dat zowel widgets als services mogen importeren
/// — zodat het editor-scherm (de fence vervangen bij bewerken), `MarpHtmlService`
/// (de fence omzetten naar inline-SVG in de HTML-export) en de grafiek-hydratie
/// (de externe data terug in de fence vouwen) naar exact dezelfde blokken wijzen.
/// Voorheen droeg elk een byte-getrouwe kopie van deze regex.
///
/// GFM-tabellen wonen bewust *niet* hier maar in `services/markdown_table_codec.dart`:
/// dat is de app-brede tabelcodec (per-kolomuitlijning, meerregelige cellen via
/// `<br>`), die de documentmodus sinds de office-tabellen deelt met de
/// rapportagedia's, de import en het klembord.
library;

/// De sluitregel van een met backticks geopende diagram- of grafiek-fence:
/// CommonMark sluit zo'n hek op *drie of meer* backticks, niet op precies
/// drie. Een andere lezer knipt daar dus ook, dus de embed mag er niet
/// overheen lezen — anders valt een kop erna binnen het diagram (#3102).
/// De embeds en [MarkdownCaretMap] delen deze ene regel in plaats van elk
/// een eigen kopie te dragen.
final RegExp backtickFenceClosePattern = RegExp(r'^ {0,3}`{3,}[ \t]*$');

/// Een geopende CommonMark-fence, gedeeld door documentweergave en bridge.
class MarkdownFence {
  final String marker;
  final int length;
  final String language;

  const MarkdownFence(this.marker, this.length, this.language);

  bool closes(String trimmed) =>
      RegExp('^${RegExp.escape(marker)}{$length,}[ \\t]*\$').hasMatch(trimmed);
}

/// Ontleedt het hek en het eerste woord van de info-string.
MarkdownFence? markdownFenceOpen(String trimmed) {
  final match = RegExp(r'^(`{3,}|~{3,})[ \t]*(\S*)').firstMatch(trimmed);
  if (match == null) return null;
  final run = match.group(1)!;
  return MarkdownFence(run[0], run.length, match.group(2)!.toLowerCase());
}

/// Bronbereiken van fenced codeblokken. `contentEnd` ontbreekt als het
/// sluithek ontbreekt. `end` bevat zo mogelijk de regelafbreking erna.
Iterable<
  ({int start, int end, int contentStart, int? contentEnd, String language})
>
markdownFenceRanges(String body) sync* {
  final marker = RegExp(r'^ {0,3}(?=[`~])');
  MarkdownFence? fence;
  var start = 0;
  var contentStart = 0;
  var offset = 0;
  for (final line in body.split('\n')) {
    final next = (offset + line.length + 1).clamp(0, body.length);
    if (marker.hasMatch(line)) {
      final trimmed = line.trim();
      if (fence == null) {
        fence = markdownFenceOpen(trimmed);
        start = offset;
        contentStart = next;
      } else if (fence.closes(trimmed)) {
        yield (
          start: start,
          end: next,
          contentStart: contentStart,
          contentEnd: offset,
          language: fence.language,
        );
        fence = null;
      }
    }
    offset = next;
  }
  if (fence != null) {
    yield (
      start: start,
      end: body.length,
      contentStart: contentStart,
      contentEnd: null,
      language: fence.language,
    );
  }
}

/// De fence van één ` ```chart `-blok; de kale spec-tekst staat in groep 1.
/// Dezelfde vorm die de editor vervangt, de export omzet en de hydratie invult —
/// zodat ze naar exact dezelfde blokken wijzen.
///
/// `\r?\n` i.p.v. `\n` opent en sluit voor CRLF-documenten (#1666). De newline
/// vóór het sluithek is optioneel (`(?:\r?\n)?`) zodat een compact blok waarvan
/// de laatste specregel direct aan het sluithek grenst ook matcht (#1668) —
/// dezelfde regel-voor-regel-herkenning die de bridge al had.
final RegExp chartFencePattern = RegExp(
  r'```chart[ \t]*\r?\n([\s\S]*?)(?:\r?\n)?```',
  multiLine: true,
);

/// Alt-tekst voor `![…](…)`: een bijschrift met `[`/`]` gestript, zodat de
/// markdown-syntaxis van de afbeeldingsverwijzing heel blijft. Een blokhaak in
/// een bijschrift zou de link anders vroegtijdig afsluiten en de rest van de
/// regel als tekst laten staan.
String markdownImageAlt(String caption) =>
    caption.replaceAll('[', '').replaceAll(']', '');
