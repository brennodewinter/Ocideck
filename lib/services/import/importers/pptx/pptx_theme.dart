import 'package:xml/xml.dart';
import '../../../../models/positioned_slide.dart';
import '../../models/source_slide.dart';
import '../../utils/xml_utils.dart';

import '../../models/source_theme.dart';
import 'pptx_context.dart';

/// Visible objects can override the standard Office theme completely. Prefer
/// the actual body font and colours when the source has explicit styles.
SourceTheme? visiblePowerPointTheme(
  List<SourceSlide> slides,
  SourceTheme? base,
) {
  final fonts = <String, int>{};
  final textColors = <int, int>{};
  final titleColors = <int, int>{};
  final accentColors = <int, int>{};
  for (final slide in slides.where((slide) => !slide.isHidden)) {
    final layout = slide.positionedLayout?.layout;
    if (layout == null) continue;
    for (final frame in layout.frames) {
      if (frame.fill case final color?
          when frame.width <= .025 || frame.height <= .025) {
        accentColors.update(color, (count) => count + 1, ifAbsent: () => 1);
      }
      for (final paragraph in frame.paragraphs) {
        for (final run in paragraph.runs) {
          if (run.font case final font? when font.isNotEmpty) {
            fonts.update(
              font,
              (count) => count + run.length,
              ifAbsent: () => run.length,
            );
          }
          if (run.color case final color?
              when color & 0x00ffffff != 0x00ffffff) {
            textColors.update(
              color,
              (count) => count + run.length,
              ifAbsent: () => run.length,
            );
            if (frame.kind == SlideFrameKind.text &&
                frame.y < .22 &&
                run.size >= .028) {
              titleColors.update(
                color,
                (count) => count + 1,
                ifAbsent: () => 1,
              );
            }
          }
        }
      }
    }
  }
  if (fonts.isEmpty && textColors.isEmpty && accentColors.isEmpty) return base;
  return SourceTheme(
    fontFamily: _mostCommon(fonts) ?? base?.fontFamily,
    accentColor: _visibleHex(_mostCommon(accentColors)) ?? base?.accentColor,
    textColor: _visibleHex(_mostCommon(textColors)) ?? base?.textColor,
    titleTextColor:
        _visibleHex(_mostCommon(titleColors)) ?? base?.titleTextColor,
    slideBackgroundColor: base?.slideBackgroundColor,
    titleBackgroundColor: base?.titleBackgroundColor,
    sectionBackgroundColor: base?.sectionBackgroundColor,
    footerText: base?.footerText,
    showPageNumbers: base?.showPageNumbers,
  );
}

T? _mostCommon<T>(Map<T, int> values) => values.entries
    .fold<MapEntry<T, int>?>(
      null,
      (best, entry) => best == null || entry.value > best.value ? entry : best,
    )
    ?.key;

String? _visibleHex(int? value) => value == null
    ? null
    : '#${(value & 0x00ffffff).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Salvage a [SourceTheme] from `ppt/theme/themeN.xml`.
///
/// DrawingML colour schemes name their slots `dk1`/`lt1`/`accent1`..`accent6`
/// (and `hlink`/`folHlink`). We map the most useful ones onto OciDeck's style
/// profile: `accent1` -> accent colour, `dk1` -> text colour. The font
/// scheme's major Latin typeface becomes the deck font family. Everything
/// else (minor font, effect schemes, bevels) is dropped — OciDeck's fixed
/// layouts do not carry them.
SourceTheme parseTheme(String xml, {String? titleTextColor}) {
  try {
    final doc = parseXmlSafe(xml);
    if (doc == null) return const SourceTheme();
    final clrScheme = descendantsLocal(doc, 'clrScheme').firstOrNull;
    final fontScheme = descendantsLocal(doc, 'fontScheme').firstOrNull;

    return SourceTheme(
      accentColor: _schemeColor(clrScheme, 'accent1'),
      textColor:
          _schemeColor(clrScheme, 'dk1') ?? _schemeColor(clrScheme, 'tx1'),
      titleTextColor: titleTextColor,
      slideBackgroundColor: _schemeColor(clrScheme, 'lt1'),
      fontFamily:
          _latinTypeface(fontScheme, 'majorFont') ??
          _latinTypeface(fontScheme, 'minorFont'),
    );
  } on Exception {
    return const SourceTheme();
  }
}

String? _schemeColor(XmlElement? clrScheme, String slot) {
  if (clrScheme == null) return null;
  final slotEl = childLocal(clrScheme, slot);
  if (slotEl == null) return null;
  // Colors are children like <a:srgbClr val="RRGGBB"/> or <a:sysClr val="..."
  // lastClr="RRGGBB"/>.
  final srgb = descendantsLocal(slotEl, 'srgbClr').firstOrNull;
  if (srgb != null) return _normalizeHex(srgb.getAttribute('val'));
  final sys = descendantsLocal(slotEl, 'sysClr').firstOrNull;
  if (sys != null) return _normalizeHex(sys.getAttribute('lastClr'));
  return null;
}

String? _latinTypeface(XmlElement? fontScheme, String fontEl) {
  if (fontScheme == null) return null;
  final font = childLocal(fontScheme, fontEl);
  if (font == null) return null;
  final latin = childLocal(font, 'latin');
  return latin?.getAttribute('typeface');
}

String? _normalizeHex(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  final h = hex.startsWith('#') ? hex.substring(1) : hex;
  return '#${h.toUpperCase()}';
}
