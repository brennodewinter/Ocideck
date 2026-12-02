import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'markdown_editor_theme.dart';
import 'retro_document_codes.dart';
import 'retro_document_palette.dart';

class RetroDocumentToolbar extends StatelessWidget {
  const RetroDocumentToolbar({
    super.key,
    required this.palette,
    required this.onPaletteChanged,
    required this.codesVisible,
    required this.onToggleCodes,
  });

  final RetroDocumentPalette palette;
  final ValueChanged<RetroDocumentPalette> onPaletteChanged;
  final bool codesVisible;
  final VoidCallback onToggleCodes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact =
          constraints.maxWidth < 360 &&
          MediaQuery.textScalerOf(context).scale(14) >= 21;
      return _buildControls(context, compact: compact);
    },
  );

  Widget _buildControls(BuildContext context, {required bool compact}) {
    final l10n = context.l10n;
    final toggleLabel = l10n.d('Onderwaterscherm');
    final shortcut = l10n.d('Alt+F3');
    final style = OutlinedButton.styleFrom(
      foregroundColor: palette.text,
      backgroundColor: codesVisible ? palette.selection : palette.chrome,
      side: BorderSide(color: palette.border),
    );
    final toggle = OutlinedButton(
      onPressed: onToggleCodes,
      style: style,
      child: compact
          ? const Icon(Icons.code)
          : Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(toggleLabel),
                _RetroKeycap(label: shortcut, color: palette.border),
              ],
            ),
    );
    return ColoredBox(
      color: palette.chrome,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PopupMenuButton<RetroDocumentPalette>(
              initialValue: palette,
              tooltip: compact
                  ? '${l10n.d('Schermkleuren')} · ${palette.label(context)}'
                  : l10n.d('Schermkleuren'),
              color: palette.chrome,
              icon: compact
                  ? Icon(Icons.palette_outlined, color: palette.text)
                  : null,
              onSelected: onPaletteChanged,
              itemBuilder: (menuContext) => [
                for (final option in RetroDocumentPalette.values)
                  PopupMenuItem(
                    value: option,
                    child: Text(
                      option.label(menuContext),
                      style: TextStyle(color: palette.text),
                    ),
                  ),
              ],
              child: compact ? null : _paletteLabel(context),
            ),
            Semantics(
              toggled: codesVisible,
              child: compact
                  ? Tooltip(message: '$toggleLabel · $shortcut', child: toggle)
                  : toggle,
            ),
          ],
        ),
      ),
    );
  }

  Widget _paletteLabel(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            palette.label(context),
            style: TextStyle(color: palette.text),
          ),
        ),
        const SizedBox(width: 4),
        Icon(Icons.arrow_drop_down, color: palette.text),
      ],
    ),
  );
}

class RetroDocumentCodePanel extends StatefulWidget {
  const RetroDocumentCodePanel({
    super.key,
    required this.controller,
    required this.theme,
    this.onDiscreteVisualEdit,
    this.onFormatRemoved,
    this.onRevealSelection,
    this.onUndo,
  });

  final QuillController controller;
  final MarkdownEditorTheme theme;
  final VoidCallback? onDiscreteVisualEdit;
  final VoidCallback? onFormatRemoved;
  final ValueChanged<TextSelection>? onRevealSelection;
  final VoidCallback? onUndo;

  @override
  State<RetroDocumentCodePanel> createState() => _RetroDocumentCodePanelState();
}

class _RetroDocumentCodePanelState extends State<RetroDocumentCodePanel> {
  final _focus = FocusNode(debugLabel: 'Onderwaterscherm', skipTraversal: true);
  final _scroll = ScrollController();
  final _rowKeys = <int, GlobalKey>{};
  late TextSelection _selection;
  late List<RetroDocumentCodeLine> _lines;
  RetroDocumentCode? _selectedCode;
  RetroDocumentCode? _removedCode;
  bool _selectingFromPanel = false;
  bool _revealScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_controllerChanged);
    _readCodes();
    _revealCaretLine();
  }

  @override
  void didUpdateWidget(covariant RetroDocumentCodePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == oldWidget.controller) return;
    oldWidget.controller.removeListener(_controllerChanged);
    widget.controller.addListener(_controllerChanged);
    _selectedCode = null;
    _removedCode = null;
    _readCodes();
    _revealCaretLine();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_controllerChanged);
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _readCodes() {
    _selection = widget.controller.selection;
    _lines = retroDocumentCodeLines(
      widget.controller,
      caretOffset: _selection.isValid ? _selection.start : 0,
    );
    final offsets = _lines.map((line) => line.start).toSet();
    _rowKeys.removeWhere((offset, _) => !offsets.contains(offset));
    for (final offset in offsets) {
      _rowKeys.putIfAbsent(offset, GlobalKey.new);
    }
  }

  void _controllerChanged() {
    final moved = _selection != widget.controller.selection;
    setState(() {
      if (moved && !_selectingFromPanel) {
        _selectedCode = null;
        _removedCode = null;
      }
      _readCodes();
      if (_selectedCode case final selected?) {
        _selectedCode = _lines
            .expand((line) => line.parts)
            .map((part) => part.code)
            .whereType<RetroDocumentCode>()
            .where(
              (code) =>
                  _sameRange(code, selected) &&
                  code.isClosing == selected.isClosing,
            )
            .firstOrNull;
      }
    });
    if (moved && !_selectingFromPanel) _revealCaretLine();
  }

  void _revealCaretLine() {
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || !_scroll.hasClients) return;
      final offset = _selection.isValid ? _selection.start : 0;
      for (final line in _lines) {
        if (offset >= line.start && offset <= line.end) {
          final target = _rowKeys[line.start]?.currentContext
              ?.findRenderObject();
          if (target != null) {
            _scroll.position.ensureVisible(target, alignment: 0.3);
          }
          break;
        }
      }
    });
  }

  bool _sameRange(RetroDocumentCode a, RetroDocumentCode b) =>
      a.attribute == b.attribute &&
      a.value == b.value &&
      a.start == b.start &&
      a.end == b.end;

  void _withoutRequestingEditorFocus(VoidCallback action) {
    final controller = widget.controller;
    final previous = controller.skipRequestKeyboard;
    controller.skipRequestKeyboard = true;
    try {
      action();
    } finally {
      controller.skipRequestKeyboard = previous;
    }
  }

  void _selectCode(RetroDocumentCode code) {
    final lastOffset = widget.controller.document.length - 1;
    final selection = TextSelection(
      baseOffset: code.start.clamp(0, lastOffset),
      extentOffset: code.end.clamp(0, lastOffset),
    );
    setState(() {
      _selectedCode = code;
      _removedCode = null;
    });
    _selectingFromPanel = true;
    try {
      _withoutRequestingEditorFocus(
        () => widget.controller.updateSelection(selection, ChangeSource.local),
      );
    } finally {
      _selectingFromPanel = false;
    }
    widget.onRevealSelection?.call(selection);
    // Quill kan tijdens de volgende opbouw schrijven opnieuw de focus geven.
    // Delete hoort bij de gekozen code zodra de selectie in beeld staat.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final selected = _selectedCode;
      if (mounted &&
          !_focus.hasFocus &&
          selected != null &&
          _sameRange(selected, code)) {
        _focus.requestFocus();
      }
    });
  }

  void _removeSelectedCode() {
    final code = _selectedCode;
    if (code == null || !code.isRemovable) return;
    var removed = false;
    _withoutRequestingEditorFocus(() {
      removed = removeRetroDocumentCode(
        widget.controller,
        code,
        beforeRemoval: widget.onDiscreteVisualEdit,
      );
    });
    if (!removed) return;
    _focus.requestFocus();
    setState(() {
      _selectedCode = null;
      _removedCode = code;
    });
    widget.onFormatRemoved?.call();
  }

  void _undo() {
    _withoutRequestingEditorFocus(() => widget.onUndo?.call());
    setState(() {
      _selectedCode = null;
      _removedCode = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.delete, includeRepeats: false):
            _removeSelectedCode,
      },
      child: Focus(
        focusNode: _focus,
        child: Material(
          color: theme.surface,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: theme.border)),
            ),
            child: LayoutBuilder(builder: _buildContents),
          ),
        ),
      ),
    );
  }

  Widget _buildContents(BuildContext context, BoxConstraints constraints) {
    final style = widget.theme.markdownStyle;
    final actions = _buildActions(context);
    final status = _buildStatus(context);
    final lines = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in _lines)
            Text.rich(
              TextSpan(
                children: [
                  for (final part in line.parts)
                    _buildPart(context, part, style),
                ],
              ),
              key: _rowKeys[line.start],
              style: style,
            ),
        ],
      ),
    );
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final minimum = (constraints.maxWidth < 460 ? 170 : 140) * scale;
    if (constraints.maxHeight < minimum) {
      return _scrollable(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [actions, lines, status],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        actions,
        Expanded(child: _scrollable(lines)),
        status,
      ],
    );
  }

  Widget _scrollable(Widget child) => Scrollbar(
    controller: _scroll,
    child: SingleChildScrollView(controller: _scroll, child: child),
  );

  Widget _buildStatus(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Semantics(
        liveRegion: true,
        child: Text(
          switch ((_selectedCode, _removedCode)) {
            (final code?, _) =>
              '${l10n.d('Geselecteerde opmaak')} · ${_codeName(l10n, code)}',
            (_, final code?) =>
              '${l10n.d('Opmaak verwijderd')} · ${_codeName(l10n, code)}',
            _ => l10n.d('Kies een opmaakcode'),
          },
          style: widget.theme.markdownStyle.copyWith(color: widget.theme.hint),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    final l10n = context.l10n;
    final theme = widget.theme;
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: theme.text,
      disabledForegroundColor: theme.hint,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            l10n.d('Onderwaterscherm'),
            style: TextStyle(color: theme.text, fontWeight: FontWeight.w600),
          ),
          TextButton(
            style: buttonStyle,
            onPressed: _selectedCode?.isRemovable == true
                ? _removeSelectedCode
                : null,
            child: Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.d('Opmaak verwijderen')),
                _RetroKeycap(label: l10n.d('Del'), color: theme.border),
              ],
            ),
          ),
          TextButton(
            style: buttonStyle,
            onPressed: widget.onUndo == null ? null : _undo,
            child: Text(l10n.d('Ongedaan maken')),
          ),
        ],
      ),
    );
  }

  InlineSpan _buildPart(
    BuildContext context,
    RetroDocumentCodePart part,
    TextStyle style,
  ) {
    final code = part.code;
    if (code == null) return TextSpan(text: part.text);
    final l10n = context.l10n;
    final theme = widget.theme;
    if (code.attribute == 'paragraph-break') {
      return TextSpan(
        text: code.label,
        semanticsLabel: l10n.d('Alineaeinde'),
        style: TextStyle(color: theme.hint),
      );
    }
    final name = _codeName(l10n, code);
    final label = code.isClosing ? '[/$name]' : '[$name]';
    final selected = _selectedCode;
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: _RetroCodeToken(
        key: ValueKey((code.attribute, code.start, code.end, code.isClosing)),
        label: label,
        style: style,
        text: theme.accent,
        invertedText: theme.surface,
        selected: selected != null && _sameRange(code, selected),
        onPressed: () => _selectCode(code),
      ),
    );
  }

  String _codeName(AppLocalizations l10n, RetroDocumentCode code) =>
      switch (code.attribute) {
        'bold' => l10n.d('Vet'),
        'italic' => l10n.d('Cursief'),
        'underline' => l10n.d('Onderstrepen'),
        'strike' => l10n.d('Doorhalen'),
        'header' => '${l10n.d('Kop')} ${code.value}',
        'code' => l10n.d('Code'),
        'code-block' => l10n.d('Codeblok'),
        'blockquote' => l10n.d('Citaat'),
        'list' => switch (code.value) {
          'ordered' => l10n.d('Genummerde lijst'),
          'checked' || 'unchecked' => l10n.d('Taaklijst'),
          _ => l10n.d('Opsomming'),
        },
        'link' => l10n.d('Link'),
        'indent' => '${l10n.d('Inspringing')} ${code.value}',
        'embed' => switch (code.value) {
          'divider' => '─',
          'x-embed-spacer' => l10n.d('Extra ruimte'),
          'x-embed-list-block' => l10n.d('Opsomming'),
          'x-embed-image' || 'image' => l10n.d('Afbeelding'),
          'x-embed-table' || 'x-embed-ocideck-table' => l10n.d('Tabel'),
          'x-embed-footnote-ref' ||
          'x-embed-footnote-def' => l10n.d('Voetnoot'),
          'x-embed-source-fragment' => l10n.d('Bron'),
          _ => l10n.d('Object'),
        },
        _ =>
          code.label
              .replaceFirst(RegExp(r'^\[/?'), '')
              .replaceFirst(RegExp(r'\]$'), ''),
      };
}

class _RetroCodeToken extends StatefulWidget {
  const _RetroCodeToken({
    super.key,
    required this.label,
    required this.style,
    required this.text,
    required this.invertedText,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final TextStyle style;
  final Color text;
  final Color invertedText;
  final bool selected;
  final VoidCallback onPressed;

  @override
  State<_RetroCodeToken> createState() => _RetroCodeTokenState();
}

class _RetroCodeTokenState extends State<_RetroCodeToken> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.selected,
    child: InkWell(
      focusNode: _focus,
      onTap: () {
        _focus.requestFocus();
        widget.onPressed();
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: widget.selected ? widget.text : Colors.transparent,
          borderRadius: BorderRadius.circular(2),
        ),
        child: Text(
          widget.label,
          style: widget.style.copyWith(
            color: widget.selected ? widget.invertedText : widget.text,
          ),
        ),
      ),
    ),
  );
}

class _RetroKeycap extends StatelessWidget {
  const _RetroKeycap({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: color),
      borderRadius: BorderRadius.circular(3),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontFamilyFallback: ['Menlo', 'Consolas', 'Courier New'],
          fontSize: 11,
        ),
      ),
    ),
  );
}
