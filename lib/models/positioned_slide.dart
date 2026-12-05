import 'dart:convert';

import '../utils/markdown_paste_cleanup.dart';

enum SlideFrameKind { rectangle, line, text, image }

/// Geometry is relative to the original page. Text and asset paths remain
/// editable Markdown, outside the layout metadata.
class PositionedSlide {
  const PositionedSlide({
    required this.frames,
    required this.blocks,
    this.background,
    this.aspect = 16 / 9,
  });

  final List<SlideFrame> frames;
  final List<String> blocks;
  final int? background;
  final double aspect;

  static const _prefix = '<!-- ocideck_frames: ';
  static const _separator = '\n\n<!-- ocideck_frame -->\n\n';
  static const maxFrames = 256;

  static bool isLayoutComment(String content) =>
      content == 'ocideck_frame' || content.startsWith('ocideck_frames: ');

  String toMarkdown() {
    final metadata = base64.encode(
      utf8.encode(
        jsonEncode({
          'frames': frames,
          'background': ?background,
          'aspect': aspect,
        }),
      ),
    );
    final body = blocks.isEmpty ? ['&#160;'] : blocks;
    return '$_prefix$metadata -->\n\n${body.join(_separator)}';
  }

  static PositionedSlide? parse(String markdown) {
    final source = markdown.trimLeft();
    if (!source.startsWith(_prefix)) return null;
    final end = source.indexOf(' -->\n', _prefix.length);
    if (end < 0 || end > 256 * 1024) return null;
    try {
      final decoded = jsonDecode(
        utf8.decode(base64.decode(source.substring(_prefix.length, end))),
      );
      if (decoded is! Map ||
          decoded['frames'] is! List ||
          (decoded['frames'] as List).isEmpty ||
          (decoded['frames'] as List).length > maxFrames) {
        return null;
      }
      final blocks = source
          .substring(end + ' -->\n'.length)
          .trim()
          .split(_separator);
      final frames = [
        for (final item in decoded['frames'] as List)
          SlideFrame.fromJson((item as Map).cast<String, Object?>()),
      ];
      if (frames.any((frame) {
        final block = frame.block;
        return block != null && (block < 0 || block >= blocks.length);
      })) {
        return null;
      }
      return PositionedSlide(
        frames: frames,
        blocks: blocks,
        background: decoded['background'] as int?,
        aspect: _boundedMeasure(
          decoded['aspect'] ?? 16 / 9,
        ).clamp(.15, 8).toDouble(),
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  /// Undo the importer's escapes for Flutter text. Flutter renders this as text,
  /// never as HTML or a link.
  static String plainText(String block) => unescapeMarkdownEscapes(
    block.replaceFirst(RegExp(r'^# '), ''),
  ).replaceAllMapped(_entity, (m) => _entities[m[0]]!);

  PositionedSlide updateText(int index, String text) {
    final copy = List<String>.of(blocks);
    final heading = copy[index].startsWith('# ');
    final value = text.split('\n').map(markdownLine).join('  \n');
    copy[index] = '${heading ? '# ' : ''}$value';
    return PositionedSlide(
      frames: frames,
      blocks: copy,
      background: background,
      aspect: aspect,
    );
  }

  static String markdownLine(String value) {
    if (value.isEmpty) return '&#160;';
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('[', r'\[')
        .replaceAll('](', r']\(')
        .replaceFirstMapped(RegExp(r'^([#>+*\-])(?=\s)'), (m) => '\\${m[1]}')
        .replaceFirstMapped(
          RegExp(r'^(\d+)([.)])(?=\s)'),
          (m) => '${m[1]}\\${m[2]}',
        );
  }

  static final _entity = RegExp(r'&(amp|lt|gt|#160);');
  static const _entities = {
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&#160;': '\u00a0',
  };
}

class SlideFrame {
  const SlideFrame({
    required this.kind,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.block,
    this.fill,
    this.stroke,
    this.strokeWidth = 0,
    this.insetLeft = 0,
    this.insetTop = 0,
    this.insetRight = 0,
    this.insetBottom = 0,
    this.verticalAlign = 'top',
    this.flip = false,
    this.paragraphs = const [],
  });

  final SlideFrameKind kind;
  final double x;
  final double y;
  final double width;
  final double height;
  final int? block;
  final int? fill;
  final int? stroke;
  final double strokeWidth;
  final double insetLeft;
  final double insetTop;
  final double insetRight;
  final double insetBottom;
  final String verticalAlign;
  final bool flip;
  final List<SlideFrameParagraph> paragraphs;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'rect': [x, y, width, height],
    'block': ?block,
    'fill': ?fill,
    'stroke': ?stroke,
    if (strokeWidth != 0) 'strokeWidth': strokeWidth,
    if ([insetLeft, insetTop, insetRight, insetBottom].any((n) => n != 0))
      'insets': [insetLeft, insetTop, insetRight, insetBottom],
    if (verticalAlign != 'top') 'vertical': verticalAlign,
    if (flip) 'flip': true,
    if (paragraphs.isNotEmpty) 'paragraphs': paragraphs,
  };

  factory SlideFrame.fromJson(Map<String, Object?> json) {
    final rect = (json['rect'] as List).map(_boundedMeasure).toList();
    final insets = (json['insets'] as List? ?? const [0, 0, 0, 0])
        .map(_boundedMeasure)
        .toList();
    if (rect.length != 4 || insets.length != 4 || rect[2] < 0 || rect[3] < 0) {
      throw const FormatException('Invalid slide frame');
    }
    return SlideFrame(
      kind: SlideFrameKind.values.byName(json['kind'] as String),
      x: rect[0],
      y: rect[1],
      width: rect[2],
      height: rect[3],
      block: json['block'] as int?,
      fill: json['fill'] as int?,
      stroke: json['stroke'] as int?,
      strokeWidth: _boundedMeasure(json['strokeWidth'] ?? 0),
      insetLeft: insets[0],
      insetTop: insets[1],
      insetRight: insets[2],
      insetBottom: insets[3],
      verticalAlign: json['vertical'] as String? ?? 'top',
      flip: json['flip'] == true,
      paragraphs: [
        for (final p in json['paragraphs'] as List? ?? const [])
          SlideFrameParagraph.fromJson((p as Map).cast<String, Object?>()),
      ],
    );
  }
}

double _boundedMeasure(Object? value) {
  if (value is! num || !value.isFinite || value.abs() > 8) {
    throw const FormatException('Invalid slide measure');
  }
  return value.toDouble();
}

class SlideFrameParagraph {
  const SlideFrameParagraph({
    this.alignment = 'l',
    this.before = 0,
    this.after = 0,
    this.left = 0,
    this.runs = const [],
  });

  final String alignment;
  final double before;
  final double after;
  final double left;
  final List<SlideFrameRun> runs;

  Map<String, Object?> toJson() => {
    if (alignment != 'l') 'alignment': alignment,
    if (before != 0) 'before': before,
    if (after != 0) 'after': after,
    if (left != 0) 'left': left,
    'runs': runs,
  };

  factory SlideFrameParagraph.fromJson(Map<String, Object?> json) =>
      SlideFrameParagraph(
        alignment: json['alignment'] as String? ?? 'l',
        before: _boundedMeasure(json['before'] ?? 0),
        after: _boundedMeasure(json['after'] ?? 0),
        left: _boundedMeasure(json['left'] ?? 0),
        runs: [
          for (final run in json['runs'] as List)
            SlideFrameRun.fromJson((run as Map).cast<String, Object?>()),
        ],
      );
}

class SlideFrameRun {
  const SlideFrameRun({
    required this.length,
    required this.size,
    this.font,
    this.color,
    this.bold = false,
    this.italic = false,
  });

  final int length;
  final double size;
  final String? font;
  final int? color;
  final bool bold;
  final bool italic;

  Map<String, Object?> toJson() => {
    'length': length,
    'size': size,
    'font': ?font,
    'color': ?color,
    if (bold) 'bold': true,
    if (italic) 'italic': true,
  };

  factory SlideFrameRun.fromJson(Map<String, Object?> json) => SlideFrameRun(
    length: json['length'] as int,
    size: _boundedMeasure(json['size']),
    font: json['font'] as String?,
    color: json['color'] as int?,
    bold: json['bold'] == true,
    italic: json['italic'] == true,
  );
}
