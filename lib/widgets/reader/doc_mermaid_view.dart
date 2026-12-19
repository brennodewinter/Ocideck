import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/settings.dart' show ThemeProfile;
import '../../l10n/app_localizations.dart';
import '../../services/mermaid_render_service.dart';
import '../../services/mermaid_theme.dart';
import '../../theme/app_theme.dart';
import '../../utils/sanitize_svg.dart';
import '../slides/mermaid_diagram.dart'
    show MermaidRenderer, mermaidSemanticLabel;

/// Draws a ```mermaid fenced block in the in-app documentation reader, instead
/// of leaving its source sitting as monospace text (which is what the reader did
/// before — the diagrams shipped but were never rendered).
///
/// The reader is a plain vertical scroll of prose, so this widget follows the
/// same grain: the diagram is drawn at its natural, readable size and its block
/// scrolls **horizontally** when it is wider than the column, while its height
/// flows into the document's own vertical scroll. That deliberately avoids
/// nesting a second vertical scroller inside the page (which would fight the
/// page scroll for the same drag) yet still lets a wide flowchart be reached in
/// full.
///
/// Rendering runs on the shared [MermaidRenderService] — the same hidden-WebView
/// engine the slides use, so a diagram looks identical in the reader and on a
/// slide. When it cannot render (most notably under `flutter test`, where there
/// is no WebView, but also a genuine render failure) the widget shows
/// [fallback]: the reader's ordinary code block, so the source is still visible
/// rather than an empty frame.
///
/// Documents with a style use the profile's colours on its paper. A reader
/// without a document profile, such as the help reader, follows app appearance.
class DocMermaidView extends StatefulWidget {
  const DocMermaidView({
    super.key,
    required this.source,
    required this.fallback,
    this.dark = false,
    this.themeProfile,
    this.scaleToFit = false,
    this.renderer,
  });

  /// The Mermaid definition (the text between the ```mermaid fences).
  final String source;

  /// Shown while rendering is impossible or has failed: the same monospace code
  /// block the reader uses for every other fence, so nothing is lost.
  final Widget fallback;

  /// App appearance used when there is no document style.
  final bool dark;

  /// The same profile used for the surrounding document text and paper.
  final ThemeProfile? themeProfile;

  /// When true, a diagram wider than the column is **scaled down** to fit
  /// (height follows proportionally) instead of scrolling horizontally. Used
  /// by the paginated "Pagina's"-weergave, where a scrollbar clips the diagram
  /// on a fixed-width sheet — the reader keeps [scaleToFit] false so a wide
  /// flowchart stays full-size and scrollable.
  final bool scaleToFit;

  /// Injectable for tests; defaults to the shared [MermaidRenderService].
  final MermaidRenderer? renderer;

  @override
  State<DocMermaidView> createState() => _DocMermaidViewState();
}

class _DocMermaidViewState extends State<DocMermaidView> {
  late Future<String?> _svg;
  final ScrollController _hScroll = ScrollController();

  MermaidRenderer get _render =>
      widget.renderer ?? MermaidRenderService.instance.render;

  // The renderer caches by source; include the profile used for this render.
  String get _effectiveSource {
    final profile = widget.themeProfile;
    if (profile != null) return mermaidWithThemeColors(widget.source, profile);
    return widget.dark ? mermaidWithDarkTheme(widget.source) : widget.source;
  }

  late String _renderSource;

  @override
  void initState() {
    super.initState();
    _renderSource = _effectiveSource;
    _svg = _render(_renderSource);
  }

  @override
  void didUpdateWidget(DocMermaidView old) {
    super.didUpdateWidget(old);
    if (old.source == widget.source &&
        old.themeProfile == widget.themeProfile &&
        old.dark == widget.dark &&
        old.renderer == widget.renderer) {
      return;
    }
    final source = _effectiveSource;
    if (source != _renderSource || old.renderer != widget.renderer) {
      _renderSource = source;
      _svg = _render(source);
    }
  }

  @override
  void dispose() {
    _hScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _svg,
      builder: (context, snap) {
        final raw = snap.data;
        if (raw != null) {
          final safe = sanitizeMermaidSvg(raw);
          final size = safe == null ? null : _naturalSize(safe);
          // Only draw when we have both a clean SVG and its intrinsic size; a
          // sizeless SVG can't be laid out in the vertical column without a
          // height, so it falls through to the source rather than collapsing.
          if (safe != null && size != null) {
            return Semantics(
              // #2731: label uit de bron (accTitle/accDescr of het
              // diagramtype), niet uit de SVG — de sanitizer stript
              // title/desc/aria bewust. De SVG zelf blijft uit de semantiek.
              label: mermaidSemanticLabel(widget.source),
              child: ExcludeSemantics(child: _diagram(context, safe, size)),
            );
          }
        }
        if (snap.connectionState != ConnectionState.done) return _loading();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.d(
                'Het Mermaid-diagram kon niet worden weergegeven. Hieronder staat de broncode.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            widget.fallback,
          ],
        );
      },
    );
  }

  Color get _cardColor {
    final profile = widget.themeProfile;
    if (profile != null) {
      return AppTheme.parseHexColor(profile.slideBackgroundColor);
    }
    return widget.dark ? AppTheme.docMermaidDarkCard : AppTheme.nearWhite;
  }

  Color get _cardBorder {
    final profile = widget.themeProfile;
    if (profile != null) {
      return AppTheme.parseHexColor(
        profile.tableBorderColor,
        fallback: AppTheme.ghBorder,
      );
    }
    return widget.dark ? AppTheme.docMermaidDarkBorder : AppTheme.ghBorder;
  }

  /// A slim, fixed-height frame while the (async) WebView render is in flight,
  /// so the document doesn't jump when the diagram arrives.
  Widget _loading() => Container(
    height: 64,
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: _cardColor,
      border: Border.all(color: _cardBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Center(
      child: SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    ),
  );

  Widget _diagram(BuildContext context, String svg, Size natural) {
    // In light mode the diagram is dark-on-transparent and the frame is
    // near-white; in dark mode it renders with Mermaid's dark theme (light
    // strokes) and the frame is dark — see [_cardColor]. The slide renderer
    // stays near-white in both themes on purpose (a slide is a white canvas,
    // exported theme-lessly); the reader is the one app-themed surface.
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _cardColor,
        border: Border.all(color: _cardBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final picture = SizedBox(
            width: natural.width,
            height: natural.height,
            child: SvgPicture.string(
              svg,
              width: natural.width,
              height: natural.height,
              fit: BoxFit.fill,
            ),
          );
          final overflows = natural.width > constraints.maxWidth + 0.5;
          if (!overflows) {
            // Fits the column: centre it, no scrolling needed.
            return Center(child: picture);
          }
          if (widget.scaleToFit) {
            // Paginated view: scale down to the column width so the diagram
            // isn't clipped with a scrollbar on a fixed-width sheet. Height
            // follows proportionally — same grain as the PDF's BoxFit.contain.
            final scale = constraints.maxWidth / natural.width;
            return Center(
              child: SizedBox(
                width: natural.width * scale,
                height: natural.height * scale,
                child: SvgPicture.string(
                  svg,
                  width: natural.width * scale,
                  height: natural.height * scale,
                  fit: BoxFit.fill,
                ),
              ),
            );
          }
          // Wider than the column: scroll horizontally, with a visible thumb so
          // it reads as scrollable rather than clipped.
          return Scrollbar(
            controller: _hScroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _hScroll,
              scrollDirection: Axis.horizontal,
              child: picture,
            ),
          );
        },
      ),
    );
  }
}

/// Prepends a Mermaid init directive selecting the built-in `dark` theme, so a
/// diagram rendered for the dark reader draws light strokes and text instead of
/// the default dark-on-light. `theme` is deliberately absent from
/// `kMermaidInitConfig`'s `secure` list, so a per-diagram directive may override
/// it without touching the locked-down security posture.
///
/// When the source already opens with its own `%%{init: …}%%` directive, the
/// `theme: dark` key is **merged into** that directive's JSON (existing keys
/// preserved, `theme` added or overwritten) instead of skipping it entirely —
/// a diagram that customises colours but not the theme still gets dark strokes
/// in the dark reader. When the source opens with YAML frontmatter (`---`),
/// the directive is placed after the closing `---` so the frontmatter stays
/// first.
String mermaidWithDarkTheme(String source) {
  final trimmed = source.trimLeft();

  // YAML frontmatter must stay the first line; add the directive after the
  // closing `---`.
  if (trimmed.startsWith('---')) {
    final fm = RegExp(
      r'^---[ \t]*\r?\n.*?\r?\n---[ \t]*\r?\n?',
      dotAll: true,
    ).firstMatch(source);
    if (fm != null) {
      return '${source.substring(0, fm.end)}%%{init: {"theme":"dark"}}%%\n${source.substring(fm.end)}';
    }
  }

  // Existing %%{init: …}%% directive: inject theme into its JSON so dark wins
  // even when the source set a different theme.
  final merged = injectIntoMermaidInit(source, {'theme': 'dark'});
  if (merged != null) return merged;

  return '%%{init: {"theme":"dark"}}%%\n$source';
}

/// The diagram's intrinsic pixel size, read from the SVG `viewBox`
/// (`minX minY width height`). Mermaid always emits a `viewBox` and sets the
/// `width`/`height` attributes to `100%`, so the `viewBox` is the only reliable
/// source of the true size. Returns `null` when there is no usable `viewBox`.
Size? _naturalSize(String svg) {
  final match = RegExp(r'viewBox\s*=\s*"([^"]*)"').firstMatch(svg);
  if (match == null) return null;
  final parts = match.group(1)!.trim().split(RegExp(r'[\s,]+'));
  if (parts.length != 4) return null;
  final w = double.tryParse(parts[2]);
  final h = double.tryParse(parts[3]);
  if (w == null || h == null || w <= 0 || h <= 0) return null;
  return Size(w, h);
}
