import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/rich_text_layout.dart';
import 'package:ocideck/services/web_asset_store.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';

Widget _host(Slide slide, ThemeProfile profile, {int? number, int? count}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: SizedBox(
          width: 800,
          height: 450,
          child: SlidePreviewWidget(
            slide: slide,
            themeProfile: profile,
            slideNumber: number,
            slideCount: count,
          ),
        ),
      ),
    ),
  );
}

Color _hex(String hex) =>
    Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

/// The image scrim is the only DecoratedBox carrying a LinearGradient built
/// from the title-background colour, so counting those identifies it.
int _titleScrimCount(WidgetTester tester, ThemeProfile profile) {
  final scrim = _hex(profile.titleBackgroundColor);
  return tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).where((d) {
    final decoration = d.decoration;
    if (decoration is! BoxDecoration) return false;
    final gradient = decoration.gradient;
    return gradient is LinearGradient &&
        gradient.colors.any(
          (c) => (c.a > 0) && c.withValues(alpha: 1) == scrim,
        );
  }).length;
}

void main() {
  testWidgets('bottom-left logo stays below title details', (tester) async {
    const profile = ThemeProfile(
      logoPath: 'asset:assets/images/vigilis-logo.png',
      logoPosition: 'bottom-left',
      logoSize: 240,
    );
    final slide = Slide.create(SlideType.title).copyWith(
      title: 'Titel',
      subtitle: 'Ondertitel',
      customMarkdown: 'Trainer en datum',
      showLogo: true,
    );

    await tester.pumpWidget(_host(slide, profile));
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    final slideRect = tester.getRect(find.byType(SlidePreviewWidget));
    expect(
      tester.getRect(find.byType(Image)).top,
      greaterThan(slideRect.center.dy),
    );
    final details = tester.getRect(find.textContaining('Trainer en datum'));
    expect(
      details.bottom,
      lessThanOrEqualTo(
        slideRect.bottom - logoSafeReserve(slideRect.width, profile),
      ),
    );
  });

  testWidgets('centered logo sits flush on the first and last slide', (
    tester,
  ) async {
    const profile = ThemeProfile(
      logoPath: 'asset:assets/images/vigilis-logo.png',
      logoPosition: 'top-center',
      slideLogoCoverAndClosingOnly: true,
    );
    final slide = Slide.create(SlideType.title).copyWith(title: 'Huisstijl');

    for (final number in [1, 3]) {
      await tester.pumpWidget(_host(slide, profile, number: number, count: 3));
      final logo = tester.getRect(find.byType(Image));
      final canvas = tester.getRect(find.byType(SlidePreviewWidget));
      expect(logo.center.dx, canvas.center.dx);
      expect(logo.top, canvas.top);
    }
    await tester.pumpWidget(_host(slide, profile, number: 2, count: 3));
    expect(find.byType(Image), findsNothing);
    await tester.pumpWidget(
      _host(slide.copyWith(showLogo: false), profile, number: 3, count: 3),
    );
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a logo anchor centers on the fitted image at the slide top', (
    tester,
  ) async {
    addTearDown(WebAssetStore.clear);
    final slide = Slide.create(SlideType.title).copyWith(
      title: List.filled(8, 'Lange titel').join('<br>'),
      showLogo: true,
    );
    for (final source in const [Size(80, 40), Size(40, 80)]) {
      final logoPath = WebAssetStore.put(
        img.encodePng(
          img.Image(width: source.width.toInt(), height: source.height.toInt()),
        ),
        name: 'logo.png',
      );
      final profile = ThemeProfile(
        logoPath: logoPath,
        logoPosition: 'top-center',
        logoSize: 144,
        slideLogoAnchorX: 0.25,
      );
      await tester.pumpWidget(_host(slide, profile));

      final canvas = tester.getRect(find.byType(SlidePreviewWidget));
      final logo = find.byType(Image);
      final frame = tester.getRect(logo);
      final image = tester.widget<Image>(logo);
      final fitted = applyBoxFit(image.fit!, source, frame.size).destination;
      final painted = image.alignment
          .resolve(TextDirection.ltr)
          .inscribe(fitted, frame);
      expect(
        painted.left + painted.width * 0.25,
        closeTo(canvas.center.dx, 0.01),
      );
      expect(painted.top, canvas.top);
      expect(painted.left, greaterThanOrEqualTo(canvas.left));
      expect(painted.right, lessThanOrEqualTo(canvas.right));
      expect(
        tester.getRect(find.textContaining('Lange titel')).top,
        greaterThanOrEqualTo(
          canvas.top + logoSafeReserve(canvas.width, profile) - 0.01,
        ),
      );
    }
  });

  testWidgets('a column title clears the logo on the first and last slide', (
    tester,
  ) async {
    const profile = ThemeProfile(
      logoPath: 'asset:assets/images/vigilis-logo.png',
      logoPosition: 'top-center',
      logoSize: 144,
      slideLogoAnchorX: 0.25,
      slideLogoCoverAndClosingOnly: true,
    );
    final slide = Slide.create(SlideType.title).copyWith(
      title: List.filled(16, 'Kolomtitel').join('<br>'),
      titleColumnLayout: TitleColumnLayout.left,
      showLogo: true,
    );
    final title = find.textContaining('Kolomtitel');
    final canvas = find.byType(SlidePreviewWidget);

    for (final number in [1, 3]) {
      await tester.pumpWidget(_host(slide, profile, number: number, count: 3));
      final bounds = tester.getRect(canvas);
      final reservedTop = bounds.top + logoSafeReserve(bounds.width, profile);
      expect(find.byType(Image), findsOneWidget);
      expect(tester.getRect(title).top, greaterThanOrEqualTo(reservedTop));
    }

    await tester.pumpWidget(_host(slide, profile, number: 2, count: 3));
    final bounds = tester.getRect(canvas);
    final reservedTop = bounds.top + logoSafeReserve(bounds.width, profile);
    expect(find.byType(Image), findsNothing);
    expect(tester.getRect(title).top, lessThan(reservedTop));
  });

  testWidgets('title slide can hide the image scrim', (tester) async {
    const profile = ThemeProfile(titleBackgroundColor: '#112233');
    final slide = Slide.create(SlideType.title).copyWith(
      title: 'Welkom',
      imagePath: 'missing.png',
      titleImageOverlay: false,
    );

    await tester.pumpWidget(_host(slide, profile));
    await tester.pump();

    expect(_titleScrimCount(tester, profile), 0);
  });

  testWidgets('title slide keeps the image scrim by default', (tester) async {
    const profile = ThemeProfile(titleBackgroundColor: '#112233');
    final slide = Slide.create(
      SlideType.title,
    ).copyWith(title: 'Welkom', imagePath: 'missing.png');

    await tester.pumpWidget(_host(slide, profile));
    await tester.pump();

    expect(_titleScrimCount(tester, profile), 1);
  });

  testWidgets('title slide without an image draws no scrim', (tester) async {
    const profile = ThemeProfile(titleBackgroundColor: '#112233');
    final slide = Slide.create(
      SlideType.title,
    ).copyWith(title: 'Welkom', subtitle: 'Ondertitel');

    await tester.pumpWidget(_host(slide, profile));
    await tester.pump();

    expect(_titleScrimCount(tester, profile), 0);
  });

  testWidgets(
    'a non-full-bleed title image uses the band layout (no overlay scrim)',
    (tester) async {
      const profile = ThemeProfile(titleBackgroundColor: '#112233');
      final slide = Slide.create(SlideType.title).copyWith(
        title: 'Welkom',
        imagePath: 'missing.png',
        imageSize: 60, // not full-bleed → image sits above the title band
        titleImageOverlay: true, // would add a scrim in full-bleed mode
      );

      await tester.pumpWidget(_host(slide, profile));
      await tester.pump();

      // The picture lives in its own zone, so no scrim is drawn behind the text
      // even though the overlay toggle is on.
      expect(_titleScrimCount(tester, profile), 0);
      expect(find.textContaining('Welkom'), findsOneWidget);
    },
  );

  // Marp renders `# First<br>Second` in a title as a real line break; the
  // preview used to show the literal markup (#2274).
  testWidgets('a Marp <br> in the title renders as a line break', (
    tester,
  ) async {
    const profile = ThemeProfile();
    final slide = Slide.create(
      SlideType.title,
    ).copyWith(title: 'First line<br>Second line');

    await tester.pumpWidget(_host(slide, profile));
    await tester.pump();

    expect(find.textContaining('First line\nSecond line'), findsOneWidget);
    expect(find.textContaining('<br>'), findsNothing);
  });
}
