// Quill 11 leest het Flutter Material-selectiethema, los van Material UI.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as material show TextSelectionTheme;
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import 'markdown_editor_theme.dart';

/// Schermkleuren voor Retro. Ze wijzigen de stijl van het document zelf niet.
enum RetroDocumentPalette {
  black(AppTheme.retroDocumentBlack),
  green(AppTheme.retroDocumentGreen),
  blue(AppTheme.retroDocumentBlue);

  const RetroDocumentPalette(this._colors);

  final RetroDocumentColors _colors;
  Color get surface => _colors.surface;
  Color get chrome => _colors.chrome;
  Color get text => _colors.text;
  Color get accent => _colors.accent;
  Color get border => _colors.border;
  Color get selection => _colors.selection;

  String label(BuildContext context) => switch (this) {
    black => context.l10n.d('Wit op zwart'),
    green => context.l10n.d('Groen CRT'),
    blue => context.l10n.d('Wit op blauw'),
  };

  MarkdownEditorTheme toEditorTheme(MarkdownEditorTheme base) =>
      _RetroEditorTheme(this, base);
}

class _RetroEditorTheme extends MarkdownEditorTheme {
  _RetroEditorTheme(RetroDocumentPalette palette, MarkdownEditorTheme base)
    : _glow = palette == RetroDocumentPalette.green
          ? const [Shadow(color: AppTheme.retroDocumentCrtGlow, blurRadius: 4)]
          : null,
      super(
        surface: palette.surface,
        text: palette.text,
        hint: palette.text.withValues(alpha: 0.7),
        link: palette.accent,
        heading: palette.accent,
        subheading: palette.accent,
        codeBackground: palette.chrome,
        toolbarIcon: palette.text,
        accent: palette.accent,
        border: palette.border,
        fontSize: base.fontSize,
        lineHeight: base.lineHeight,
        fontFamily: 'monospace',
        // De codec gebruikt deze vlag ook voor witruimte in de bron.
        documentTypography: base.documentTypography,
        quoteText: palette.text,
        quoteBg: palette.chrome,
        quoteBar: palette.border,
        codeText: palette.accent,
      );

  final List<Shadow>? _glow;

  @override
  TextStyle get bodyStyle => super.bodyStyle.copyWith(shadows: _glow);
}

/// Past de lokale kleuren voor de editor en zijn ingebedde widgets aan.
class RetroDocumentDisplay extends StatelessWidget {
  const RetroDocumentDisplay({
    super.key,
    required this.palette,
    required this.child,
  });

  final RetroDocumentPalette? palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    var theme = Theme.of(context);
    var selection = material.TextSelectionTheme.of(context);
    final retro = palette;
    if (retro != null) {
      theme = _displayTheme(theme, retro);
      selection = selection.copyWith(
        cursorColor: retro.accent,
        // Quill tekent de selectie over de tekst heen.
        selectionColor: retro.accent.withValues(alpha: 0.3),
        selectionHandleColor: retro.accent,
      );
    }
    return Theme(
      data: theme,
      child: material.TextSelectionTheme(
        data: selection,
        child: CustomPaint(
          foregroundPainter: retro == RetroDocumentPalette.green
              ? const _CrtScanlines()
              : null,
          child: child,
        ),
      ),
    );
  }

  ThemeData _displayTheme(ThemeData theme, RetroDocumentPalette palette) {
    final scheme = theme.colorScheme.copyWith(
      brightness: Brightness.dark,
      surface: palette.surface,
      surfaceContainerLowest: palette.surface,
      surfaceContainerLow: palette.chrome,
      surfaceContainer: palette.chrome,
      surfaceContainerHigh: palette.chrome,
      surfaceContainerHighest: palette.chrome,
      onSurface: palette.text,
      onSurfaceVariant: palette.text,
      outline: palette.border,
      outlineVariant: palette.border,
      primary: palette.accent,
      onPrimary: palette.surface,
      primaryContainer: palette.selection,
      onPrimaryContainer: palette.accent,
    );
    return theme.copyWith(
      colorScheme: scheme,
      textTheme: theme.textTheme.apply(
        bodyColor: palette.text,
        displayColor: palette.text,
      ),
    );
  }
}

class _CrtScanlines extends CustomPainter {
  const _CrtScanlines();

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = AppTheme.retroDocumentCrtScanline
      ..strokeWidth = 1;
    for (var y = 2.5; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), ink);
    }
  }

  @override
  bool shouldRepaint(_CrtScanlines oldDelegate) => false;
}
