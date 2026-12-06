import 'package:xml/xml.dart';

import '../../../../models/positioned_slide.dart';
import '../../models/source_image.dart';
import '../../models/source_slide.dart';
import 'pptx_context.dart';

/// Keeps flat PowerPoint compositions in their original coordinates. Slides
/// with native tables, charts or other specialist objects use their dedicated
/// import path instead.
SourcePositionedSlide? readPositionedSlide(
  XmlElement tree,
  ({int width, int height}) size,
  Map<XmlElement, SourceImage> pictures,
  XmlElement? backgroundProperties,
  Iterable<SourceImage> inheritedPictures,
) {
  final objects = tree.children.whereType<XmlElement>().toList();
  if (objects.length > PositionedSlide.maxFrames ||
      objects.any(
        (object) => !const {
          'nvGrpSpPr',
          'grpSpPr',
          'sp',
          'pic',
          'cxnSp',
        }.contains(object.name.local),
      )) {
    return null;
  }

  final frames = <SlideFrame>[];
  final blocks = <String>[];
  final images = <int, SourceImage>{};
  var hasText = false;
  var hasDecor = false;
  final losses = <PositionedFormattingLoss>{};
  for (final image in inheritedPictures) {
    final position = image.placement;
    if (position == null) {
      losses.add(PositionedFormattingLoss.position);
      continue;
    }
    _appendPicture(image, position, frames, blocks, images);
  }
  for (final object in objects) {
    final spPr = childLocal(object, 'spPr');
    final transform = spPr == null ? null : childLocal(spPr, 'xfrm');
    if (spPr == null || transform == null) {
      // Unpositioned placeholders belong to the semantic importer, which can
      // resolve their inherited geometry. Never hide them behind a layout.
      if (descendantsLocal(object, 't').any((t) => t.innerText.isNotEmpty)) {
        return null;
      }
      continue;
    }
    final off = childLocal(transform, 'off');
    final ext = childLocal(transform, 'ext');
    if (off == null || ext == null) return null;
    final x = _num(off, 'x') / size.width;
    final y = _num(off, 'y') / size.height;
    final w = _num(ext, 'cx') / size.width;
    final h = _num(ext, 'cy') / size.height;
    if ([x, y, w, h].any((n) => n.abs() > 8) || w < 0 || h < 0) {
      return null;
    }

    if (_num(transform, 'rot') != 0) {
      losses.add(PositionedFormattingLoss.position);
    }
    if (object.name.local == 'pic') {
      final image = pictures[object];
      if (image == null) {
        losses.add(PositionedFormattingLoss.image);
        continue;
      }
      _appendPicture(
        image,
        SourceImagePlacement(left: x, top: y, width: w, height: h),
        frames,
        blocks,
        images,
      );
      continue;
    }

    final geom =
        childLocal(spPr, 'prstGeom')?.getAttribute('prst') ??
        (object.name.local == 'cxnSp' ? 'line' : 'rect');
    final textBody = childLocal(object, 'txBody');
    final text = textBody == null
        ? null
        : _readText(textBody, size.width, losses);
    final fill = _color(childLocal(spPr, 'solidFill'));
    final line = childLocal(spPr, 'ln');
    final stroke = line == null ? null : _color(childLocal(line, 'solidFill'));
    final strokeWidth = line == null
        ? 0.0
        : _num(line, 'w', 12700) / size.width;
    final styled = fill != null || stroke != null;
    final supportedShape = geom == 'line' || geom == 'rect';
    _recordShapeLosses(spPr, supportedShape, text != null, losses);
    if (text == null && !styled) continue;
    if (text == null && !supportedShape) continue;
    if (text != null && (w <= 0 || h <= 0)) return null;
    final bodyPr = textBody == null ? null : childLocal(textBody, 'bodyPr');
    hasText |= text != null;
    hasDecor |= styled;
    frames.add(
      SlideFrame(
        kind: text != null
            ? SlideFrameKind.text
            : geom == 'line'
            ? SlideFrameKind.line
            : SlideFrameKind.rectangle,
        x: x,
        y: y,
        width: w,
        height: h,
        block: text == null ? null : blocks.length,
        fill: fill,
        stroke: stroke,
        strokeWidth: strokeWidth,
        insetLeft: _inset(bodyPr, 'lIns', 91440, size.width),
        insetTop: _inset(bodyPr, 'tIns', 45720, size.height),
        insetRight: _inset(bodyPr, 'rIns', 91440, size.width),
        insetBottom: _inset(bodyPr, 'bIns', 45720, size.height),
        verticalAlign: bodyPr?.getAttribute('anchor') ?? 'top',
        flip:
            (transform.getAttribute('flipH') == '1') !=
            (transform.getAttribute('flipV') == '1'),
        paragraphs: text?.paragraphs ?? const [],
      ),
    );
    if (text != null) blocks.add(text.markdown);
  }

  if (!_useSourceLayout(frames, hasText: hasText, hasDecor: hasDecor)) {
    return null;
  }

  return SourcePositionedSlide(
    layout: PositionedSlide(
      frames: frames,
      blocks: blocks,
      aspect: (size.width / size.height).clamp(.15, 8).toDouble(),
      background: backgroundProperties == null
          ? null
          : _color(childLocal(backgroundProperties, 'solidFill')),
    ),
    images: images,
    formattingLosses: losses,
  );
}

void _recordShapeLosses(
  XmlElement properties,
  bool supportedShape,
  bool hasText,
  Set<PositionedFormattingLoss> losses,
) {
  if (!supportedShape || childLocal(properties, 'custGeom') != null) {
    losses.add(
      hasText
          ? PositionedFormattingLoss.position
          : PositionedFormattingLoss.shape,
    );
  }
  if (childLocal(properties, 'gradFill') != null ||
      childLocal(properties, 'pattFill') != null ||
      childLocal(
            properties,
            'effectLst',
          )?.children.whereType<XmlElement>().isNotEmpty ==
          true) {
    losses.add(PositionedFormattingLoss.style);
  }
}

void _appendPicture(
  SourceImage image,
  SourceImagePlacement position,
  List<SlideFrame> frames,
  List<String> blocks,
  Map<int, SourceImage> images,
) {
  images[blocks.length] = image;
  frames.add(
    SlideFrame(
      kind: SlideFrameKind.image,
      x: position.left,
      y: position.top,
      width: position.width,
      height: position.height,
      block: blocks.length,
    ),
  );
  blocks.add('');
}

bool _useSourceLayout(
  List<SlideFrame> frames, {
  required bool hasText,
  required bool hasDecor,
}) {
  if (frames.length > PositionedSlide.maxFrames) return false;
  final largePicture = frames.any(
    (frame) =>
        frame.kind == SlideFrameKind.image &&
        frame.width >= .85 &&
        frame.height >= .85,
  );
  final styledText = frames
      .where(
        (frame) => frame.paragraphs.any(
          (paragraph) => paragraph.runs.any(
            (run) => run.font != null || run.color != null,
          ),
        ),
      )
      .length;
  return (hasText || largePicture) &&
      (hasDecor || largePicture || styledText >= 3);
}

double _num(XmlElement element, String attribute, [double fallback = 0]) {
  final value = double.tryParse(element.getAttribute(attribute) ?? '');
  return value == null || !value.isFinite ? fallback : value;
}

double _inset(XmlElement? body, String name, double fallback, int scale) =>
    (body == null ? fallback : _num(body, name, fallback)) / scale;

int? _color(XmlElement? fill) {
  if (fill == null) return null;
  final rgb = childLocal(fill, 'srgbClr');
  final value = rgb?.getAttribute('val');
  if (value == null || !RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(value)) {
    return null;
  }
  final alpha = childLocal(rgb!, 'alpha');
  final opacity = alpha == null
      ? 255
      : (_num(alpha, 'val', 100000) * 255 / 100000).round().clamp(0, 255);
  return opacity << 24 | int.parse(value, radix: 16);
}

({String markdown, List<SlideFrameParagraph> paragraphs})? _readText(
  XmlElement body,
  int slideWidth,
  Set<PositionedFormattingLoss> losses,
) {
  final numbering = <int, ({String scheme, int count})>{};
  final textBlocks = <String>[];
  final paragraphs = <SlideFrameParagraph>[];
  for (final p in childrenLocal(body, 'p')) {
    final pPr = childLocal(p, 'pPr');
    final defaults = pPr == null ? null : childLocal(pPr, 'defRPr');
    final level = (int.tryParse(pPr?.getAttribute('lvl') ?? '') ?? 0).clamp(
      0,
      8,
    );
    final bullet = _listMarker(pPr, level, numbering, losses);
    final margin = pPr == null
        ? 0.0
        : _num(pPr, 'marL', level * 228600) / slideWidth;
    var firstLine = true;
    final text = StringBuffer();
    var runs = <SlideFrameRun>[];
    void flushLine() {
      textBlocks.add(PositionedSlide.markdownLine(text.toString()));
      paragraphs.add(
        SlideFrameParagraph(
          alignment: pPr?.getAttribute('algn') ?? 'l',
          before: _spacing(pPr, 'spcBef', slideWidth),
          after: _spacing(pPr, 'spcAft', slideWidth),
          left:
              margin +
              (firstLine && bullet != null && pPr != null
                  ? _num(pPr, 'indent') / slideWidth
                  : 0),
          runs: runs,
        ),
      );
      text.clear();
      runs = [];
      firstLine = false;
    }

    if (bullet != null) {
      final first = descendantsLocal(p, 't').firstOrNull?.innerText.trimLeft();
      final sourceMarker = pPr == null ? null : childLocal(pPr, 'buChar');
      final included = sourceMarker != null
          ? first?.startsWith(bullet) == true
          : first == bullet || first?.startsWith('$bullet ') == true;
      if (!included) {
        final marker = '$bullet ';
        text.write(marker);
        runs.add(_run(null, defaults, marker.length, slideWidth));
      }
    }
    for (final child in p.children.whereType<XmlElement>()) {
      if (child.name.local == 'br') {
        flushLine();
        continue;
      }
      final segment = childLocal(child, 't')?.innerText;
      if (segment == null || segment.isEmpty) continue;
      text.write(segment);
      runs.add(
        _run(childLocal(child, 'rPr'), defaults, segment.length, slideWidth),
      );
    }
    flushLine();
  }
  if (textBlocks.every((line) => line == '&#160;')) return null;
  // Markdown hard breaks retain both literal line breaks and paragraph breaks.
  return (markdown: textBlocks.join('  \n'), paragraphs: paragraphs);
}

String? _listMarker(
  XmlElement? properties,
  int level,
  Map<int, ({String scheme, int count})> numbering,
  Set<PositionedFormattingLoss> losses,
) {
  numbering.removeWhere((key, _) => key > level);
  final auto = properties == null ? null : childLocal(properties, 'buAutoNum');
  if (auto == null) {
    numbering.remove(level);
    return properties == null
        ? null
        : childLocal(properties, 'buChar')?.getAttribute('char');
  }
  final scheme = auto.getAttribute('type') ?? 'arabicPeriod';
  final previous = numbering[level];
  final start = int.tryParse(auto.getAttribute('startAt') ?? '');
  final count =
      (start ?? (previous?.scheme == scheme ? previous!.count + 1 : 1)).clamp(
        1,
        32767,
      );
  numbering[level] = (scheme: scheme, count: count);
  final label = switch (scheme) {
    'arabicPlain' ||
    'arabicPeriod' ||
    'arabicParenR' ||
    'arabicParenBoth' => '$count',
    'alphaLcPeriod' ||
    'alphaLcParenR' ||
    'alphaLcParenBoth' => _alphaNumber(count).toLowerCase(),
    'alphaUcPeriod' ||
    'alphaUcParenR' ||
    'alphaUcParenBoth' => _alphaNumber(count),
    'romanLcPeriod' ||
    'romanLcParenR' ||
    'romanLcParenBoth' => _romanNumber(count).toLowerCase(),
    'romanUcPeriod' ||
    'romanUcParenR' ||
    'romanUcParenBoth' => _romanNumber(count),
    _ => null,
  };
  if (label == null) {
    losses.add(PositionedFormattingLoss.numbering);
    return '$count.';
  }
  if (scheme.endsWith('ParenBoth')) return '($label)';
  if (scheme.endsWith('ParenR')) return '$label)';
  return scheme.endsWith('Period') ? '$label.' : label;
}

String _alphaNumber(int value) {
  final letters = <int>[];
  for (var n = value; n > 0; n = (n - 1) ~/ 26) {
    letters.add(65 + (n - 1) % 26);
  }
  return String.fromCharCodes(letters.reversed);
}

String _romanNumber(int value) {
  final label = StringBuffer();
  var remaining = value;
  const symbols = {
    1000: 'M',
    900: 'CM',
    500: 'D',
    400: 'CD',
    100: 'C',
    90: 'XC',
    50: 'L',
    40: 'XL',
    10: 'X',
    9: 'IX',
    5: 'V',
    4: 'IV',
    1: 'I',
  };
  for (final entry in symbols.entries) {
    label.write(entry.value * (remaining ~/ entry.key));
    remaining %= entry.key;
  }
  return label.toString();
}

SlideFrameRun _run(
  XmlElement? properties,
  XmlElement? defaults,
  int length,
  int width,
) {
  String? attribute(String name) =>
      properties?.getAttribute(name) ?? defaults?.getAttribute(name);
  XmlElement? element(String name) =>
      (properties == null ? null : childLocal(properties, name)) ??
      (defaults == null ? null : childLocal(defaults, name));
  final font = element('latin')?.getAttribute('typeface');
  final size = int.tryParse(attribute('sz') ?? '') ?? 1800;
  return SlideFrameRun(
    length: length,
    size: (size * 127 / width).clamp(.001, .35).toDouble(),
    font: font?.startsWith('+') == true ? null : font,
    color: _color(element('solidFill')),
    bold: attribute('b') == '1',
    italic: attribute('i') == '1',
  );
}

double _spacing(XmlElement? properties, String name, int width) {
  final spacing = properties == null ? null : childLocal(properties, name);
  final points = spacing == null ? null : childLocal(spacing, 'spcPts');
  return points == null ? 0 : _num(points, 'val') * 127 / width;
}
