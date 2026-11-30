// Part of the markdown_service library — see markdown_service.dart.
// Split out for the file-size ratchet: the `finding` slide type's parse helpers
// (PENTEST_MIAUW §3.1). These are extension methods on MarkdownService, in the
// same library as the rest of the parser, so they share its library-private
// regexes/helpers and are called straight from `_parseBlock`.
part of 'markdown_service.dart';

/// Split each Markdown table body line into cells, dropping the GFM separator
/// row (`| --- | :---: |`), en lees de per-kolomuitlijning uit de colons. De
/// codering zelf staat in `markdown_table_codec.dart`, omdat de HTML-export
/// dezelfde tabellen leest. Top-level (not an extension member) so it stays
/// out of the MarkdownService class-size ratchet; same library, so
/// `_parseBlock` still calls it directly.
({List<List<String>> rows, List<TableAlign> alignments})
_decodeTableWithAlignment(List<String> tableLines) =>
    decodeMarkdownTableWithAlignment(tableLines);

extension _MarkdownFindingParse on MarkdownService {
  /// Pulls the per-slide attestation link comments out of [block]: the
  /// finding-group link (`ocideck_finding_id` / `ocideck_finding_role`) and the
  /// AI-assist markers (`ocideck_ai_assisted`, AI_ASSIST §16.3). Returns the
  /// block with them removed plus the decoded values (empty id /
  /// [FindingRole.header] / empty markers when absent). Handled here — like
  /// `_parseImageFocus` — so they are stripped before `_parseBlockDirectives`'s
  /// generic scan would treat them as presenter notes, without lengthening that
  /// method.
  ({
    String findingId,
    FindingRole findingRole,
    List<String> aiAssistedFields,
    String checklistScope,
    String block,
  })
  _parseFindingLink(String block) {
    var findingId = '';
    var findingRole = FindingRole.header;
    var aiAssistedFields = const <String>[];
    var checklistScope = '';
    // Eerste vondst wint. De serialiser schrijft deze richtlijnen bovenáán het
    // blok, dus een gelijknamig commentaar verderop komt niet van ons — het
    // staat in de tékst van de dia. Zonder deze grendel overschreef zo'n regel
    // de echte waarde, en dat is niet theoretisch: een AI-concept eindigend op
    // `<!-- ocideck_ai_assisted: -->` wiste daarmee zijn eigen
    // beoordelingsmarkering, waarna het rapport verzegeld en ondertekend kon
    // worden mét ongecontroleerde AI-tekst erin. Precies wat die markering moet
    // voorkomen. Hetzelfde gold voor de groepskoppeling en het scope-object.
    final seen = <String>{};
    bool first(String key) => seen.add(key);

    final cleaned = block.replaceAllMapped(_reHtmlComment, (m) {
      final content = m.group(1)!.trim();
      if (content.startsWith('ocideck_finding_id:')) {
        if (!first('ocideck_finding_id:')) return '';
        findingId = content.substring('ocideck_finding_id:'.length).trim();
        return '';
      }
      if (content.startsWith('ocideck_checklist_scope:')) {
        if (!first('ocideck_checklist_scope:')) return '';
        checklistScope = content
            .substring('ocideck_checklist_scope:'.length)
            .trim();
        return '';
      }
      if (content.startsWith('ocideck_finding_role:')) {
        if (!first('ocideck_finding_role:')) return '';
        final name = content.substring('ocideck_finding_role:'.length).trim();
        findingRole = FindingRole.values.firstWhere(
          (role) => role.name == name,
          orElse: () => FindingRole.header,
        );
        return '';
      }
      if (content.startsWith('ocideck_ai_assisted:')) {
        if (!first('ocideck_ai_assisted:')) return '';
        aiAssistedFields = content
            .substring('ocideck_ai_assisted:'.length)
            .split(',')
            .map((f) => f.trim())
            .where((f) => f.isNotEmpty)
            .toList();
        return '';
      }
      return m.group(0)!;
    });
    return (
      findingId: findingId,
      findingRole: findingRole,
      aiAssistedFields: aiAssistedFields,
      checklistScope: checklistScope,
      block: cleaned,
    );
  }

  /// A `finding` header slide (PENTEST_MIAUW §3.1). Its body is structured
  /// Markdown (bold field lines + `## sections`) kept verbatim in
  /// [Slide.customMarkdown]; the heading is lifted into the slide title so the
  /// outline and search keep working. Returns null when [cssClass] is not a
  /// finding. Detail/evidence slides in the same group are ordinary slide types
  /// (bullets, image) — they carry only the finding id + role and flow through
  /// the generic parser.
  Slide? _tryFindingSlide({
    required String cssClass,
    required String remaining,
    required String notes,
    required double advanceDuration,
    required bool skipped,
    required bool isDetail,
    required TlpLevel tlp,
    required String findingId,
    required FindingRole findingRole,
  }) {
    final tokens = cssClass.split(_reWhitespace);
    if (!tokens.contains('finding')) return null;
    // De gedeelde schrijver plaatst de audiobijlage óók achter deze body;
    // zonder de lift landde hij ín `customMarkdown` en verdween `audioPath`
    // stilletjes — dezelfde #3278-interactie als bij vrije Markdown.
    final audio = _liftAudioAttachment(remaining);
    final body = normalizeRichTextMarkdownForStorage(
      unescapeDeckMarkdownDashLines(audio.remaining),
    );
    final effectiveClass = tokens
        .where(
          (c) =>
              c.isNotEmpty &&
              c != 'finding' &&
              c != 'logo-safe' &&
              c != 'ocideck-rounded-panel' &&
              c != 'no-logo' &&
              c != 'no-footer',
        )
        .join(' ');
    return Slide(
      id: _uuid.v4(),
      type: SlideType.finding,
      title: FindingSpec.parse(body).heading,
      customMarkdown: body,
      audioPath: audio.audioPath,
      audioAutoplay: audio.audioAutoplay,
      cssClass: effectiveClass,
      notes: notes,
      advanceDuration: advanceDuration,
      showLogo: !tokens.contains('no-logo'),
      showFooter: !tokens.contains('no-footer'),
      skipped: skipped,
      isDetail: isDetail,
      tlp: tlp,
      findingId: findingId,
      findingRole: findingRole,
    );
  }
}
