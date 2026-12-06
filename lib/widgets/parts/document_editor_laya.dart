part of '../document_editor_screen.dart';

Future<void> _reviewDocumentWithLaya(_DocumentEditorScreenState owner) {
  final quill = owner._viewMode.usesQuill
      ? owner._visualEditorKey.currentState?.widget.controller
      : null;
  String? visualSelection;
  if (quill != null &&
      _isReviewSelection(quill.selection, quill.document.length)) {
    final selected = quill.document.toDelta().slice(
      quill.selection.start,
      quill.selection.end,
    );
    visualSelection = selected.operations
        .map((operation) => operation.data is String ? operation.data : ' ')
        .join();
  }

  owner.ref.read(documentProvider.notifier).flushPendingVisualEdit();
  final source = owner._controller.text;
  final projection = owner._searchIndex.projection;
  final selection = owner._controller.selection;
  final text =
      visualSelection ??
      (owner._viewMode == _DocViewMode.source &&
              _isReviewSelection(selection, source.length)
          ? projection.text.substring(
              projection.visibleOffsetOf(selection.start),
              projection.visibleOffsetOf(selection.end),
            )
          : projection.text);
  final l10n = owner.context.l10n;
  return showLayaReviewDialog(
    owner.context,
    text: text.trim(),
    parts: buildLayaDocumentParts(
      source,
      projection,
      documentLabel: l10n.d('Document'),
      introductionLabel: l10n.d('Inleiding'),
      sectionLabel: l10n.d('Sectie'),
    ),
  );
}

bool _isReviewSelection(TextSelection selection, int textLength) =>
    selection.isValid && !selection.isCollapsed && selection.end <= textLength;
