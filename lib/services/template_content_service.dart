import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show rootBundle;

import '../models/deck_template.dart';
import '../models/improvement_y01.dart';
import '../models/slide.dart';
import '../utils/log.dart';
import 'markdown_service.dart';

/// Loads the example content of a deck template from its bundled document.
///
/// A template's content is a Markdown file per language
/// (`assets/templates/<id>.<lang>.md`), parsed by the same service that opens
/// any deck — a template is a document, not code. The requested language is
/// loaded; when no file exists for it, English is the fallback. The picker'
/// names and descriptions stay on the l10n route with all languages.
///
/// De enige uitzondering is [emptyDeckTemplateId]: dat sjabloon draagt geen
/// document, want leeg is de afwezigheid van inhoud. Het levert één lege dia.
class TemplateContentService {
  TemplateContentService({Future<String> Function(String key)? loadAsset})
    : _loadAsset = loadAsset ?? rootBundle.loadString;

  final Future<String> Function(String key) _loadAsset;

  /// Returns the fresh slides for a new deck from template [templateId], with
  /// the first (title) slide carrying [deckTitle]. Falls back to a bare title
  /// slide when the document is missing or unreadable, so deck creation never
  /// fails on a bad bundle.
  Future<List<Slide>> loadSlides(
    String templateId, {
    required String languageCode,
    required String deckTitle,
  }) async {
    // Leeg is geen document maar de afwezigheid ervan. Wie 'Leeg deck' kiest
    // krijgt één verse, lege dia om zelf te vullen — geen titelpagina die de
    // ingetypte titel al uitspreekt. Die titel blijft de deck-titel (front
    // matter, tabblad, bestandsnaam) en staat de gebruiker dus niet in de weg.
    if (templateId == emptyDeckTemplateId) {
      return [Slide.create(SlideType.bullets)];
    }
    String? markdown;
    for (final lang in [languageCode, 'en']) {
      try {
        markdown = await _loadAsset('assets/templates/$templateId.$lang.md');
        break;
      } on Exception catch (e) {
        logError('template_content_service.loadSlides', e);
      } on FlutterError catch (e) {
        // rootBundle meldt een ontbrekend asset als FlutterError, geen Exception.
        logError('template_content_service.loadSlides', e);
      }
    }
    return slidesFromTemplateMarkdown(markdown ?? '', deckTitle: deckTitle) ??
        [Slide.create(SlideType.title).copyWith(title: deckTitle)];
  }
}

/// De verse dia's uit de Markdown van een sjabloon, met [deckTitle] op de
/// eerste. Eén parseroute voor de ingebouwde sjablonen en de eigen sjablonen
/// uit `templates/` in een bibliotheek. `null` wanneer er geen dia in zit:
/// de ingebouwde route valt dan terug op een titeldia, een eigen sjabloon
/// meldt de fout in plaats van stil een leeg deck te openen.
List<Slide>? slidesFromTemplateMarkdown(
  String markdown, {
  required String deckTitle,
}) {
  final deck = markdown.isEmpty ? null : MarkdownService().parseDeck(markdown);
  if (deck == null || deck.slides.isEmpty) return null;
  final slides = List<Slide>.of(deck.slides);
  slides[0] = slides[0].copyWith(title: deckTitle);
  return slides;
}

/// Seeds the CTQ tree of an improvement-project template with the Y-01 name
/// entered in the setup step. The remaining starter branches stay intact.
List<Slide> applyImprovementY01ToSlides(
  List<Slide> slides,
  ImprovementY01Metric y01,
) {
  if (y01.name.trim().isEmpty) return slides;
  final index = slides.indexWhere(
    (slide) => slide.improvementTemplateId == 'ctq-tree',
  );
  if (index < 0 || slides[index].bullets.isEmpty) return slides;

  final result = List<Slide>.of(slides);
  final bullets = List<String>.of(result[index].bullets);
  bullets[0] = '${y01.name.trim()} — **Y-01**';
  result[index] = result[index].copyWith(bullets: bullets);
  return result;
}
