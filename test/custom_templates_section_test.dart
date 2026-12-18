import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/library_folder.dart';
import 'package:ocideck/models/markdown_kind.dart';
import 'package:ocideck/models/storage_connection.dart';
import 'package:ocideck/services/custom_template_library.dart';
import 'package:ocideck/state/custom_templates_provider.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/widgets/dialogs/settings/custom_templates_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

/// Het tabblad Sjablonen (#3726): per bibliotheek de gevonden sjablonen, een
/// kapot sjabloon mét zijn fout, en de twee handelingen. De scan zelf is
/// vervangen door een vaste lijst — de schijfregels toetst
/// custom_template_library_test.dart, en echte IO beantwoordt de nepklok van
/// een widgettest niet.
void main() {
  const werk = LibraryFolder(name: 'Werk', path: '/tmp/ocideck-werk');
  const prive = LibraryFolder(name: 'Privé', path: '/tmp/ocideck-prive');

  setUp(() {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({
      'storageConnections': StorageConnection.encodeList([
        LocalConnection(id: 'w', name: werk.name, path: werk.path),
        LocalConnection(id: 'p', name: prive.name, path: prive.path),
      ]),
    });
  });

  testWidgets('toont per bibliotheek de sjablonen, ook een kapot sjabloon', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customTemplatesProvider.overrideWith(
            (ref) async => const [
              CustomTemplate(
                path: '/tmp/ocideck-werk/templates/kwartaal.md',
                title: 'Kwartaalstart',
                library: werk,
                kind: MarkdownKind.presentation,
              ),
              CustomTemplate(
                path: '/tmp/ocideck-werk/templates/kapot.md',
                title: 'kapot',
                library: werk,
                problem: CustomTemplateProblem.notText,
              ),
            ],
          ),
        ],
        child: const MaterialApp(
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: SingleChildScrollView(child: CustomTemplatesSection()),
          ),
        ),
      ),
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CustomTemplatesSection)),
    );
    await pumpUntil(
      tester,
      () => container.read(settingsProvider).libraries.length == 2,
      reason: 'bibliotheken uit prefs niet geladen',
    );
    await tester.pumpAndSettle();

    expect(find.text('WERK'), findsOneWidget);
    expect(find.text('PRIVÉ'), findsOneWidget);
    expect(find.text('Kwartaalstart'), findsOneWidget);
    expect(find.text('Presentatie'), findsOneWidget);
    // Het kapotte bestand staat er, met wat er mis is én wat te doen.
    expect(find.text('kapot'), findsOneWidget);
    expect(
      find.text(
        'Het bestand is geen leesbare tekst. Sla het op als Markdown met '
        'UTF-8-codering.',
      ),
      findsOneWidget,
    );
    // De bibliotheek zonder sjablonen zegt dat, in plaats van leeg te blijven.
    expect(find.text('Nog geen eigen sjablonen.'), findsOneWidget);
    expect(find.text('Map openen'), findsNWidgets(2));
    expect(find.text('Sjabloon importeren…'), findsNWidgets(2));
  });
}
