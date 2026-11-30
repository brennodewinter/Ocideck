import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/widgets/forms/form_intake_error.dart';

void main() {
  setUp(() => AppLocalizations.setActiveLanguageCode('nl'));

  testWidgets('copies the whole error and keeps it selectable', (tester) async {
    const message = 'Versturen lukte niet.\nControleer de verbinding.';
    final messenger = tester.binding.defaultBinaryMessenger;
    String? copied;
    var denyClipboard = false;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        if (denyClipboard) throw PlatformException(code: 'denied');
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('nl'),
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: const Scaffold(body: CopyableIntakeError(message: message)),
      ),
    );

    await tester.tap(find.text('Kopiëren'));
    await tester.pump();
    expect(copied, message);
    expect(find.text('Gekopieerd'), findsOneWidget);

    denyClipboard = true;
    await tester.tap(find.text('Kopiëren'));
    await tester.pump();
    expect(find.text('Kopiëren mislukt.'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(SelectionArea),
        matching: find.text(message),
      ),
      findsOneWidget,
    );
  });
}
