import 'dart:math' as math;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';

/// One marker in the retro editor's view of the Quill document. A pair of
/// inline markers has the same selection range and removes the same attribute.
class RetroDocumentCode {
  const RetroDocumentCode._({
    required this.attribute,
    required this.value,
    required this.label,
    required this.start,
    required this.end,
    required this._snapshot,
    this.isClosing = false,
    this.isBlock = false,
  });

  final String attribute;
  final Object? value;
  final String label;
  final int start;
  final int end;
  final bool isClosing;
  final bool isBlock;
  final _LineSnapshot _snapshot;

  bool get isRemovable =>
      attribute != 'embed' && attribute != 'paragraph-break';
}

class RetroDocumentCodePart {
  const RetroDocumentCodePart._(this.text, this.offset, [this.code]);

  final String text;
  final int offset;
  final RetroDocumentCode? code;
}

class RetroDocumentCodeLine {
  const RetroDocumentCodeLine._(this.start, this.end, this.parts);

  final int start;
  final int end;
  final List<RetroDocumentCodePart> parts;
}

/// Reads the nearby lines in document order. All offsets are Quill offsets
/// in UTF-16 code units, with one offset per embed and newline.
List<RetroDocumentCodeLine> retroDocumentCodeLines(
  QuillController controller, {
  required int caretOffset,
  int contextLines = 12,
}) {
  if (contextLines < 1) return const [];
  final document = controller.document;
  final caret = caretOffset.clamp(0, document.length - 1);
  final atCaret = document.queryChild(caret).node as Line;
  // Start roughly halfway into the context, then backfill near the last line.
  final window = <Line>[atCaret];
  var first = atCaret;
  final before = <Line>[];
  while (before.length < contextLines ~/ 2) {
    final previous = _previousLine(first);
    if (previous == null) break;
    before.add(previous);
    first = previous;
  }
  var next = atCaret.nextLine;
  while (before.length + window.length < contextLines && next != null) {
    window.add(next);
    next = next.nextLine;
  }
  while (before.length + window.length < contextLines) {
    final previous = _previousLine(first);
    if (previous == null) break;
    before.add(previous);
    first = previous;
  }
  return [
    for (final line in [...before.reversed, ...window])
      _readLine(_LineSnapshot(document, line)),
  ];
}

Line? _previousLine(Line line) {
  final previous = line.previous;
  if (previous is Line) return previous;
  if (previous is Block) return previous.last as Line;
  final container = line.parent;
  if (container is! Block) return null;
  return switch (container.previous) {
    final Line sibling => sibling,
    final Block sibling => sibling.last as Line,
    _ => null,
  };
}

class _LineSnapshot {
  _LineSnapshot(this.document, Line line)
    : start = line.documentOffset,
      end = line.documentOffset + line.length - 1,
      delta = line.toDelta();

  final Document document;
  final int start;
  final int end;
  final Delta delta;
}

// The Markdown bridge stores the fence language alongside the Quill block style.
const _codeBlockLanguage = 'x-md-codeblock-lang';

const _inlineLabels = {
  'bold': 'B',
  'italic': 'I',
  'underline': 'U',
  'strike': 'Strike',
  'code': 'Code',
  'link': 'Link',
};

String? _blockLabel(String key, Object? value) => switch (key) {
  'header' => 'H$value',
  'list' => switch (value) {
    'ordered' => '1.',
    'checked' => 'X',
    'unchecked' => ' ',
    _ => '•',
  },
  'indent' => 'Indent $value',
  'blockquote' => 'Quote',
  'code-block' => 'Code block',
  _ => null,
};

String _embedLabel(String type) => switch (type) {
  'divider' => '─',
  'x-embed-spacer' => 'Spacer',
  'x-embed-list-block' => 'List',
  'x-embed-image' || 'image' => 'Image',
  'x-embed-table' || 'x-embed-ocideck-table' => 'Table',
  'x-embed-footnote-ref' || 'x-embed-footnote-def' => 'Footnote',
  'x-embed-source-fragment' => 'Source',
  _ => 'Object',
};

RetroDocumentCodeLine _readLine(_LineSnapshot line) {
  final operations = line.delta.toList();
  final parts = <RetroDocumentCodePart?>[];
  final blockAttributes = operations.last.attributes ?? const {};
  for (final MapEntry(:key, :value) in blockAttributes.entries) {
    final label = _blockLabel(key, value);
    if (label == null || value == null) continue;
    final code = RetroDocumentCode._(
      attribute: key,
      value: value,
      label: '[$label]',
      start: line.start,
      end: line.end,
      snapshot: line,
      isBlock: true,
    );
    parts.add(RetroDocumentCodePart._(code.label, line.start, code));
  }
  final open = <String, ({Object? value, int offset, int partIndex})>{};
  void updateInlineCodes(int offset, Map<String, Object?> attributes) {
    for (final key in open.keys.toList().reversed) {
      final active = open[key]!;
      if (attributes[key] == active.value) continue;
      open.remove(key);
      final name = _inlineLabels[key]!;
      final opening = RetroDocumentCode._(
        attribute: key,
        value: active.value,
        label: '[$name]',
        start: active.offset,
        end: offset,
        snapshot: line,
      );
      final closing = RetroDocumentCode._(
        attribute: key,
        value: active.value,
        label: '[/$name]',
        start: active.offset,
        end: offset,
        snapshot: line,
        isClosing: true,
      );
      parts[active.partIndex] = RetroDocumentCodePart._(
        opening.label,
        active.offset,
        opening,
      );
      parts.add(RetroDocumentCodePart._(closing.label, offset, closing));
    }
    for (final key in _inlineLabels.keys) {
      final value = attributes[key];
      if (value == null || open.containsKey(key)) continue;
      open[key] = (value: value, offset: offset, partIndex: parts.length);
      parts.add(null);
    }
  }

  var offset = line.start;
  for (final op in operations) {
    if (offset >= line.end) break;
    final length = math.min(op.length!, line.end - offset);
    updateInlineCodes(offset, op.attributes ?? const {});
    final data = op.data;
    if (data is String) {
      parts.add(RetroDocumentCodePart._(data.substring(0, length), offset));
    } else if (data is Map && data.isNotEmpty) {
      final type = data.keys.first.toString();
      final code = RetroDocumentCode._(
        attribute: 'embed',
        value: type,
        label: '[${_embedLabel(type)}]',
        start: offset,
        end: offset + length,
        snapshot: line,
      );
      parts.add(RetroDocumentCodePart._(code.label, offset, code));
    }
    offset += length;
  }
  updateInlineCodes(line.end, const {});
  final paragraphBreak = RetroDocumentCode._(
    attribute: 'paragraph-break',
    value: null,
    label: '[¶]',
    start: line.end,
    end: line.end,
    snapshot: line,
  );
  parts.add(
    RetroDocumentCodePart._(paragraphBreak.label, line.end, paragraphBreak),
  );
  return RetroDocumentCodeLine._(
    line.start,
    line.end,
    List.unmodifiable(parts.cast<RetroDocumentCodePart>()),
  );
}

/// Removes formatting in one Quill change. Text, embeds, line endings and the
/// current selection remain part of the original document.
bool removeRetroDocumentCode(
  QuillController controller,
  RetroDocumentCode code, {
  void Function()? beforeRemoval,
}) {
  final snapshot = code._snapshot;
  final document = controller.document;
  if (controller.readOnly ||
      !code.isRemovable ||
      !identical(document, snapshot.document) ||
      snapshot.end >= document.length) {
    return false;
  }
  final line = document.queryChild(snapshot.start).node as Line;
  if (line.documentOffset != snapshot.start ||
      line.toDelta() != snapshot.delta) {
    return false;
  }

  final start = code.isBlock ? snapshot.end : code.start;
  final length = code.isBlock ? 1 : code.end - code.start;
  final attributes = <String, Object?>{code.attribute: null};
  final lineAttributes = snapshot.delta.last.attributes;
  if (code.attribute == Attribute.list.key &&
      lineAttributes?.containsKey(Attribute.indent.key) == true) {
    // Markdown only writes indent as part of a list item.
    attributes[Attribute.indent.key] = null;
  }
  if (code.attribute == Attribute.codeBlock.key &&
      lineAttributes?.containsKey(_codeBlockLanguage) == true) {
    attributes[_codeBlockLanguage] = null;
  }
  beforeRemoval?.call();
  // A formatting command is a separate undo step from nearby typing.
  document.history.lastRecorded = 0;
  controller.compose(
    Delta()
      ..retain(start)
      ..retain(length, attributes),
    controller.selection,
    ChangeSource.local,
  );
  document.history.lastRecorded = 0;
  return true;
}
