import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../core/result.dart';
import '../../models/conversion_issue.dart';
import '../../models/source_format.dart';
import '../../models/source_deck.dart';
import '../../models/source_image.dart';
import '../../models/source_slide.dart';
import '../../models/source_theme.dart';
import '../../pipeline/parse_guard.dart';
import '../../utils/archive_utils.dart';
import '../../utils/import_budget.dart';
import '../../../../utils/log.dart';
import '../import_failure.dart';
import '../importer.dart';
import 'pptx_context.dart';
import 'pptx_inherited_media.dart';
import 'pptx_slide.dart';
import 'pptx_theme.dart';

/// Imports a PowerPoint `.pptx` presentation or `.potx` template with slides.
///
/// The package is unzipped once; `presentation.xml`'s `sldIdLst` gives the
/// slide order, each `sldId`'s `r:id` is resolved through
/// `presentation.xml.rels` to `ppt/slides/slideN.xml`, and [parseSlide] turns
/// each into a [SourceSlide]. Hidden slides (`show="0"`) are kept and marked
/// `isHidden` so the writer can emit `<!-- skip -->`. The deck-level theme is
/// salvaged from `ppt/theme/theme1.xml` and the title/author from
/// `docProps/core.xml`.
class PptxImporter extends Importer {
  @override
  SourceFormat get format => SourceFormat.pptx;

  @override
  String get displayName => 'PowerPoint (.pptx)';

  @override
  Future<Result<ImportFailure, SourceDeck>> importBytes(
    List<int> bytes, {
    String? path,
    void Function(double progress, String message)? onProgress,
    ImportBudget budget = ImportBudget.standard,
    Archive? preDecoded,
  }) async {
    try {
      final archive = preDecoded ?? safeDecodeZip(bytes, budget: budget);
      final ctx = PptxContext(archive, budget: budget);

      final slideRefs = _orderedSlidePaths(ctx);
      if (slideRefs.isEmpty) {
        if (path?.toLowerCase().endsWith('.potx') == true && _isTemplate(ctx)) {
          final template = _templateAssets(ctx);
          return Ok(
            SourceDeck(
              slides: const [],
              title: _coreProperty(ctx, 'title'),
              author: _coreProperty(ctx, 'creator'),
              theme: _templateTheme(ctx),
              templateImages: template.images,
              templateMasterCount: _templateMasterCount(ctx),
              issues: template.issues,
            ),
          );
        }
        return const Err(
          ImportFailure(
            'Geen slides gevonden — is dit een geldig .pptx?',
            reason: ImportFailureReason.noSlides,
            args: {'formaat': 'pptx'},
          ),
        );
      }
      // Begrens vóór de dure per-dia parseerlus: het aantal `sldId`-knopen komt
      // rechtstreeks uit de bron en mag de allocatie niet sturen.
      if (slideRefs.length > budget.maxSlides) {
        throw ImportBudgetException('${budget.maxSlides} dia\'s');
      }

      final sectionStarts = _sectionStartSlideIds(ctx);
      final slides = <SourceSlide>[];
      for (var i = 0; i < slideRefs.length; i++) {
        final entry = slideRefs[i];
        // Isoleer een onverwachte fout tot déze dia (#877): een misvormde
        // slide-XML mag de rest van het deck niet meesleuren. De volgorde blijft
        // kloppen doordat de fallback een lege dia op dezelfde index is, met het
        // verlies genoteerd zodat het op de notitiedia komt.
        final parseIssues = <ConversionIssue>[];
        final slide =
            guardParse<SourceSlide>(
              sink: parseIssues,
              slideIndex: i,
              component: IssueComponent.slide,
              feature: 'Dia-inhoud',
              description: 'kon niet worden gelezen en is overgeslagen',
              logOp: 'PptxImporter: dia ${i + 1}',
              body: () => parseSlide(
                ctx,
                i,
                entry.path,
                isHidden: entry.isHidden,
                isSection: sectionStarts.contains(entry.slideId),
              ),
            ) ??
            SourceSlide(
              index: i,
              isHidden: entry.isHidden,
              isSection: sectionStarts.contains(entry.slideId),
              parseIssues: parseIssues,
            );
        slides.add(slide);
        onProgress?.call(
          (i + 1) / slideRefs.length,
          'Slide ${i + 1}/${slideRefs.length}',
        );
      }

      return Ok(
        SourceDeck(
          slides: slides,
          title: _coreProperty(ctx, 'title'),
          author: _coreProperty(ctx, 'creator'),
          theme: visiblePowerPointTheme(
            slides,
            _deckTheme(ctx, slideRefs.first.path),
          ),
        ),
      );
    } on ImportBudgetException catch (e) {
      logError(
        'PptxImporter: ${path ?? 'bestand'} overschrijdt het importbudget '
        '(${e.limitLabel})',
        e,
      );
      return Err(
        ImportFailure(
          'De presentatie overschrijdt de importlimiet (${e.limitLabel}).',
          cause: e,
          reason: ImportFailureReason.tooLarge,
          args: {'formaat': 'pptx', 'limiet': e.limitLabel},
        ),
      );
    } on FormatException catch (e) {
      logError(
        'PptxImporter: ${path ?? 'bestand'} is geen geldig zip-archief',
        e,
      );
      return Err(
        ImportFailure(
          'Dit bestand is geen geldig .pptx (beschadigd zip-archief).',
          cause: e,
          reason: ImportFailureReason.corrupt,
          args: const {'formaat': 'pptx'},
        ),
      );
    } on Exception catch (e) {
      logError('PptxImporter failed for ${path ?? 'bestand'}', e);
      return Err(
        ImportFailure(
          'Kon het .pptx niet lezen.',
          cause: e,
          reason: ImportFailureReason.unreadable,
          args: const {'formaat': 'pptx'},
        ),
      );
    }
  }

  List<_SlideRef> _orderedSlidePaths(PptxContext ctx) {
    final pres = ctx.readXml('ppt/presentation.xml');
    if (pres == null) return const [];
    final presRels = ctx.relsFor('ppt/presentation.xml');

    final sldIds = descendantsLocal(pres, 'sldId');
    final refs = <_SlideRef>[];
    for (final sldId in sldIds) {
      final rId = sldId.getAttribute('id', namespaceUri: relsNs);
      if (rId == null) continue;
      final target = ctx.resolveRel(presRels, rId, 'ppt/presentation.xml');
      if (target == null) continue;
      final isHidden = sldId.getAttribute('show') == '0';
      final slideId = int.tryParse(sldId.getAttribute('id') ?? '') ?? -1;
      refs.add(_SlideRef(target, isHidden, slideId));
    }
    return refs;
  }

  /// Slide ids that start a section (PowerPoint `p:sections` ext). These
  /// slides are marked `isSection` so the classifier maps them to an OciDeck
  /// `section` divider.
  Set<int> _sectionStartSlideIds(PptxContext ctx) {
    final pres = ctx.readXml('ppt/presentation.xml');
    if (pres == null) return const {};
    final ids = <int>{};
    for (final section in descendantsLocal(pres, 'section')) {
      final idAttr = section.getAttribute('spid') ?? section.getAttribute('id');
      final id = int.tryParse(idAttr ?? '');
      if (id != null) ids.add(id);
    }
    return ids;
  }

  String _coreProperty(PptxContext ctx, String localName) {
    final doc = ctx.readXml('docProps/core.xml');
    if (doc == null) return '';
    // Core props use the dc: namespace; match by local name.
    for (final el in doc.descendants.whereType<XmlElement>()) {
      if (el.name.local == localName) return el.innerText.trim();
    }
    return '';
  }

  bool _isTemplate(PptxContext ctx) {
    final contentTypes = ctx.readXml('[Content_Types].xml');
    if (contentTypes == null) return false;
    return descendantsLocal(contentTypes, 'Override').any(
      (entry) =>
          entry.getAttribute('PartName') == '/ppt/presentation.xml' &&
          entry.getAttribute('ContentType') ==
              'application/vnd.openxmlformats-officedocument.presentationml.template.main+xml',
    );
  }

  SourceTheme? _templateTheme(PptxContext ctx) {
    final master = ctx.firstRelatedPart(
      'ppt/presentation.xml',
      'ppt/slideMasters/',
    );
    if (master == null || ctx.readPart(master) == null) return null;
    final theme = ctx.firstRelatedPart(master, 'ppt/theme/');
    final themeXml = ctx.readPart(theme ?? 'ppt/theme/theme1.xml');
    final parsed = themeXml == null
        ? const SourceTheme()
        : parseTheme(themeXml);
    final masterXml = ctx.readXml(master);
    if (masterXml == null) return themeXml == null ? null : parsed;
    final background = descendantsLocal(masterXml, 'bgPr').firstOrNull;
    final color = background == null
        ? null
        : descendantsLocal(
            background,
            'srgbClr',
          ).firstOrNull?.getAttribute('val');
    final footer = masterXml.descendants
        .whereType<XmlElement>()
        .where(
          (shape) =>
              shape.name.local == 'sp' &&
              descendantsLocal(
                shape,
                'ph',
              ).any((ph) => ph.getAttribute('type') == 'ftr'),
        )
        .firstOrNull;
    final footerText = footer == null
        ? null
        : descendantsLocal(
            footer,
            't',
          ).map((part) => part.innerText).join().trim();
    final hf = descendantsLocal(masterXml, 'hf').firstOrNull;
    return SourceTheme(
      accentColor: parsed.accentColor,
      textColor: parsed.textColor,
      fontFamily: parsed.fontFamily,
      slideBackgroundColor:
          color == null || !RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(color)
          ? null
          : '#${color.toUpperCase()}',
      footerText: footerText?.isEmpty == true ? null : footerText,
      showPageNumbers: hf == null ? null : hf.getAttribute('sldNum') == '1',
    );
  }

  ({List<SourceImage> images, List<ConversionIssue> issues}) _templateAssets(
    PptxContext ctx,
  ) {
    final master = ctx.firstRelatedPart(
      'ppt/presentation.xml',
      'ppt/slideMasters/',
    );
    return master == null
        ? (images: <SourceImage>[], issues: <ConversionIssue>[])
        : templatePictures(ctx, master);
  }

  int _templateMasterCount(PptxContext ctx) {
    const part = 'ppt/presentation.xml';
    final rels = ctx.relsFor(part);
    return rels.keys
        .where(
          (id) =>
              ctx.resolveRel(rels, id, part)?.startsWith('ppt/slideMasters/') ==
              true,
        )
        .length;
  }

  SourceTheme? _deckTheme(PptxContext ctx, String firstSlidePath) {
    // Thema-onderdelen zijn niet verplicht genummerd in gebruiksvolgorde. De
    // eerste zichtbare dia wijst via indeling en model naar het thema dat de
    // auteur daadwerkelijk ziet; `theme1.xml` blijft alleen de terugval voor
    // eenvoudige bestanden zonder die relatieketen.
    final layout = ctx.firstRelatedPart(firstSlidePath, 'ppt/slideLayouts/');
    final master = layout == null
        ? null
        : ctx.firstRelatedPart(layout, 'ppt/slideMasters/');
    final theme = master == null
        ? null
        : ctx.firstRelatedPart(master, 'ppt/theme/');
    final themeXml = ctx.readPart(theme ?? 'ppt/theme/theme1.xml');
    if (themeXml == null) return null;
    return parseTheme(
      themeXml,
      titleTextColor: _explicitTitleColor(ctx.readXml(firstSlidePath)),
    );
  }
}

String? _explicitTitleColor(XmlDocument? document) {
  if (document == null) return null;
  for (final shape in descendantsLocal(document, 'sp')) {
    final role = descendantsLocal(
      shape,
      'ph',
    ).firstOrNull?.getAttribute('type');
    if (role != 'title' && role != 'ctrTitle') continue;
    final colors = <String>{};
    for (final run in descendantsLocal(shape, 'rPr')) {
      final fill = childLocal(run, 'solidFill');
      final rgb = fill == null ? null : childLocal(fill, 'srgbClr');
      final value = rgb?.getAttribute('val');
      if (value != null && RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
        colors.add('#${value.toUpperCase()}');
      }
    }
    return colors.length == 1 ? colors.single : null;
  }
  return null;
}

class _SlideRef {
  const _SlideRef(this.path, this.isHidden, this.slideId);
  final String path;
  final bool isHidden;
  final int slideId;
}
