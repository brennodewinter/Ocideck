@Tags(['golden'])
library;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/presentation_cost.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/theme/app_theme.dart';
import 'package:ocideck/widgets/presentation/fullscreen_presenter.dart';

const _surfaceKey = ValueKey('presenter-corner-golden-surface');

/// Sessie-chrome op de diastack (#3356): de kostenteller moet de hoek
/// rechtsonder netjes delen met de TLP-badge — boven de badge, niet erop.
/// De badge zelf is dia-inhoud; de teller is sessie-bekleding.
Widget _host({TlpLevel tlp = TlpLevel.none}) => RepaintBoundary(
  key: _surfaceKey,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
      FlutterQuillLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Theme(
      data: AppTheme.fromProfile(AppAppearanceProfile.basic),
      child: FullscreenPresenter(
        slides: [
          Slide.create(
            SlideType.bullets,
          ).copyWith(title: 'Kosten en classificatie', bullets: const ['A']),
        ],
        projectPath: null,
        initialIndex: 0,
        themeProfile: const ThemeProfile(),
        costConfig: const PresentationCostConfig(
          mode: PresentationCostMode.explicit,
          groupHourlyRateMinor: 6000,
        ),
        showRehearsalSummary: false,
        tlp: tlp,
      ),
    ),
  ),
);

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(1280, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('presentatie: kostenteller boven de TLP-badge', (tester) async {
    _size(tester);
    await tester.pumpWidget(_host(tlp: TlpLevel.red));
    // Kort pompen: het bedrag blijft deterministisch €0,00 (de sessieteller
    // tikt per seconde).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await expectLater(
      find.byKey(_surfaceKey),
      matchesGoldenFile('goldens/presenter_cost_tlp.png'),
    );
  });
}
