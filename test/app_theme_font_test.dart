import 'package:app_appearance/app_appearance.dart' as foundation;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/theme/app_theme.dart';

void main() {
  test('een eigen profiel kan het systeemlettertype kiezen', () {
    final profile = AppAppearanceProfile.europa.copyWith(
      name: 'Eigen',
      isBuiltIn: false,
      useSystemFont: true,
    );
    final theme = AppTheme.fromProfile(profile);
    final original = const foundation.AppThemeBuilder(
      styleFocusIndicators: false,
      styleFilledButtons: false,
    ).build(profile);
    expect(theme.textTheme, original.textTheme);
    expect(theme.primaryTextTheme, original.primaryTextTheme);
    expect(theme.appBarTheme.titleTextStyle?.fontFamily, isNull);
  });

  for (final base in AppAppearanceProfile.builtIns) {
    for (final family in AppAppearanceProfile.uiFonts) {
      test(
        '${base.name} bewaart gekozen $family zonder andere stijlwijziging',
        () {
          final profile = base.copyWith(fontFamily: family);
          final original = const foundation.AppThemeBuilder(
            styleFocusIndicators: false,
            styleFilledButtons: false,
          ).build(profile);
          final theme = AppTheme.fromProfile(profile);
          expect(theme.colorScheme, original.colorScheme);
          expect(
            theme.appBarTheme.titleTextStyle,
            original.appBarTheme.titleTextStyle?.copyWith(fontFamily: family),
          );
          expect(
            theme.dialogTheme,
            original.dialogTheme.copyWith(barrierColor: Colors.black54),
          );
          expect(
            theme.bottomSheetTheme,
            original.bottomSheetTheme.copyWith(
              modalBarrierColor: Colors.black54,
            ),
          );
          final button = theme.elevatedButtonTheme.style!;
          final originalButton = original.elevatedButtonTheme.style!;
          expect(
            button.copyWith(textStyle: originalButton.textStyle),
            originalButton,
          );
          for (final states in [
            <WidgetState>{},
            {WidgetState.hovered},
            {WidgetState.disabled},
            {WidgetState.focused},
          ]) {
            expect(
              button.textStyle!.resolve(states),
              originalButton.textStyle!
                  .resolve(states)
                  ?.copyWith(fontFamily: family),
            );
          }
          expect(theme.filledButtonTheme, original.filledButtonTheme);
          for (final role in _roles) {
            expect(
              role(theme.textTheme),
              role(original.textTheme)?.copyWith(fontFamily: family),
            );
            expect(
              role(theme.primaryTextTheme),
              role(original.primaryTextTheme),
            );
          }
        },
      );
    }
  }
}

final _roles = <TextStyle? Function(TextTheme)>[
  (t) => t.displayLarge,
  (t) => t.displayMedium,
  (t) => t.displaySmall,
  (t) => t.headlineLarge,
  (t) => t.headlineMedium,
  (t) => t.headlineSmall,
  (t) => t.titleLarge,
  (t) => t.titleMedium,
  (t) => t.titleSmall,
  (t) => t.bodyLarge,
  (t) => t.bodyMedium,
  (t) => t.bodySmall,
  (t) => t.labelLarge,
  (t) => t.labelMedium,
  (t) => t.labelSmall,
];
