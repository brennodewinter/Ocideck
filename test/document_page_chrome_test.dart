// Toetst dat de band het documentlogo op zíjn papieraandeel tekent (#2462).
// De PDF deelt dezelfde maat (`documentLogoWidthPt`) en dezelfde begrenzing;
// wat hier op het scherm staat, is wat de export op het vel zet.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ocideck/models/page_size.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/services/web_asset_store.dart';
import 'package:ocideck/widgets/document_page_chrome.dart';
import 'package:ocideck/widgets/theme_profile_logo.dart';

void main() {
  Future<void> pumpBand(
    WidgetTester tester, {
    required ThemeProfile profile,
    double bandWidth = 452,
    double? contentWidthPt,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: bandWidth,
            child: DocumentChromeBand(
              profile: profile,
              header: true,
              compact: true,
              contentWidthPt: contentWidthPt ?? kDefaultDocumentContentWidthPt,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double logoWidth(WidgetTester tester) =>
      tester.getSize(find.byType(ThemeProfileLogo)).width;

  testWidgets('het logo vult zijn papieraandeel in de voorvertoning', (
    tester,
  ) async {
    // Standaard: 96 px → 72 pt op papier. Een band van 452 px staat voor de
    // standaardspiegel van ~481,9 pt, dus 72 pt ≈ 67,5 px op het scherm.
    const profile = ThemeProfile(documentLogoPath: 'merk.png');
    await pumpBand(tester, profile: profile);
    expect(
      logoWidth(tester),
      closeTo(452 * 72 / kDefaultDocumentContentWidthPt, 0.5),
    );
  });

  testWidgets('een grotere instelling geeft een groter bandlogo', (
    tester,
  ) async {
    // 240 px → 180 pt; op dezelfde 452 px band ≈ 169 px.
    const profile = ThemeProfile(
      documentLogoPath: 'merk.png',
      documentLogoSize: 240,
    );
    await pumpBand(tester, profile: profile);
    expect(
      logoWidth(tester),
      closeTo(452 * 180 / kDefaultDocumentContentWidthPt, 0.5),
    );
  });

  testWidgets('de bovengrens is zichtbaar: het logo eet de koptekst niet', (
    tester,
  ) async {
    // 480 px → 360 pt — meer dan het vaste spiegelaandeel; de band kapt
    // zichtbaar af in plaats van de koptekst weg te drukken.
    const profile = ThemeProfile(
      documentLogoPath: 'merk.png',
      documentLogoSize: 480,
    );
    await pumpBand(tester, profile: profile);
    expect(logoWidth(tester), closeTo(452 * kDocumentBandLogoWidthShare, 0.5));
  });

  testWidgets('een gecentreerd logo staat boven de koptekst', (tester) async {
    const profile = ThemeProfile(
      documentLogoPath: 'merk.png',
      documentLogoPosition: 'top-center',
      documentHeaderText: 'Koptekst',
    );
    await pumpBand(tester, profile: profile);

    final logo = tester.getRect(find.byType(ThemeProfileLogo));
    final band = tester.getRect(find.byType(DocumentChromeBand));
    final header = tester.getRect(
      find.byKey(const Key('document-header-text')),
    );
    expect(logo.center.dx, closeTo(band.center.dx, 0.5));
    expect(logo.bottom, lessThanOrEqualTo(header.top));
  });

  testWidgets('een gedeeld logo centreert het uitlijnpunt van de afbeelding', (
    tester,
  ) async {
    addTearDown(WebAssetStore.clear);
    for (final (source, separate) in const [
      (Size(80, 40), false),
      (Size(40, 80), false),
      (Size(40, 80), true),
    ]) {
      final logoPath = WebAssetStore.put(
        img.encodePng(
          img.Image(width: source.width.toInt(), height: source.height.toInt()),
        ),
        name: 'logo.png',
      );
      final profile = ThemeProfile(
        logoPath: separate ? 'gedeeld.png' : logoPath,
        documentLogoPath: separate ? logoPath : null,
        slideLogoAnchorX: 0.25,
        documentLogoPosition: 'top-center',
        documentHeaderText: 'Koptekst',
      );
      await pumpBand(tester, profile: profile);

      final band = tester.getRect(find.byType(DocumentChromeBand));
      final logo = find.byType(Image);
      final frame = tester.getRect(logo);
      final image = tester.widget<Image>(logo);
      final fitted = applyBoxFit(image.fit!, source, frame.size).destination;
      final painted = image.alignment
          .resolve(TextDirection.ltr)
          .inscribe(fitted, frame);
      final anchor = separate ? 0.5 : 0.25;
      expect(
        painted.left + painted.width * anchor,
        closeTo(band.center.dx, 0.01),
      );
      expect(
        painted.bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const Key('document-header-text'))).top,
        ),
      );
    }
  });

  testWidgets('een groot verschoven documentlogo past binnen de band', (
    tester,
  ) async {
    await pumpBand(
      tester,
      profile: const ThemeProfile(
        logoPath: 'merk.png',
        documentLogoPosition: 'top-center',
        documentLogoSize: 480,
        slideLogoAnchorX: 0,
      ),
    );
    final band = tester.getRect(find.byType(DocumentChromeBand));
    final logo = tester.getRect(find.byType(ThemeProfileLogo));
    expect(logo.left, closeTo(band.center.dx, 0.01));
    expect(logo.right, closeTo(band.right, 0.01));
  });
}
