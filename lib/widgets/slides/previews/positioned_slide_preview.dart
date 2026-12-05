part of '../slide_preview.dart';

Widget _positionedSlidePreview(
  BuildContext context,
  PositionedSlide slide,
  String? projectPath,
  ThemeProfile profile,
) => LayoutBuilder(
  builder: (context, constraints) {
    final width = math.min(
      constraints.maxWidth,
      constraints.maxHeight * slide.aspect,
    );
    final height = width / slide.aspect;
    return Center(
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (slide.background case final background?)
                ColoredBox(color: Color(background)),
              for (final frame in slide.frames)
                Positioned(
                  left: frame.x * width,
                  top: frame.y * height,
                  width: math.max(
                    frame.width * width,
                    frame.strokeWidth * width,
                  ),
                  height: math.max(
                    frame.height * height,
                    frame.strokeWidth * width,
                  ),
                  child: _positionedFrame(
                    context,
                    frame,
                    slide.blocks,
                    width,
                    height,
                    projectPath,
                    profile,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  },
);

Widget _positionedFrame(
  BuildContext context,
  SlideFrame frame,
  List<String> blocks,
  double width,
  double height,
  String? projectPath,
  ThemeProfile profile,
) {
  final block = frame.block == null ? '' : blocks[frame.block!];
  switch (frame.kind) {
    case SlideFrameKind.image:
      final path = inlineImagePaths(block).firstOrNull;
      if (path == null || SlideLinkScope.mediaRedactedOf(context)) {
        return const SizedBox.shrink();
      }
      return _resolvedImage(
        context,
        path,
        projectPath,
        fit: BoxFit.fill,
        applyMarpStyle: false,
      );
    case SlideFrameKind.line:
      final stroke = frame.stroke;
      return stroke == null
          ? const SizedBox.shrink()
          : CustomPaint(
              painter: _PositionedLine(
                Color(stroke),
                frame.strokeWidth * width,
                frame.flip,
              ),
            );
    case SlideFrameKind.rectangle:
    case SlideFrameKind.text:
      final fill = frame.fill;
      final stroke = frame.stroke;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fill == null ? null : Color(fill),
          border: stroke == null
              ? null
              : Border.all(
                  color: Color(stroke),
                  width: frame.strokeWidth * width,
                ),
        ),
        child: frame.kind == SlideFrameKind.text
            ? Padding(
                padding: EdgeInsets.fromLTRB(
                  math.max(0, frame.insetLeft * width),
                  math.max(0, frame.insetTop * height),
                  math.max(0, frame.insetRight * width),
                  math.max(0, frame.insetBottom * height),
                ),
                child: _positionedText(
                  frame,
                  PositionedSlide.plainText(block),
                  width,
                  profile,
                ),
              )
            : null,
      );
  }
}

Widget _positionedText(
  SlideFrame frame,
  String text,
  double width,
  ThemeProfile profile,
) {
  final lines = text.split('\n');
  final alignment = switch (frame.verticalAlign) {
    'ctr' => Alignment.centerLeft,
    'b' => Alignment.bottomLeft,
    _ => Alignment.topLeft,
  };
  return LayoutBuilder(
    builder: (context, constraints) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: SizedBox(
        width: constraints.maxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < lines.length; index++)
              _positionedParagraph(
                lines[index].trimRight(),
                frame.paragraphs.elementAtOrNull(index),
                width,
                profile,
              ),
          ],
        ),
      ),
    ),
  );
}

Widget _positionedParagraph(
  String text,
  SlideFrameParagraph? paragraph,
  double width,
  ThemeProfile profile,
) {
  final runs = paragraph?.runs ?? const [];
  final first = runs.firstOrNull;
  TextStyle styleFor(SlideFrameRun? run) {
    final family = run?.font ?? profile.fontFamily;
    final fallback = profile.preferredFontFamily == family
        ? profile.fontFamily
        : nearestAvailableFont(family);
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: [fallback, 'Arial', 'Roboto'],
      fontSize: ((run?.size ?? .018) * width).clamp(.5, width).toDouble(),
      height: 1.12,
      color: run?.color == null
          ? AppTheme.parseHexColor(profile.textColor)
          : Color(run!.color!),
      fontWeight: run?.bold == true ? FontWeight.bold : FontWeight.normal,
      fontStyle: run?.italic == true ? FontStyle.italic : FontStyle.normal,
    );
  }

  final canApplyRuns =
      runs.every((run) => run.length >= 0) &&
      runs.fold(0, (total, run) => total + run.length) == text.length;
  final spans = <TextSpan>[];
  if (canApplyRuns) {
    var offset = 0;
    for (final run in runs) {
      final end = offset + run.length;
      spans.add(
        TextSpan(text: text.substring(offset, end), style: styleFor(run)),
      );
      offset = end;
    }
  }
  return Padding(
    padding: EdgeInsets.only(
      left: math.max(0, (paragraph?.left ?? 0) * width),
      top: math.max(0, (paragraph?.before ?? 0) * width),
      bottom: math.max(0, (paragraph?.after ?? 0) * width),
    ),
    child: Text.rich(
      TextSpan(
        text: canApplyRuns ? null : text,
        style: styleFor(first),
        children: canApplyRuns ? spans : null,
      ),
      textAlign: switch (paragraph?.alignment) {
        'ctr' => TextAlign.center,
        'r' => TextAlign.right,
        'just' => TextAlign.justify,
        _ => TextAlign.left,
      },
    ),
  );
}

class _PositionedLine extends CustomPainter {
  const _PositionedLine(this.color, this.strokeWidth, this.flip);

  final Color color;
  final double strokeWidth;
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, flip ? size.height : 0),
      Offset(size.width, flip ? 0 : size.height),
      Paint()
        ..color = color
        ..strokeWidth = strokeWidth,
    );
  }

  @override
  bool shouldRepaint(_PositionedLine oldDelegate) =>
      color != oldDelegate.color ||
      strokeWidth != oldDelegate.strokeWidth ||
      flip != oldDelegate.flip;
}
