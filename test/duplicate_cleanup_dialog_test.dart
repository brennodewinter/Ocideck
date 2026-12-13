import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/trash_service.dart';
import 'package:ocideck/widgets/dialogs/duplicate_cleanup_dialog.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

class _NetworkTrash extends TrashService {
  final removed = <String>[];
  bool otherCopyAvailable = true;

  @override
  Future<String?> findSurvivingCopy(
    String path,
    Iterable<String> candidates,
  ) async => otherCopyAvailable ? candidates.firstOrNull : null;

  @override
  bool canPermanentlyDelete(String path) => path.startsWith(r'\\server\');

  @override
  List<String> permanentDeleteTargets(String path) => [path];

  @override
  Future<bool> permanentlyDeleteNetworkDeck(
    String mdPath,
    List<String> confirmedTargets,
  ) async {
    removed.addAll(confirmedTargets);
    return true;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('a UNC copy requires a separate confirmation', (tester) async {
    const network = r'\\server\share\demo.md';
    const local = '/local/demo.md';
    final service = _NetworkTrash();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: DuplicateCleanupDialog(
              groups: const [
                CleanupGroup(title: 'Demo', paths: [local, network]),
              ],
              homeDir: null,
              trashService: service,
            ),
          ),
        ),
      ),
    );
    final remove = find.byIcon(Icons.delete_outline).last;
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(service.removed, isEmpty);
    await tester.tap(find.byType(TextButton).last);
    await tester.pumpAndSettle();
    expect(service.removed, isEmpty);

    await tester.tap(remove);
    await tester.pumpAndSettle();
    service.otherCopyAvailable = false;
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(service.removed, isEmpty);

    await tester.tap(remove);
    await tester.pumpAndSettle();
    service.otherCopyAvailable = true;
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(service.removed, [network]);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.delete_outline),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets(
    'opruimen verplaatst een kopie en beschermt de laatste',
    (tester) async {
      final temp = Directory.systemTemp.createTempSync('ocideck_cleanupdlg_');
      addTearDown(() {
        if (temp.existsSync()) temp.deleteSync(recursive: true);
      });
      final a = File(p.join(temp.path, 'A.md'))..writeAsStringSync('# x');
      final b = File(p.join(temp.path, 'kopie', 'A.md'))
        ..createSync(recursive: true)
        ..writeAsStringSync('# x');
      final trash = TrashService(osHome: () => temp.path);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: DuplicateCleanupDialog(
                groups: [
                  CleanupGroup(title: 'A', paths: [a.path, b.path]),
                ],
                homeDir: temp.path,
                trashService: trash,
              ),
            ),
          ),
        ),
      );
      // Echte bestand-I/O (stat, verplaatsen) komt onder FakeAsync alleen klaar
      // binnen runAsync. Wachten tot de rijen er zíjn — dat is waarneembaar, in
      // tegenstelling tot de 50 ms die hier stond.
      final buttons = find.byIcon(Icons.delete_outline);
      await pumpUntil(
        tester,
        () => buttons.evaluate().length == 2,
        reason: 'de twee kopieën verschenen niet als rijen',
      );

      // Twee rijen met elk een prullenbakknop, beide actief.
      expect(buttons, findsNWidgets(2));

      await tester.tap(buttons.last);
      // Twee dingen om op te wachten, en ze zijn niet hetzelfde: eerst is het
      // bestand van schijf, dáárna verwerkt de setState-continuatie dat in de
      // boom. Alleen op het bestand wachten liet de rij nog actief staan; vandaar
      // dat hier eerder een extra venster van 100 ms plus een pump van 300 ms
      // achteraan stond. Beide voorwaarden expliciet is korter én zeker.
      await pumpUntil(
        tester,
        () => !b.existsSync(),
        reason: 'de kopie werd nooit naar de prullenbak verplaatst',
      );
      await pumpUntil(
        tester,
        () {
          if (buttons.evaluate().length != 1) return false;
          final row = find
              .ancestor(of: buttons, matching: find.byType(IconButton))
              .evaluate();
          return row.length == 1 &&
              (row.single.widget as IconButton).onPressed == null;
        },
        reason: 'de laatste kopie werd niet beschermd nadat de andere weg was',
      );

      // De tweede kopie is verplaatst; het origineel staat er nog.
      expect(b.existsSync(), isFalse);
      expect(a.existsSync(), isTrue);

      // De overgebleven (laatste) kopie is niet meer te verwijderen.
      final remaining = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.delete_outline),
          matching: find.byType(IconButton),
        ),
      );
      expect(remaining.onPressed, isNull);
      // De opruimdialoog verplaatst de kopie via TrashService naar de
      // prullenbak, en die bestaat op Windows niet (zie trash_service_test).
      // Recycle Bin-integratie is een aparte feature, geen bug (#880).
    },
    // testWidgets' skip is bool; de reden staat in de comment hierboven.
    skip: Platform.isWindows,
  );
}
