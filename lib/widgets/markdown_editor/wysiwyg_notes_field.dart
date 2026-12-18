import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../utils/error_snackbar.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/bullet_marker_svg.dart';
import '../../utils/markdown_paste_cleanup.dart';
import '../../utils/markdown_quill_codec.dart';
import '../../utils/visual_selection_markdown.dart';
import 'image_embed_builder.dart';
import '../edge_drag_auto_scroll.dart';
import '../reader/document_markdown_view.dart'
    show
        documentHeadingSize,
        kDocumentHeadingGapBottom,
        kDocumentHeadingGapTop,
        kDocumentListRowGap,
        kDocumentParagraphGap,
        kDocumentSubheadingGapTop;
import 'divider_embed_builder.dart';
import 'footnote_embed_builder.dart';
import 'markdown_editor_theme.dart';
import 'chart_embed_builder.dart';
import 'mermaid_embed_builder.dart';
import 'form_block_embed_builder.dart';
import 'pentest_block_embed_builder.dart';
import 'ocideck_table_embed_builder.dart';
import 'table_embed_builder.dart';
import 'table_embed_binding.dart';
import '../reader/document_search_overlay.dart';
import 'source_fragment_embed_builder.dart';
import 'spacer_embed_builder.dart';
import 'toc_embed_builder.dart';
import 'timeline_table_embed_builder.dart';
import 'transcript_embed_builder.dart';

/// The Quill [DefaultStyles] for the document/notes WYSIWYG surface, derived
/// entirely from [theme] so every block honours the app theme.
///
/// Every block type we render **must** be listed here. Quill merges these over
/// its own `DefaultStyles.getInstance(context)`, so any field left unset falls
/// back to that ambient default — and the ambient default colours text from the
/// surrounding `DefaultTextStyle`, which on the document surface reads as a
/// brand/link-like colour in the light theme (EU-blue under the Europa theme).
/// That is exactly how bullet-list items once rendered blue while headings and
/// prose stayed on-surface: `lists` was simply absent here.
///
/// A list has **two** coloured parts and Quill colours them from **two** style
/// fields: the item text follows `lists.style`, but the marker (bullet dot /
/// number) follows `leading.style` — the leading builder does
/// `leading.style.copyWith(color: fontColor)` and `fontColor` is null unless the
/// line carries an explicit colour attribute, so `copyWith` keeps
/// `leading.style.color`. Setting `lists` alone fixed the text but left the
/// marker on the ambient blue; both must be pinned to [MarkdownEditorTheme.bodyStyle]
/// so item text *and* marker match a paragraph in light and dark.
@visibleForTesting
DefaultStyles defaultStylesFor(MarkdownEditorTheme theme) {
  final body = theme.bodyStyle;
  final doc = theme.documentTypography;
  // Op een pagina schrijven betekent in de maten van die pagina schrijven: dan
  // levert dezelfde tekst dezelfde hoogte op als in de weergave, en valt een
  // pagina-einde in de schrijfstand op dezelfde plek als in de druk. Zonder die
  // stand blijft de compacte notitietypografie gelden.
  DefaultTextBlockStyle block(TextStyle style) => DefaultTextBlockStyle(
    style,
    HorizontalSpacing.zero,
    // Derde plek is de ruimte *om het blok*, vierde die tússen de regels erin.
    // De witruimte na een alinea hoort dus in de derde. In de vierde gezet deed
    // hij niets zichtbaars, en werd het schrijfvlak één muur tekst.
    doc
        ? const VerticalSpacing(0, kDocumentParagraphGap)
        : const VerticalSpacing(6, 0),
    VerticalSpacing.zero,
    null,
  );

  DefaultTextBlockStyle heading(int level) {
    // De kopmaten volgen de basislettergrootte van het schrijfvlak, zodat een
    // documentstijl met een grotere letter ook grotere koppen krijgt — en de
    // hoogte in de schrijfstand gelijk blijft aan die in de druk.
    final size = documentHeadingSize(level, bodyFontSize: theme.fontSize);
    return DefaultTextBlockStyle(
      body.copyWith(
        // De kopletter van de documentstijl, zoals in de lezer en de export;
        // zonder aparte kopletter blijft dit de bodyletter (#2119).
        fontFamily: doc
            ? theme.profile?.effectiveDocumentHeadingFontFamily ??
                  theme.fontFamily
            : theme.fontFamily,
        fontSize: doc
            ? size
            : theme.fontSize + (level == 1 ? 8 : (level == 2 ? 4 : 2)),
        fontWeight: doc && level <= 2 ? FontWeight.w800 : FontWeight.bold,
        height: doc ? 1.25 : null,
        color: level == 1 ? theme.heading : theme.subheading,
      ),
      HorizontalSpacing.zero,
      doc
          ? VerticalSpacing(
              level <= 2 ? kDocumentHeadingGapTop : kDocumentSubheadingGapTop,
              kDocumentHeadingGapBottom,
            )
          : const VerticalSpacing(6, 0),
      VerticalSpacing.zero,
      null,
    );
  }

  return DefaultStyles(
    paragraph: block(body),
    // Bullet/numbered list **item text**: the body colour, not Quill's ambient
    // default (a link/brand colour in the light theme). Spacing mirrors Quill's
    // own list defaults.
    lists: _listStylesFor(theme),
    // The list **marker** (bullet dot / number) is coloured from `leading`, not
    // `lists`. Pin it to the body colour too, else the dot stays on the ambient
    // blue while its own item text is on-surface (visible under Europa).
    leading: DefaultTextBlockStyle(
      body,
      HorizontalSpacing.zero,
      VerticalSpacing.zero,
      VerticalSpacing.zero,
      null,
    ),
    h1: heading(1),
    h2: heading(2),
    h3: heading(3),
    h4: heading(4),
    h5: heading(5),
    h6: heading(6),
    // Blokcitaten: dezelfde gestileerde container als de lezer — een gekleurde
    // balk links, een getinte achtergrond, en de citaattekst een tint lager.
    // Quill's standaard is een grijze streep met vervaagde tekst; dat leest als
    // een ander ontwerp, niet als dezelfde tekst in een andere stand.
    quote: DefaultTextBlockStyle(
      body.copyWith(color: theme.quoteText),
      HorizontalSpacing(14, 12),
      doc ? const VerticalSpacing(8, 20) : const VerticalSpacing(6, 0),
      const VerticalSpacing(6, 2),
      BoxDecoration(
        color: theme.quoteBg,
        border: Border(left: BorderSide(color: theme.quoteBar, width: 3)),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(6),
          bottomRight: Radius.circular(6),
        ),
      ),
    ),
    // Codeblokken: hetzelfde omrande vlak als de lezer — achtergrond, rand,
    // afgeronde hoeken, monospace op 13,5 pt. Quill's standaard is een licht-
    // grijs vlak met blauwe tekst; dat is een andere kleur en een andere maat
    // dan de weergave naast de bron.
    code: DefaultTextBlockStyle(
      body.copyWith(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Menlo', 'Consolas', 'Courier New'],
        fontSize: 13.5,
        height: 1.45,
        color: theme.codeText,
      ),
      HorizontalSpacing(12, 12),
      doc ? const VerticalSpacing(12, 24) : const VerticalSpacing(6, 0),
      VerticalSpacing.zero,
      BoxDecoration(
        color: theme.codeBackground,
        border: Border.all(color: theme.border),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
    bold: body.copyWith(fontWeight: FontWeight.bold),
    italic: body.copyWith(fontStyle: FontStyle.italic),
    strikeThrough: body.copyWith(decoration: TextDecoration.lineThrough),
    inlineCode: InlineCodeStyle(
      style: body.copyWith(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Menlo', 'Consolas', 'Courier New'],
      ),
      backgroundColor: theme.inlineCodeBackground,
      radius: const Radius.circular(3),
    ),
    link: body.copyWith(
      color: theme.link,
      decoration: TextDecoration.underline,
      decorationColor: theme.link,
    ),
    placeHolder: DefaultTextBlockStyle(
      theme.hintStyle,
      HorizontalSpacing.zero,
      VerticalSpacing.zero,
      VerticalSpacing.zero,
      null,
    ),
  );
}

/// De stijl van lijstblokken, incl. het taaklijst-vinkje. Los van
/// [defaultStylesFor] om die onder de methodenlengte-limiet te houden.
DefaultListBlockStyle _listStylesFor(MarkdownEditorTheme theme) {
  final doc = theme.documentTypography;
  return DefaultListBlockStyle(
    theme.bodyStyle,
    HorizontalSpacing.zero,
    doc
        ? const VerticalSpacing(0, kDocumentParagraphGap)
        : const VerticalSpacing(6, 0),
    doc
        ? const VerticalSpacing(0, kDocumentListRowGap)
        : const VerticalSpacing(0, 6),
    null,
    // Vinkje in de kleuren van de documentstijl: Quill's eigen checkbox
    // kleurt uit de ambient colorScheme (het app-thema) en viel daarmee
    // uit de toon van een gekozen profiel. Dezelfde kleuren als `_checkMarker`
    // in de lezer, zodat schrijven en lezen er gelijk uitzien.
    _ThemedCheckboxBuilder(
      checkedColor: theme.checkboxChecked ?? theme.accent,
      uncheckedColor: theme.checkboxEmpty ?? theme.hint,
      size: theme.fontSize + 2,
    ),
  );
}

/// Tekent het vinkje van een taaklijstitem met de kleuren van het
/// [MarkdownEditorTheme] in plaats van de ambient `colorScheme`. Vorm en
/// maat volgen `_checkMarker` in de lezer: een outline-icoon in de
/// checklistkleur van het profiel.
class _ThemedCheckboxBuilder extends QuillCheckboxBuilder {
  _ThemedCheckboxBuilder({
    required this.checkedColor,
    required this.uncheckedColor,
    required this.size,
  });

  final Color checkedColor;
  final Color uncheckedColor;
  final double size;

  @override
  Widget build({
    required BuildContext context,
    required bool isChecked,
    required ValueChanged<bool> onChanged,
  }) {
    return Semantics(
      checked: isChecked,
      child: GestureDetector(
        onTap: () => onChanged(!isChecked),
        child: Padding(
          padding: EdgeInsets.only(right: size / 2),
          child: Icon(
            isChecked
                ? Icons.check_box_outlined
                : Icons.check_box_outline_blank,
            size: size,
            color: isChecked ? checkedColor : uncheckedColor,
          ),
        ),
      ),
    );
  }
}

class WysiwygNotesField extends StatefulWidget {
  final QuillController controller;
  final ScrollController scrollController;
  final FocusNode focusNode;
  final MarkdownEditorTheme editorTheme;
  final String hintText;
  final bool expand;
  final EdgeInsetsGeometry contentPadding;
  final bool bordered;

  /// Optioneel: vang Cmd/Ctrl+V af vóór de standaard plak. Geeft `true` terug
  /// wanneer de plak is afgehandeld (bijv. klembord-afbeelding → markdown).
  final Future<bool> Function()? tryConsumePaste;

  /// Sleutel op de Quill-editor, zodat de aanroeper zijn render-object kan
  /// bereiken. De documentmodus leest daaruit waar de blokken staan en hoe hoog
  /// ze zijn — de enige eerlijke bron voor een pagina-einde in de schrijfstand,
  /// want dat einde hoort te vallen waar het geschreven blok werkelijk eindigt.
  final GlobalKey<EditorState>? editorKey;

  /// Markeer een structurele embedhandeling als eigen undo-stap bij de eigenaar
  /// van het document. Gewoon typen blijft bewust samenvoegbaar.
  final VoidCallback? onDiscreteVisualEdit;
  final ValueChanged<String>? onTapLink;

  const WysiwygNotesField({
    super.key,
    required this.controller,
    required this.scrollController,
    required this.focusNode,
    required this.editorTheme,
    required this.hintText,
    this.expand = false,
    this.contentPadding = const EdgeInsets.all(10),
    this.bordered = true,
    this.tryConsumePaste,
    this.editorKey,
    this.onDiscreteVisualEdit,
    this.onTapLink,
  });

  @override
  State<WysiwygNotesField> createState() => _WysiwygNotesFieldState();
}

class _WysiwygNotesFieldState extends State<WysiwygNotesField> {
  final TableEmbedControllerStore _tableEditors = TableEmbedControllerStore();

  /// Eigen sleutel op de Quill-editor wanneer de aanroeper geen [editorKey]
  /// meegeeft — de selectie-reveal hieronder heeft `QuillRawEditorState`
  /// nodig ook in vlakken die zelf niets aan de editor vragen.
  final GlobalKey<EditorState> _ownEditorKey = GlobalKey<EditorState>();
  TextSelection? _lastSelection;

  GlobalKey<EditorState> get _editorKey => widget.editorKey ?? _ownEditorKey;

  @override
  void initState() {
    super.initState();
    _lastSelection = widget.controller.selection;
    widget.controller.addListener(_revealMovedSelectionEdge);
  }

  @override
  void didUpdateWidget(WysiwygNotesField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_revealMovedSelectionEdge);
      widget.controller.addListener(_revealMovedSelectionEdge);
      _lastSelection = widget.controller.selection;
    }
  }

  /// #2906: Quill toont bij een niet-ingeklapte selectie het document-eerste
  /// eindpunt (`getOffsetToRevealCursor` kiest `endpoints.first`), niet het
  /// eind dat bewoog — een verlengde selectie verdween zo uit beeld, of de
  /// weergave sprong terug naar het anker. Na elke selectiewijziging brengen
  /// we het bewogen eind zelf in beeld, zoals `EditableText` het doet. Bij
  /// een sleep doet Quill dat al per aanwijzerstap; dit dekt het toetsenbord
  /// en elke programmatisch gezette selectie.
  void _revealMovedSelectionEdge() {
    final selection = widget.controller.selection;
    final previous = _lastSelection;
    _lastSelection = selection;
    if (!selection.isValid || selection.isCollapsed || selection == previous) {
      return;
    }
    final moved =
        previous != null && selection.extentOffset == previous.extentOffset
        ? selection.base
        : selection.extent;
    // Na het frame: het render-model kent dan de nieuwe selectie en de
    // caret-rect van het eind klopt.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = _editorKey.currentState;
      if (state is QuillRawEditorState && state.scrollController.hasClients) {
        state.bringIntoView(moved);
      }
    });
  }

  /// Knippen en kopiëren zetten de Markdown van de selectie op het klembord,
  /// niet de platte tekst van Quill. Die mist de lijststreep en het vinkje
  /// (#2398). Een knip wist de regelafsluiter mee wanneer de hele regel
  /// geselecteerd was, anders blijft er een lege `- [ ]` staan.
  Future<void> _copySelection({required bool cut}) async {
    final controller = widget.controller;
    final selection = controller.selection;
    if (!selection.isValid || selection.isCollapsed) return;
    final payload = visualClipboardPayload(
      controller.document,
      selection.start,
      selection.end,
    );
    if (payload == null) return;
    // De klembordschrijving is async: wijzigt de inhoud ondertussen, dan
    // wijzen de vastgelegde offsets naar een ander bereik. Een knip wist
    // dan niets — liever een kopie dan de verkeerde tekst weg (#2466).
    var changed = false;
    final changeWatch = cut
        ? controller.document.changes.listen((_) => changed = true)
        : null;
    await Clipboard.setData(ClipboardData(text: payload.markdown));
    // Niet awaiten: de cancel heeft meteen effect, en een extra event-loop-
    // beurt ná de klembordschrijving zou dit punt pas ná een settle bereiken.
    unawaited(changeWatch?.cancel() ?? Future<void>.value());
    if (!cut || !mounted) return;
    if (changed || !identical(widget.controller, controller)) {
      _reportClipboardMoved(
        'Knippen overgeslagen: de tekst is tussendoor gewijzigd.',
      );
      return;
    }
    final length = controller.document.length;
    final start = payload.start.clamp(0, length);
    final end = payload.end.clamp(start, length);
    controller.replaceText(
      start,
      end - start,
      '',
      TextSelection.collapsed(offset: start),
    );
    widget.onDiscreteVisualEdit?.call();
  }

  /// Het contextmenu (rechtermuisknop, lang drukken) kopieert, knipt en plakt
  /// langs dezelfde route als Cmd/Ctrl+C, X en V. Quills eigen menu zet alleen
  /// platte tekst op het klembord, en dan is het hele #2439-gat via de muis
  /// weer open.
  Widget _contextMenu(BuildContext context, QuillRawEditorState state) {
    final items = [
      for (final item in state.contextMenuButtonItems)
        switch (item.type) {
          ContextMenuButtonType.copy => item.copyWith(
            onPressed: () {
              state.hideToolbar();
              _copySelection(cut: false);
            },
          ),
          ContextMenuButtonType.cut => item.copyWith(
            onPressed: () {
              state.hideToolbar();
              _copySelection(cut: true);
            },
          ),
          // Plakken ook: Quills eigen plak kent onze Markdown-, afbeelding- en
          // opschoonroute niet, en dan plakt het menu anders dan Cmd/Ctrl+V.
          ContextMenuButtonType.paste => item.copyWith(
            onPressed: () {
              state.hideToolbar();
              _pasteSanitized();
            },
          ),
          _ => item,
        },
    ];
    return TextFieldTapRegion(
      child: AdaptiveTextSelectionToolbar.buttonItems(
        buttonItems: items,
        anchors: state.contextMenuAnchors,
      ),
    );
  }

  /// [plainOnly] is de Shift+Ctrl/Cmd+V-variant: alleen de platte-tekst-
  /// variant van het klembord, nooit de slimme plak van de eigenaar
  /// (afbeelding, tabel, HTML→Markdown).
  Future<void> _pasteSanitized({bool plainOnly = false}) async {
    // Plakken is één atomaire handeling op de positie van het moment van
    // de opdracht: de caret én de revisie liggen vóór de eerste await vast.
    // Verandert de inhoud tijdens de klembordlezing, dan gokken we niet
    // naar een nieuwe plek maar melden we dat (#2466).
    final controller = widget.controller;
    final caret = controller.selection;
    var changed = false;
    final changeWatch = controller.document.changes.listen(
      (_) => changed = true,
    );
    var consumed = false;
    if (!plainOnly && widget.tryConsumePaste != null) {
      consumed = await widget.tryConsumePaste!();
    }
    final data = consumed
        ? null
        : await Clipboard.getData(Clipboard.kTextPlain);
    unawaited(changeWatch.cancel());
    if (consumed || !mounted) return;
    final raw = data?.text;
    if (raw == null || raw.isEmpty) return;
    if (changed || !identical(widget.controller, controller)) {
      _reportClipboardMoved(
        'Plakken overgeslagen: de invoegpositie is tussendoor gewijzigd.',
      );
      return;
    }
    final text = sanitizeMarkdownPaste(raw);
    final index = caret.isValid
        ? caret.baseOffset.clamp(0, controller.document.length - 1)
        : controller.document.length - 1;
    final extent = caret.isValid
        ? caret.extentOffset.clamp(index, controller.document.length - 1)
        : index;
    controller.replaceText(
      index,
      extent - index,
      text,
      TextSelection.collapsed(offset: index + text.length),
    );
  }

  /// Zegt dat een klembordhandeling is overgeslagen omdat het document
  /// tijdens de async I/O veranderde — een melding, geen gok (#2466).
  void _reportClipboardMoved(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: CopyableMessage(context.l10n.d(message))));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: widget.editorTheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: widget.bordered
            ? Border.all(color: widget.editorTheme.border)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.keyV, control: true):
              _SanitizedPasteIntent(),
          SingleActivator(LogicalKeyboardKey.keyV, meta: true):
              _SanitizedPasteIntent(),
          SingleActivator(LogicalKeyboardKey.keyV, control: true, shift: true):
              _PlainPasteIntent(),
          SingleActivator(LogicalKeyboardKey.keyV, meta: true, shift: true):
              _PlainPasteIntent(),
          SingleActivator(LogicalKeyboardKey.keyC, control: true):
              _CopyMarkdownIntent(),
          SingleActivator(LogicalKeyboardKey.keyC, meta: true):
              _CopyMarkdownIntent(),
          SingleActivator(LogicalKeyboardKey.keyX, control: true):
              _CutMarkdownIntent(),
          SingleActivator(LogicalKeyboardKey.keyX, meta: true):
              _CutMarkdownIntent(),
        },
        child: Actions(
          actions: {
            _SanitizedPasteIntent: CallbackAction<_SanitizedPasteIntent>(
              onInvoke: (_) {
                _pasteSanitized();
                return null;
              },
            ),
            _PlainPasteIntent: CallbackAction<_PlainPasteIntent>(
              onInvoke: (_) {
                _pasteSanitized(plainOnly: true);
                return null;
              },
            ),
            _CopyMarkdownIntent: CallbackAction<_CopyMarkdownIntent>(
              onInvoke: (_) {
                _copySelection(cut: false);
                return null;
              },
            ),
            _CutMarkdownIntent: CallbackAction<_CutMarkdownIntent>(
              onInvoke: (_) {
                _copySelection(cut: true);
                return null;
              },
            ),
          },
          child: DocumentStyleScope(
            profile: widget.editorTheme.profile,
            child: EdgeDragAutoScroll(
              scroll: widget.scrollController,
              child: QuillEditor.basic(
                controller: widget.controller,
                focusNode: widget.focusNode,
                scrollController: widget.scrollController,
                config: QuillEditorConfig(
                  onLaunchUrl: widget.onTapLink,
                  // De vastgepinde Quill-versie biedt alleen hier toegang tot lijstnummering.
                  // ignore: experimental_member_use
                  customLeadingBlockBuilder: _listLeading,
                  // De tabelcellen verwerken hun eigen taps en tekstfocus.
                  // Quill ziet dezelfde tik; zijn caret voor de gehele embed
                  // zou een lang document anders naar een andere rij scrollen.
                  onTapDown: (details, _) {
                    // Een tik buiten elke tabel bedoelt de documentcaret.
                    // De skipRequestKeyboard-bewaker van een cel geldt zolang
                    // die cel de aandacht heeft; als Quill daarna nooit om het
                    // toetsenbord vroeg blijft de vlag als stil restant liggen
                    // en slikt hij de eerste buitenklik (#2461).
                    if (!_tableEditors.containsTableAt(
                      details.globalPosition,
                    )) {
                      widget.controller.skipRequestKeyboard = false;
                      return false;
                    }
                    return true;
                  },
                  onTapUp: (details, _) =>
                      _tableEditors.containsTableAt(details.globalPosition),
                  editorKey: _editorKey,
                  contextMenuBuilder: _contextMenu,
                  expands: widget.expand,
                  padding: widget.contentPadding,
                  placeholder: widget.hintText,
                  customStyles: defaultStylesFor(widget.editorTheme),
                  // GFM-tabellen komen als `x-embed-table`-embed binnen (zie
                  // MarkdownQuillCodec) en worden hier als gerenderde, bewerkbare
                  // tabel getekend i.p.v. losse woorden. Een `---`-scheiding komt als
                  // `divider`-embed binnen en wordt een horizontale lijn — zonder deze
                  // builder tekent Quill er een RenderErrorBox voor. De
                  // `<!-- toc -->`-marker komt als `x-embed-toc`-embed binnen en
                  // wordt de inhoudsopgave-voorbeeldweergave.
                  // De voetnoot komt in twee delen binnen: de verwijzing als
                  // inline-embed (het merkteken) en de definitie als blok-embed
                  // (de invulbare notenregel).
                  embedBuilders: [
                    const ImageEmbedBuilder(),
                    TimelineTableEmbedBuilder(
                      onDiscreteEdit: widget.onDiscreteVisualEdit,
                      controllerStore: _tableEditors,
                    ),
                    OciMarkedTableEmbedBuilder(
                      onDiscreteEdit: widget.onDiscreteVisualEdit,
                      controllerStore: _tableEditors,
                    ),
                    TableEmbedBuilder(
                      onDiscreteEdit: widget.onDiscreteVisualEdit,
                      controllerStore: _tableEditors,
                    ),
                    const DividerEmbedBuilder(),
                    TocEmbedBuilder(onTapLink: widget.onTapLink),
                    const SpacerEmbedBuilder(),
                    const TranscriptEmbedBuilder(),
                    const MermaidEmbedBuilder(),
                    const ChartEmbedBuilder(),
                    const PentestBlockEmbedBuilder(),
                    const FormBlockEmbedBuilder(),
                    const SourceFragmentEmbedBuilder(),
                    const FootnoteRefEmbedBuilder(),
                    const FootnoteDefEmbedBuilder(),
                  ],
                  // Het vangnet. Een embed-type zonder bouwer wierp een
                  // `UnimplementedError` tijdens het tekenen van de regel, en dan
                  // is niet één alinea stuk maar het hele schrijfvlak: er staat
                  // een foutscherm in plaats van het document. Een gat hoort een
                  // rafeltje te zijn, geen dichtgeslagen deur.
                  unknownEmbedBuilder: const FallbackEmbedBuilder(),
                  autoFocus: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _listLeading(Node node, LeadingConfig config) {
    final theme = widget.editorTheme;
    if (theme.documentTypography && config.attribute == Attribute.ul) {
      final svg = documentBulletSvg(theme.profile);
      if (svg == null) return null;
      final fontSize = MediaQuery.textScalerOf(
        context,
      ).scale(config.style?.fontSize ?? theme.fontSize);
      final size = fontSize * 0.66;
      return ExcludeDocumentSearch(
        child: Container(
          alignment: Alignment.centerRight,
          width: config.width!,
          height: fontSize * theme.lineHeight,
          padding: EdgeInsets.only(right: config.padding!),
          child: SvgPicture.string(svg, width: size, height: size),
        ),
      );
    }
    if (config.index == null) return null;
    return ExcludeDocumentSearch(
      child: QuillNumberPoint(
        index: config.getIndexNumberByIndent!,
        indentLevelCounts: config.indentLevelCounts,
        count: config.count,
        style: config.style!,
        attrs: config.attrs,
        width: config.width!,
        padding: config.padding!,
      ),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_revealMovedSelectionEdge);
    _tableEditors.dispose();
    super.dispose();
  }
}

class _SanitizedPasteIntent extends Intent {
  const _SanitizedPasteIntent();
}

class _PlainPasteIntent extends Intent {
  const _PlainPasteIntent();
}

class _CopyMarkdownIntent extends Intent {
  const _CopyMarkdownIntent();
}

class _CutMarkdownIntent extends Intent {
  const _CutMarkdownIntent();
}

/// Inserts sanitized plain text at the cursor in a Quill document.
void insertSanitizedPlainText(QuillController controller, String raw) {
  final text = sanitizeMarkdownPaste(raw);
  final index = controller.selection.baseOffset;
  final length = controller.selection.extentOffset - index;
  controller.replaceText(
    index,
    length,
    text,
    TextSelection.collapsed(offset: index + text.length),
  );
}

/// Reloads the Quill document from sanitized markdown.
void loadSanitizedMarkdown(QuillController controller, String markdown) {
  controller.document = MarkdownQuillCodec.documentFromMarkdown(
    normalizeRichTextMarkdownForStorage(markdown),
  );
}
