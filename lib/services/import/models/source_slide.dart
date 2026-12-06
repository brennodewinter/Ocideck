import '../../../models/positioned_slide.dart';
import 'body_block.dart';
import 'conversion_issue.dart';
import 'source_chart.dart';
import 'source_image.dart';
import 'source_table.dart';
import 'source_theme.dart';
import 'source_video.dart';

/// A positioned text box on a source slide, kept for free-form salvage.
///
/// OciDeck has no free positioning: when a source slide places several text
/// boxes independently, the classifier merges them into bullets or free
/// Markdown in reading order and records the lost positioning as an issue.
/// This struct carries the raw geometry so the classifier can compute a
/// sensible top-to-bottom, left-to-right order.
class PositionedText {
  const PositionedText({
    required this.text,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final String text;

  /// Normalised coordinates (0..1) on the source slide canvas.
  final double left;
  final double top;
  final double width;
  final double height;
}

/// The format-neutral, intermediate representation of one source slide.
///
/// Each importer (PPTX/ODP/KEY) parses its native model into this shape; the
/// classifier then maps it onto an OciDeck slide type and the writer emits
/// Marp Markdown. Everything that might be salvaged — chart, table, video,
/// audio, theme, hyperlinks, notes — has a field here so the lossless
/// "not converted" note slide can be produced accurately.
class SourceSlide {
  const SourceSlide({
    required this.index,
    this.title = '',
    this.subtitle = '',
    this.bodyBlocks = const [],
    this.images = const [],
    this.backgroundImage,
    this.chart,
    this.table,
    this.video,
    this.audioFileName,
    this.hyperlinks = const [],
    this.notes = '',
    this.comments = const [],
    this.theme,
    this.isHidden = false,
    this.isSection = false,
    this.positionedTexts = const [],
    this.parseIssues = const [],
    this.positionedLayout,
  });

  /// 0-based slide index in the source deck.
  final int index;

  final String title;
  final String subtitle;
  final List<BodyBlock> bodyBlocks;
  final List<SourceImage> images;
  final SourceImage? backgroundImage;
  final SourceChart? chart;
  final SourceTable? table;
  final SourceVideo? video;

  /// Local audio file name inside the archive, when the slide has audio.
  final String? audioFileName;

  /// Inline hyperlinks found in the slide text.
  final List<({String text, String url})> hyperlinks;

  /// Speaker notes.
  final String notes;

  /// Review comments (salvaged into user notes).
  final List<String> comments;

  /// Per-slide theme override; usually the deck-wide theme is applied, but a
  /// slide may carry its own colours.
  final SourceTheme? theme;

  /// Hidden slides become OciDeck `<!-- skip -->` slides.
  final bool isHidden;

  /// Section-divider slides become OciDeck `section` slides.
  final bool isSection;

  /// Raw positioned text boxes for free-form salvage.
  final List<PositionedText> positionedTexts;

  /// Verlies dat de *importer* al bij het parsen vaststelde — een onderdeel
  /// (grafiek, tabel, media, notities) of de hele dia die niet leesbaar bleek
  /// (#877). Losstaand van de classifier-issues: die ontstaan pas ná het
  /// parsen. De deckbouwer voegt beide samen tot één notitiedia, zodat een bij
  /// het parsen mislukt onderdeel net zo zichtbaar wordt gemeld als een
  /// onvertaalbaar onderdeel — niets verdwijnt stil.
  final List<ConversionIssue> parseIssues;
  final SourcePositionedSlide? positionedLayout;
}

class SourcePositionedSlide {
  const SourcePositionedSlide({
    required this.layout,
    required this.images,
    required this.formattingLosses,
  });

  final PositionedSlide layout;
  final Map<int, SourceImage> images;
  final Set<PositionedFormattingLoss> formattingLosses;

  SourcePositionedSlide withoutImages(bool Function(SourceImage) omit) =>
      SourcePositionedSlide(
        layout: layout,
        images: {
          for (final entry in images.entries)
            if (!omit(entry.value)) entry.key: entry.value,
        },
        formattingLosses: formattingLosses,
      );
}

enum PositionedFormattingLoss { shape, position, style, image, numbering }
