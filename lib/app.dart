import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'l10n/app_localizations.dart';
import 'platform/launch_files.dart';
import 'state/settings_provider.dart';
import 'state/consent_provider.dart';
import 'theme/app_theme.dart';
import 'theme/appearance_scope.dart';
import 'widgets/app_shell.dart';
import 'widgets/dialogs/consent_dialog.dart';
import 'widgets/forms/public_intake_form_page.dart';

class OciDeckApp extends ConsumerWidget {
  const OciDeckApp({super.key, this.intakeInvitation, this.webDeck});

  final String? intakeInvitation;
  final PendingWebDeck? webDeck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitation = intakeInvitation;
    final languageCode = ref.watch(
      settingsProvider.select((s) => s.languageCode),
    );
    final appearance = ref.watch(
      settingsProvider.select((s) => s.appAppearanceProfile),
    );
    final uiTextScale = ref.watch(
      settingsProvider.select((s) => s.uiTextScale),
    );
    AppLocalizations.setActiveLanguageCode(languageCode);
    // De hardcoded chrome-tokens (AppTheme.slateX, surface, …) schakelen mee met
    // het profiel via [AppearanceScope] om `home:` heen — een toewijzing hier
    // was niet genoeg, want een statische vlag meldt zijn verandering niet
    // (#780). Vóór de MaterialApp gebeurt het niettemin ook: `AppTheme.fromProfile`
    // hieronder leest dezelfde tokens en moet de juiste kant al zien.
    AppTheme.isDark = appearance.isDark;
    return MaterialApp(
      title: 'OciDeck',
      theme: AppTheme.fromProfile(appearance),
      debugShowCheckedModeBanner: false,
      // Interface text scaling (WCAG 1.4.4): the user's setting multiplies
      // whatever the OS already asks for. Slides themselves opt out — they
      // are a fixed design canvas (see SlidePreviewWidget).
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(
              (media.textScaler.scale(1.0) * uiTextScale).clamp(1.0, 2.0),
            ),
          ),
          child: child!,
        );
      },
      locale: AppLocalizations.materialLocaleFor(languageCode),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
        FlutterQuillLocalizations.delegate,
      ],
      home: AppearanceScope(
        appearance: appearance,
        child: invitation == null
            ? _ConsentGate(webDeck)
            : PublicIntakeFormPage(invitation: invitation),
      ),
    );
  }
}

class _ConsentGate extends ConsumerWidget {
  const _ConsentGate(this.webDeck);
  final PendingWebDeck? webDeck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consent = ref.watch(consentProvider);

    if (consent.isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                context.l10n.d('OciDeck wordt gestart…'),
                style: TextStyle(fontSize: 13, color: AppTheme.slate500),
              ),
            ],
          ),
        ),
      );
    }

    if (!consent.hasAccepted) {
      // Plain Scaffold inside the app's existing MaterialApp — that one already
      // supplies the theme and the AppLocalizations delegate, so context.l10n
      // resolves here. A nested MaterialApp would start a fresh Localizations
      // scope without our delegate and the consent text would render blank.
      return const Scaffold(body: Center(child: ConsentDialog()));
    }

    return AppShell(webDeck: webDeck);
  }
}
