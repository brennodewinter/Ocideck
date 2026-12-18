import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/library_folder.dart';
import 'package:ocideck/widgets/dialogs/save_as_template_dialog.dart';

import 'support/pump_until.dart';

/// De vraag vóór het kopiëren (#3726). Annuleren schrijft niets, een lege
/// naam blijft in de dialoog, en bij meerdere bibliotheken gaat de kopie naar
/// de gekozen map. De waarschuwing staat in hetzelfde venster als Opslaan.
void main() {
  const werk = LibraryFolder(name: 'Werk', path: '/bibliotheken/werk');
  const prive = LibraryFolder(name: 'Privé', path: '/bibliotheken/prive');

  setUp(() => AppLocalizations.setActiveLanguageCode('nl'));

  testWidgets('een lege naam blijft staan en escape annuleert', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    ({LibraryFolder library, String name})? choice;
    var closed = false;
    await _open(tester, [werk], 'Kust', (value) {
      choice = value;
      closed = true;
    });

    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Opslaan'));
    await tester.pump();
    expect(find.text('Vul een naam in'), findsOneWidget);
    expect(closed, isFalse);
    expect(find.text(werk.path), findsOneWidget);
    expect(
      find.textContaining('volledige kopie van dit bestand'),
      findsOneWidget,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpUntil(
      tester,
      () => closed,
      reason: 'escape sloot de dialoog niet',
    );
    expect(choice, isNull);
  });

  testWidgets('de gekozen bibliotheek en de ingevulde naam komen terug', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    ({LibraryFolder library, String name})? choice;
    await _open(tester, [werk, prive], 'Kust', (value) => choice = value);

    await tester.tap(find.text('Privé'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), '  Factuur  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpUntil(
      tester,
      () => choice != null,
      reason: 'opslaan gaf geen bestemming terug',
    );
    expect(choice!.library.path, prive.path);
    expect(choice!.name, 'Factuur');
  });

  testWidgets('annuleren geeft niets terug', (tester) async {
    ({LibraryFolder library, String name})? choice;
    var closed = false;
    await _open(tester, [werk], 'Kust', (value) {
      choice = value;
      closed = true;
    });
    await tester.tap(find.text('Annuleren'));
    await pumpUntil(tester, () => closed, reason: 'annuleren sloot niet');
    expect(choice, isNull);
  });
}

Future<void> _open(
  WidgetTester tester,
  List<LibraryFolder> libraries,
  String suggested,
  void Function(({LibraryFolder library, String name})? value) onChoice,
) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('nl'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              onChoice(
                await SaveAsTemplateDialog.show(
                  context,
                  libraries: libraries,
                  suggestedName: suggested,
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await pumpUntil(
    tester,
    () => find.byType(AlertDialog).evaluate().isNotEmpty,
    reason: 'de dialoog verscheen niet',
  );
}
