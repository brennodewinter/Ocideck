part of '../document_editor_screen.dart';

Future<void> _reviewDocumentWithLaya(_DocumentEditorScreenState owner) {
  final quill = owner._viewMode.usesQuill
      ? owner._visualEditorKey.currentState?.widget.controller
      : null;
  if (quill != null &&
      _isReviewSelection(quill.selection, quill.document.length)) {
    final selected = quill.document.toDelta().slice(
      quill.selection.start,
      quill.selection.end,
    );
    final text = selected.operations
        .map((operation) => operation.data is String ? operation.data : ' ')
        .join();
    return showLayaReviewDialog(owner.context, text: text.trim());
  }

  owner.ref.read(documentProvider.notifier).flushPendingVisualEdit();
  final projection = owner._searchIndex.projection;
  final selection = owner._controller.selection;
  final text =
      owner._viewMode == _DocViewMode.source &&
          _isReviewSelection(selection, owner._controller.text.length)
      ? projection.text.substring(
          projection.visibleOffsetOf(selection.start),
          projection.visibleOffsetOf(selection.end),
        )
      : projection.text;
  return showLayaReviewDialog(owner.context, text: text.trim());
}

bool _isReviewSelection(TextSelection selection, int textLength) =>
    selection.isValid && !selection.isCollapsed && selection.end <= textLength;
