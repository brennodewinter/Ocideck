part of 'markdown_editor.dart';

extension _NotesDocumentPresentation on _MarkdownNotesEditorState {
  Widget _buildDocumentLayout() {
    final quill = _quillController;
    final retro = widget.retroDocument && quill != null;
    final theme = retro
        ? _retroPalette.toEditorTheme(widget.editorTheme)
        : widget.editorTheme;
    final toolbar = _buildToolbar(bordered: false, theme: theme);
    final child = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.border)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (retro)
                RetroDocumentToolbar(
                  palette: _retroPalette,
                  onPaletteChanged: _selectRetroPalette,
                  codesVisible: _retroCodesVisible,
                  onToggleCodes: _toggleRetroCodes,
                )
              else if (widget.showModeToggle) ...[
                Align(
                  alignment: Alignment.centerRight,
                  child: _buildModeToggle(),
                ),
                if (toolbar != null) const SizedBox(height: 8),
              ],
              ?toolbar,
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: NotesDocumentPage(
            theme: theme,
            maxWidth: widget.documentMaxWidth,
            child: quill != null
                ? _buildVisualField(theme: theme)
                : _buildMarkdownField(),
          ),
        ),
        if (retro && _retroCodesVisible)
          Expanded(
            child: RetroDocumentCodePanel(
              controller: quill,
              theme: theme,
              onDiscreteVisualEdit: _beginRetroFormatEdit,
              onFormatRemoved: _flushPendingVisualEdit,
              onUndo: widget.onRetroUndo,
              onRevealSelection: _revealRetroSelection,
            ),
          ),
      ],
    );
    return CallbackShortcuts(
      bindings: {
        if (retro)
          const SingleActivator(
            LogicalKeyboardKey.f3,
            alt: true,
            includeRepeats: false,
          ): _toggleRetroCodes,
      },
      child: RetroDocumentDisplay(
        palette: retro ? _retroPalette : null,
        child: ColoredBox(
          color: retro ? theme.surface : Colors.transparent,
          child: child,
        ),
      ),
    );
  }

  void _beginRetroFormatEdit() {
    // Rond normaal typen af voordat een codewijziging haar eigen undo-stap krijgt.
    _flushPendingVisualEdit();
    widget.onDiscreteVisualEdit?.call();
  }

  void _revealRetroSelection(TextSelection selection) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.retroDocument) return;
      final editor = widget.editorKey?.currentState;
      final scroll = _scrollController;
      if (editor == null || scroll == null || !scroll.hasClients) return;
      final render = editor.renderEditor;
      final offset = selection.start.clamp(0, render.document.length - 1);
      final rect = render.getLocalRectForCaret(TextPosition(offset: offset));
      final position = scroll.position;
      if (rect.top >= position.pixels &&
          rect.bottom <= position.pixels + position.viewportDimension) {
        return;
      }
      scroll.jumpTo(
        (rect.center.dy - position.viewportDimension / 2).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    });
  }
}
