import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/exchange_rate.dart';
import 'package:ocideck/models/presentation_cost.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/presentation_cost_session.dart';
import 'package:ocideck/services/rich_text_layout.dart';
import 'package:ocideck/widgets/presentation/cost_overlay.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';

/// De presentator met de kostenmodus aan (#2437): waar het bedrag wel en niet
/// verschijnt, en dat het eindoverzicht niet aan de oefenschakelaar hangt.
Widget _host({
  required PresentationCostConfig cost,
  CostSessionSeed? seed,
  bool showRehearsalSummary = true,
  TlpLevel tlp = TlpLevel.none,
}) {
  final slides = [
    Slide.create(SlideType.bullets).copyWith(title: 'Eerste'),
    Slide.create(SlideType.bullets).copyWith(title: 'Tweede'),
  ];
  return MaterialApp(
    localizationsDelegates: const [
      ...GlobalMaterialLocalizations.delegates,
      FlutterQuillLocalizations.delegate,
    ],
    home: FullscreenPresenter(
      slides: slides,
      projectPath: null,
      initialIndex: 0,
      themeProfile: const ThemeProfile(),
      costConfig: cost,
      costSeed: seed,
      showRehearsalSummary: showRehearsalSummary,
      tlp: tlp,
    ),
  );
}

const _explicit = PresentationCostConfig(
  mode: PresentationCostMode.explicit,
  groupHourlyRateMinor: 6000,
);
const _normal = PresentationCostConfig(
  mode: PresentationCostMode.normal,
  groupHourlyRateMinor: 6000,
);

Future<void> _pump(WidgetTester tester, Widget host) async {
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(host);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
}

Future<void> _escape(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
}

/// De teller gebruikt een echte stopwatch. Onder een volle suite kan er
/// tussen opbouw en assertie al een cent bij zijn getikt; de vorm van het
/// bedrag blijft de afspraak, de exacte nul niet.
String _overlayAmount(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byType(CostOverlay),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  group('lopend bedrag', () {
    testWidgets('expliciete modus toont het bedrag, beginnend bij nul', (
      tester,
    ) async {
      await _pump(tester, _host(cost: _explicit));
      expect(find.byType(CostOverlay), findsOneWidget);
      expect(_overlayAmount(tester), matches(RegExp(r'^€\d+,\d{2}$')));
    });

    testWidgets('de overlay is sessie-bekleding, geen dia-inhoud', (
      tester,
    ) async {
      await _pump(tester, _host(cost: _explicit));
      expect(
        find.descendant(
          of: find.byType(SlidePreviewWidget),
          matching: find.byType(CostOverlay),
        ),
        findsNothing,
        reason: 'binnen de dia zou hij in een render of export meekomen',
      );
    });

    for (final (name, cost) in [
      ('gewone modus', _normal),
      ('modus uit', PresentationCostConfig.off),
    ]) {
      testWidgets('$name toont tijdens de presentatie geen bedrag', (
        tester,
      ) async {
        await _pump(tester, _host(cost: cost));
        expect(find.byType(CostOverlay), findsNothing);
        expect(find.textContaining('€'), findsNothing);
      });
    }

    testWidgets('een USD-sessie met koers toont het EUR-equivalent erbij', (
      tester,
    ) async {
      await _pump(
        tester,
        _host(
          cost: _explicit.copyWith(currencyCode: 'USD'),
          seed: const CostSessionSeed(
            eurRate: ExchangeRate(
              code: 'USD',
              eurMicros: 920000,
              source: 'Frankfurter (ECB)',
              date: '2026-10-15',
              manual: false,
            ),
          ),
        ),
      );
      expect(
        _overlayAmount(tester),
        matches(RegExp(r'^\$\d+,\d{2} ≈ €\d+,\d{2}$')),
      );
    });

    testWidgets('een USD-sessie zonder koers verzint geen EUR-bedrag', (
      tester,
    ) async {
      await _pump(tester, _host(cost: _explicit.copyWith(currencyCode: 'USD')));
      expect(find.byType(CostOverlay), findsOneWidget);
      expect(find.textContaining('≈'), findsNothing);
      expect(find.textContaining('€'), findsNothing);
    });

    // #3356: beide claimden rechtsonder — de teller wijkt uit voor de
    // TLP-badge zoals footer en paginanummer dat ook doen.
    testWidgets('de teller wijkt uit voor de TLP-badge rechtsonder', (
      tester,
    ) async {
      await _pump(tester, _host(cost: _explicit, tlp: TlpLevel.red));
      expect(find.text('TLP:RED'), findsOneWidget);
      expect(find.byType(CostOverlay), findsOneWidget);
      final badge = tester.getRect(find.text('TLP:RED'));
      final counter = tester.getRect(find.byType(CostOverlay));
      expect(counter.overlaps(badge), isFalse);
      expect(counter.bottom, lessThanOrEqualTo(badge.top));
    });
  });

  // #3356: de hoekreserve waar de teller boven uitwijkt — dezelfde regel als
  // footer en paginacontroles toepassen op de TLP-badge.
  group('uitwijkreserve rechtsonder', () {
    const w = 1280.0;
    final slide = Slide.create(SlideType.bullets);
    const logoBr = ThemeProfile(logoPath: 'logo.png');

    test('vrije hoek reserveert niets', () {
      expect(
        bottomRightCornerReserve(slide, const ThemeProfile(), TlpLevel.none, w),
        0,
      );
    });

    test('de TLP-badge reserveert zijn eigen hoogte', () {
      final reserve = bottomRightCornerReserve(
        slide,
        const ThemeProfile(),
        TlpLevel.red,
        w,
      );
      expect(reserve, greaterThan(0));
      // Geen exacte pixelafspraak — wel groter dan de badge is hoog.
      expect(reserve, greaterThanOrEqualTo(w * 0.03));
    });

    test('een logo rechtsonder reserveert de logohoogte', () {
      // De badge wijkt dan naar links; de teller moet boven het logo uit.
      expect(
        bottomRightCornerReserve(slide, logoBr, TlpLevel.red, w),
        w * (96 / 1280) * (1 + kLogoBottomInsetFraction),
      );
    });

    test('een merkstrook rechtsonder is een ondergrond, geen bewoner', () {
      const profile = ThemeProfile(
        logoPath: 'logo.png',
        brandStripPath: 'strip.png',
        brandStripHeight: 0.08,
      );
      expect(bottomRightCornerReserve(slide, profile, TlpLevel.red, w), 0);
    });

    test('een logo elders laat de TLP-reserve staan', () {
      const profile = ThemeProfile(
        logoPath: 'logo.png',
        logoPosition: 'top-left',
      );
      expect(
        bottomRightCornerReserve(slide, profile, TlpLevel.red, w),
        bottomRightCornerReserve(slide, const ThemeProfile(), TlpLevel.red, w),
      );
    });
  });

  group('eindoverzicht', () {
    testWidgets('verschijnt in de gewone modus ook zonder oefenschakelaar', (
      tester,
    ) async {
      await _pump(tester, _host(cost: _normal, showRehearsalSummary: false));
      await _escape(tester);
      expect(find.text('Kostenindicatie'), findsWidgets);
      expect(find.textContaining('€60,00'), findsOneWidget); // de basis
    });

    testWidgets('verschijnt ook in de expliciete modus', (tester) async {
      await _pump(tester, _host(cost: _explicit, showRehearsalSummary: false));
      await _escape(tester);
      expect(find.text('Kostenindicatie'), findsWidgets);
    });

    testWidgets('ontbreekt als de modus uit staat en de schakelaar ook', (
      tester,
    ) async {
      await _pump(
        tester,
        _host(cost: PresentationCostConfig.off, showRehearsalSummary: false),
      );
      await _escape(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('€'), findsNothing);
    });

    testWidgets('met modus uit blijft het gewone oefenoverzicht kostenloos', (
      tester,
    ) async {
      await _pump(tester, _host(cost: PresentationCostConfig.off));
      await _escape(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Kostenindicatie'), findsNothing);
    });
  });
}
