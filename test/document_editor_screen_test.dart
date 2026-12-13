import 'dart:io';

import 'package:ai_client/ai_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/services/download_delivery.dart';
import 'package:ocideck/state/deck_provider.dart' show fileServiceProvider;
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/utils/visual_markdown_flush.dart';
import 'package:ocideck/widgets/document_editor_screen.dart';
import 'package:ocideck/widgets/dialogs/image_carousel_picker.dart';
import 'package:ocideck/widgets/dialogs/laya_review_dialog.dart';
import 'package:ocideck/widgets/editors/markdown_find_bar.dart';
import 'package:ocideck/widgets/dialogs/settings_dialog.dart';
import 'package:ocideck/widgets/markdown_editor/markdown_editor.dart';
import 'package:ocideck/widgets/reader/document_markdown_view.dart';
import 'package:ocideck/widgets/reader/paged_document_view.dart';
import 'package:ocideck/widgets/theme_profile_logo.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'support/pump_until.dart';

void main() {
  setUp(() {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({});
  });

  Widget harness(DocumentNotifier notifier) => ProviderScope(
    overrides: [
      documentProvider.overrideWith((ref) => notifier),
      layaDiscoveryProvider.overrideWithValue(
        (_) async =>
            OllayaCatalog(version: '0.12.0', models: const ['laya:document']),
      ),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
        FlutterQuillLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const DocumentEditorScreen(),
    ),
  );

  /// Wissel naar bron-modus (standaard is Visueel).
  Future<void> openSource(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is SegmentedButton<Object>,
        ),
        matching: find.text('Bron'),
      ),
    );
    await tester.pump();
  }

  Future<String> openLayaReview(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beoordelen met Laya'));
    await tester.pumpAndSettle();
    return tester
        .widget<TextField>(find.byKey(const Key('laya-review-text')))
        .controller!
        .text;
  }

  testWidgets('documentexport biedt een eigen bewerkbaar pakket aan', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'requireClassificationOnExport': true,
    });
    await tester.binding.setSurfaceSize(const Size(1024, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Een document'));
    await tester.pumpWidget(harness(notifier));

    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporteren…').hitTestable());
    await tester.pumpAndSettle();

    final package = find.text('Bewerkbaar documentpakket (.ocideckdoc)');
    expect(package, findsOneWidget);
    expect(
      find.text('Volledige documentbron met lokale afbeeldingen en bijlagen.'),
      findsOneWidget,
    );
    await tester.tap(package);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Export geblokkeerd door classificatiebeleid'),
      findsOneWidget,
    );
  });

  testWidgets('documentexport levert het pakket met de bijlage af', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1024, 800));
    final project = Directory.systemTemp.createTempSync('ocideck_document_');
    DownloadFile? download;
    debugDeliversByDownload = true;
    debugDownloadSink = (name, bytes, _) {
      download = (name: name, bytes: bytes);
      return true;
    };
    addTearDown(() async {
      debugDeliversByDownload = null;
      debugDownloadSink = null;
      project.deleteSync(recursive: true);
      await tester.binding.setSurfaceSize(null);
    });

    final bytes = Uint8List.fromList([37, 80, 68, 70]);
    File(p.join(project.path, 'bijlage.pdf')).writeAsBytesSync(bytes);
    final notifier = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('# Rapport\n\n[Bijlage](bijlage.pdf)'),
        projectPath: project.path,
      );
    await tester.pumpWidget(harness(notifier));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporteren…').hitTestable());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bewerkbaar documentpakket (.ocideckdoc)'));
    final privacyWarning = find.text('Persoonsgegevens in dit document');
    final exportError = find.textContaining('Export mislukt');
    await pumpUntil(
      tester,
      () =>
          download != null ||
          privacyWarning.evaluate().isNotEmpty ||
          exportError.evaluate().isNotEmpty,
      reason: 'Het pakket kreeg geen download of foutmelding.',
    );

    expect(privacyWarning, findsNothing);
    expect(exportError, findsNothing);
    expect(download?.name, 'Rapport.ocideckdoc');
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(DocumentEditorScreen)),
    );
    final entries = scope
        .read(fileServiceProvider)
        .decodePackageEntries(download!.bytes)!;
    final attachment = entries.singleWhere(
      (entry) => entry.name == 'attachments/1-bijlage.pdf',
    );
    expect(attachment.bytes, bytes);
    await tester.pumpAndSettle();
  });

  testWidgets('Laya krijgt alleen de selectie uit Visueel mee', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const selected = 'Geselecteerd.';
    const source = '# Kop\n\nEerder. **$selected** Later.';
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(harness(notifier));
    final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    final start = quill.controller.document.toPlainText().indexOf(selected);
    quill.controller.updateSelection(
      TextSelection(baseOffset: start, extentOffset: start + selected.length),
      ChangeSource.local,
    );
    await tester.pump();

    expect(await openLayaReview(tester), selected);
    expect(notifier.currentState.document!.source, source);
    expect(notifier.currentState.isDirty, isFalse);
  });

  testWidgets('Laya krijgt zichtbare tekst uit de bronselectie mee', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const selected =
        '[Goed leesbaar](https://example.invalid/intern) <!-- verborgen -->';
    const source = '# Kop\n\n$selected\n\nOverige tekst.';
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(harness(notifier));
    await openSource(tester);
    final controller = tester
        .widget<TextField>(find.widgetWithText(TextField, source))
        .controller!;
    final start = controller.text.indexOf(selected);
    controller.selection = TextSelection(
      baseOffset: start,
      extentOffset: start + selected.length,
    );
    await tester.pump();

    expect(await openLayaReview(tester), 'Goed leesbaar');
    expect(notifier.currentState.document!.source, source);
  });

  testWidgets('Laya opent zonder selectie met de zichtbare documenttekst', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const source =
        '---\ntheme: intern\n---\n# Kop\n\n'
        'Een **zin**.\n\n<!-- interne notitie -->';
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(harness(notifier));

    expect(await openLayaReview(tester), 'Kop\n\nEen zin.');
    expect(find.text('Versie 0.12.0'), findsOneWidget);
    final model = find.byKey(const Key('laya-review-model'));
    await tester.enterText(model, 'laya:document');
    await tester.tap(find.byKey(const Key('laya-review-save')));
    await tester.pumpAndSettle();
    expect(find.text('Ollaya-instellingen opgeslagen.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('laya-review-close')));
    await tester.pumpAndSettle();

    expect(await openLayaReview(tester), 'Kop\n\nEen zin.');
    expect(tester.widget<TextField>(model).controller!.text, 'laya:document');
    expect(notifier.currentState.document!.source, source);
  });

  testWidgets('Laya toont hoofdstukken naast het korte tekstfragment', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const source =
        '# Rapport\n\n## Planning\n\nDe **eerste** week.\n\n'
        '## Planning\n\nDe [tweede](https://example.invalid/intern) week.';
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(harness(notifier));

    expect(await openLayaReview(tester), contains('De eerste week.'));
    await tester.tap(find.byKey(const Key('laya-review-mode-overview')));
    await tester.pumpAndSettle();

    const labels = ['Inleiding', '1. Planning', '2. Planning'];
    for (var index = 0; index < labels.length; index++) {
      final item = tester.widget<CheckboxListTile>(
        find.byKey(ValueKey('laya-review-part-$index')),
      );
      expect((item.title as Text).data, labels[index]);
      expect(item.value, isFalse);
    }
    final preview = find.byKey(const Key('laya-review-preview-2'));
    await tester.ensureVisible(preview);
    await tester.tap(preview);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SelectableText>(
            find.byKey(const Key('laya-review-preview-text-2')),
          )
          .data,
      'Planning\n\nDe tweede week.',
    );
    expect(notifier.currentState.document!.source, source);
    expect(notifier.currentState.isDirty, isFalse);
  });

  testWidgets('standaard Visueel: bewerkbaar oppervlak + moduskeuze', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Kop\n\nTekst.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // Visueel | Bron staat in de werkbalk.
    expect(find.text('Visueel'), findsOneWidget);
    expect(find.text('Bron'), findsOneWidget);
    // Standaard visueel: de gedeelde notes-editor, geen read-only preview.
    expect(find.byType(MarkdownNotesEditor), findsOneWidget);
    expect(find.byType(DocumentMarkdownView), findsNothing);
    // Eenvoudige markdown → Quill-WYSIWYG (bewerkbaar).
    expect(find.byType(QuillEditor), findsOneWidget);
    // De informatiestrook is er ook zonder TLP, en niet als overlay op de tekst.
    expect(find.byKey(const Key('document-info-strip')), findsOneWidget);
    expect(find.text('13 tekens'), findsOneWidget);

    n.edit('# Kop\n\nMeer tekst.', coalesceKey: null);
    await tester.pump();
    expect(find.text('18 tekens'), findsOneWidget);
    expect(find.text('13 tekens'), findsNothing);
  });

  testWidgets('Visueel: een tabel valt niet terug op ruwe markdown', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse(
          '# Rapport\n\n'
          '| Team | Omzet |\n| --- | ---: |\n| Ontwerp | 120 |\n',
        ),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // De regressie (#1328): een tabel dwong Visueel naar de ruwe-markdown-
    // terugval. Nu blijft het de bewerkbare WYSIWYG — de tabel is een embed.
    expect(find.byType(MarkdownNotesEditor), findsOneWidget);
    expect(find.byType(QuillEditor), findsOneWidget);
    // De tabel wordt als gerenderde embed getekend (DocumentMarkdownView), niet
    // als de letterlijke tekst `| Team | Omzet |` in een tekstveld.
    expect(find.byType(DocumentMarkdownView), findsWidgets);
    expect(find.text('| Team | Omzet |'), findsNothing);
  });

  testWidgets('Visueel: een inhoudsopgave valt niet terug op ruwe markdown', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse(
          '# Rapport\n\n<!-- toc -->\n\n## Eerste deel\n\nTekst.\n',
        ),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // De regressie: `<!-- toc -->` is HTML-commentaar, en dat wierp de hele
    // visuele modus terug op brontekst — je zag ineens je ruwe markdown.
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.textContaining('Bronmodus beschermt opmaak'), findsNothing);
    // De marker wordt de inhoudsopgave-voorbeeldweergave, met de koppen van
    // het document erin — niet de letterlijke markertekst.
    expect(find.text('<!-- toc -->'), findsNothing);
    expect(find.text('Inhoudsopgave'), findsOneWidget);
    expect(find.text('Eerste deel'), findsWidgets);
  });

  testWidgets(
    'Visueel: HTML-commentaar wordt een bronblok — de rest blijft visueel',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Sinds #2463 is er geen documentbrede terugval meer: een regel die de
      // rijke-tekstlaag niet verliesvrij draagt (HTML-commentaar) wordt één
      // atomaire embed met de bron verbatim — de tekst eromheen is gewoon
      // visueel te schrijven.
      final n = DocumentNotifier()
        ..loadDocument(
          MarkdownDocument.parse('# Kop\n\n<!-- rauwe html -->\n\nTekst.'),
        );
      await tester.pumpWidget(harness(n));
      await tester.pumpAndSettle();

      // De visuele editor staat er gewoon — geen automatische bronmodus.
      expect(find.byType(MarkdownNotesEditor), findsOneWidget);
      expect(find.byType(QuillEditor), findsOneWidget);
      // Het commentaar is één bewerkbaar bronvlak met de exacte bron erin.
      expect(
        find.widgetWithText(TextField, '<!-- rauwe html -->'),
        findsOneWidget,
      );

      // En het bronvlak is écht bewerkbaar: typen stroomt terug in de bron,
      // zonder de tekst eromheen aan te raken.
      await tester.enterText(
        find.widgetWithText(TextField, '<!-- rauwe html -->'),
        '<!-- aangepast -->',
      );
      await tester.pumpAndSettle();
      expect(
        n.currentState.document!.source,
        '# Kop\n<!-- aangepast -->\n\nTekst.',
      );
      expect(n.currentState.isDirty, isTrue);
    },
  );

  testWidgets('de breedtekiezer en de zoom staan in de werkbalk', (
    tester,
  ) async {
    // #1: de volle breedte gebruiken en in- of uitzoomen moet tijdens het
    // werken kunnen, niet alleen via een dialoog in de instellingen — waar de
    // breedte-instelling bovendien stil werd overruled door de pagina-einden.
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Kop\n\nTekst.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // Op ware grootte valt er niets terug te zetten, dus staat er geen
    // percentage in de weg.
    expect(find.text('100%'), findsNothing);
    await tester.tap(find.byTooltip('Inzoomen'));
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsOneWidget);

    // Het percentage is zelf de weg terug naar ware grootte.
    await tester.tap(find.text('110%'));
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsNothing);

    // De breedtekiezer biedt de drie standen.
    await tester.tap(find.byTooltip('Schrijfbreedte'));
    await tester.pumpAndSettle();
    expect(find.text('Paginabreedte'), findsOneWidget);
    expect(find.text('Leeskolom'), findsOneWidget);
    expect(find.text('Volledige breedte'), findsOneWidget);
  });

  testWidgets('Exporteren blijft bereikbaar bij 200% tekst', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.binding.setSurfaceSize(null);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Rapport\n\nTekst.'));

    await tester.pumpWidget(harness(n));
    await tester.pump();

    final export = find.byTooltip('Exporteren…');
    expect(export, findsOneWidget);
    final rect = tester.getRect(export);
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(800));
  });

  testWidgets('documentexport respecteert verplichte classificatie', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'requireClassificationOnExport': true,
    });
    await tester.binding.setSurfaceSize(const Size(800, 800));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.binding.setSurfaceSize(null);
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Rapport\n\nTekst.'));

    await tester.pumpWidget(harness(notifier));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Exporteren…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exporteren…').last);
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Export geblokkeerd door classificatiebeleid'),
      findsOneWidget,
    );
  });

  for (final gate in ['warn', 'block']) {
    for (final checksEnabled in [true, false]) {
      testWidgets(
        'documentexport volgt privacybeleid $gate bij controles $checksEnabled',
        (tester) async {
          SharedPreferences.setMockInitialValues({
            'privacyExportGate': gate,
            'privacyChecksEnabled': checksEnabled,
          });
          await tester.binding.setSurfaceSize(const Size(800, 800));
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(() {
            tester.binding.setSurfaceSize(null);
            tester.platformDispatcher.clearTextScaleFactorTestValue();
          });
          final notifier = DocumentNotifier()
            ..loadDocument(
              MarkdownDocument.parse('# Rapport\n\nBSN 728398242\n'),
            );

          await tester.pumpWidget(harness(notifier));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Exporteren…'));
          await tester.pumpAndSettle();
          if (!checksEnabled) {
            expect(
              find.textContaining('Documentexport controleert de inhoud wel'),
              findsOneWidget,
            );
          }
          await tester.tap(find.text('Exporteren…').last);
          await pumpUntil(
            tester,
            () => find
                .textContaining('bevinding(en) zonder keuze.')
                .evaluate()
                .isNotEmpty,
            reason: 'het privacybesluit verscheen niet',
          );

          expect(
            find.textContaining('bevinding(en) zonder keuze.'),
            findsOneWidget,
          );
          expect(
            find.text('Toch exporteren'),
            gate == 'warn' ? findsOneWidget : findsNothing,
          );
          if (gate == 'block') {
            expect(find.text('Export geblokkeerd'), findsOneWidget);
          } else {
            await tester.tap(find.text('Annuleren').last);
            await pumpUntil(
              tester,
              () => find
                  .text('Persoonsgegevens in dit document')
                  .evaluate()
                  .isEmpty,
              reason: 'annuleren sloot de privacyvraag niet',
            );
            expect(find.text('Persoonsgegevens in dit document'), findsNothing);
          }
        },
      );
    }
  }

  testWidgets('Cmd+= zoomt in en Cmd+0 zet terug op ware grootte', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('Tekst.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // De binding zelf aanroepen, zoals de Cmd+S-toets hierboven: een
    // toetsaanslag komt in een test niet bij `CallbackShortcuts` zonder focus
    // in de boom, en wat hier bewezen moet worden is de bedrading.
    void invoke(LogicalKeyboardKey key) {
      for (final widget in tester.widgetList<CallbackShortcuts>(
        find.byType(CallbackShortcuts),
      )) {
        for (final entry in widget.bindings.entries) {
          final activator = entry.key;
          if (activator is SingleActivator &&
              activator.trigger == key &&
              activator.meta) {
            entry.value();
            return;
          }
        }
      }
      fail('geen sneltoets gebonden aan Cmd+${key.keyLabel}');
    }

    // `equal` en niet `add`: op de meeste indelingen zit + op shift-=, en dan
    // is dat de toets die het toetsenbord meldt.
    invoke(LogicalKeyboardKey.equal);
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsOneWidget);

    invoke(LogicalKeyboardKey.digit0);
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsNothing);
  });

  testWidgets('op volledige breedte tekent de editor geen pagina-einden', (
    tester,
  ) async {
    // Buiten paginabreedte breekt het vel ergens anders dan de lijn aanwijst;
    // hem dan tonen zou een onwaarheid tekenen. De knop zegt dat ook.
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Kop\n\nTekst.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    expect(find.byTooltip('Pagina-einden verbergen'), findsOneWidget);

    await tester.tap(find.byTooltip('Schrijfbreedte'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volledige breedte'));
    await tester.pumpAndSettle();

    expect(
      find.byTooltip('Pagina-einden gelden alleen op paginabreedte.'),
      findsOneWidget,
    );
    final editor = tester.widget<MarkdownNotesEditor>(
      find.byType(MarkdownNotesEditor),
    );
    expect(
      editor.documentMaxWidth,
      isNull,
      reason: 'volledige breedte betekent geen kolomgrens',
    );
  });

  testWidgets('Bron toont rauwe bron én live weergave', (tester) async {
    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('# Kop\n\nTekst.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();
    await openSource(tester);

    expect(find.widgetWithText(TextField, '# Kop\n\nTekst.'), findsOneWidget);
    final view = tester.widget<DocumentMarkdownView>(
      find.byType(DocumentMarkdownView),
    );
    expect(view.markdown, '# Kop\n\nTekst.');
  });

  testWidgets(
    'Vigilis kleurt document en live preview maar niet de Markdownbron',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final n = DocumentNotifier()
        ..loadDocument(
          MarkdownDocument.parse(
            '---\ntheme: Vigilis\n---\n\n# Rapport\n\n## Bevindingen\n\nTekst.',
          ),
        );
      await tester.pumpWidget(harness(n));
      await tester.pumpAndSettle();

      final visual = tester.widget<MarkdownNotesEditor>(
        find.byType(MarkdownNotesEditor),
      );
      expect(visual.editorTheme.surface, const Color(0xFFFFFFFF));
      expect(visual.editorTheme.text, const Color(0xFF111318));
      expect(visual.editorTheme.accent, const Color(0xFFFFB800));
      expect(find.byType(ThemeProfileLogo), findsOneWidget);
      expect(find.byKey(const Key('document-header-text')), findsOneWidget);
      expect(find.text('Bestuurlijk rapport'), findsOneWidget);
      expect(find.byKey(const Key('document-footer-text')), findsOneWidget);
      expect(find.byKey(const Key('document-page-number')), findsOneWidget);

      await openSource(tester);
      final preview = tester.widget<DocumentMarkdownView>(
        find.byType(DocumentMarkdownView),
      );
      expect(preview.themeProfile?.name, 'Vigilis');
      expect(preview.chartTheme?.name, 'Vigilis');
      expect(find.byType(ThemeProfileLogo), findsOneWidget);
      expect(find.byKey(const Key('document-header-text')), findsOneWidget);
      expect(find.byKey(const Key('document-footer-text')), findsOneWidget);

      final source = tester.widget<TextField>(find.byType(TextField));
      expect(source.style?.fontFamily, 'monospace');
      expect(n.currentState.document!.body, contains('## Bevindingen'));
    },
  );

  testWidgets('typen in bron stroomt live naar de notifier', (tester) async {
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse(''));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.enterText(find.byType(TextField), 'Hallo wereld');
    await tester.pump();

    expect(n.currentState.document!.source, 'Hallo wereld');
    expect(n.currentState.isDirty, isTrue);
  });

  testWidgets('ongedaan maken werkt de editortekst bij', (tester) async {
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('a'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pump();
    n.undo();
    await tester.pump();

    expect(find.widgetWithText(TextField, 'a'), findsOneWidget);
  });

  testWidgets('de Overzicht-rail toont de koppen zonder crash', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('# Een\n\n## Twee\n\ntekst\n\n# Drie\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    expect(find.text('Een'), findsWidgets);
    expect(find.text('Twee'), findsWidgets);
    expect(find.text('Drie'), findsWidgets);

    await tester.tap(find.text('Twee').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cmd+S slaat op naar het pad en maakt het document schoon', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('doc_save');
    addTearDown(() => temp.deleteSync(recursive: true));
    final path = p.join(temp.path, 'memo.md');
    File(path).writeAsStringSync('oud\n');

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('oud\n'), filePath: path);
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.enterText(find.byType(TextField), 'nieuw\n');
    await tester.pump();
    expect(n.currentState.isDirty, isTrue);

    const saveActivator = SingleActivator(LogicalKeyboardKey.keyS, meta: true);
    final shortcuts = tester
        .widgetList<CallbackShortcuts>(find.byType(CallbackShortcuts))
        .firstWhere((w) => w.bindings.containsKey(saveActivator));
    await tester.runAsync(() async => shortcuts.bindings[saveActivator]!());
    // isDirty clear't pas ná de awaited atomic write (document_editor_screen
    // roept markSaved aan ná `await saveDocument`), dus dit is het juiste
    // wachtsignaal. Het budget moet ruim: op de Forgejo linux-gate draaien vier
    // job-containers parallel op één dind; run 5572 overschreed daar zelfs 5 s.
    // Een groene run wacht niet langer: pumpUntil stopt zodra de write klaar is.
    await pumpUntil(
      tester,
      () => !n.currentState.isDirty,
      timeout: const Duration(seconds: 15),
      reason: 'de opslag maakte het document niet schoon',
    );

    expect(File(path).readAsStringSync(), 'nieuw\n');
    expect(n.currentState.isDirty, isFalse);
  });

  testWidgets('het invoeg-palet schrijft een mermaid-blok in de bron', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('Tekst.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mermaid'));
    await tester.pump();
    await tester.pump(kVisualMarkdownFlushDelay);

    final source = n.currentState.document!.source;
    expect(source, contains('```mermaid'));
    expect(source, startsWith('Tekst.'));
  });

  testWidgets('het invoeg-palet schrijft een pagina-einde (---) in de bron', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('Voor.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pagina-einde'));
    await tester.pump();
    await tester.pump(kVisualMarkdownFlushDelay);

    final source = n.currentState.document!.source;
    // Een `---` op een eigen regel, met een witregel ervóór zodat het een
    // thematische breuk is (geen setext-kop) — draagbaar en geen frontmatter.
    // Aan het eind van het document sluit er geen regel meer op: de visuele
    // stand (de standaard) schrijft de bron via de rijke-tekstbrug terug, en
    // die laat geen sluitende witruimte achter.
    expect(source, startsWith('Voor.'));
    expect(source, contains('\n\n---'));
    expect(source, isNot(contains('- - -')));
    expect(n.currentState.document!.styleName, isNull);
  });

  testWidgets('het invoeg-palet schrijft een voetnoot in de bron', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('Tekst.'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voetnoot'));
    await tester.pumpAndSettle();

    // Het merkteken op de cursor, de lege notenregel eronder om te vullen.
    expect(n.currentState.document!.body, contains('[^1]'));
    expect(n.currentState.document!.body, contains('[^1]: '));
  });

  testWidgets('een tweede voetnoot krijgt het volgende vrije label', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('Tekst [^1].\n\n[^1]: Eerste.\n'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voetnoot'));
    await tester.pumpAndSettle();

    expect(n.currentState.document!.body, contains('[^2]: '));
  });

  testWidgets('Visueel: een voetnoot gooit je niet terug in de brontekst', (
    tester,
  ) async {
    // Precies de functie waarvoor de visuele stand het hardst nodig is: je
    // schrijft een noot terwijl je in de tekst zit.
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('Een zin [^1].\n\n[^1]: De noot.\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.textContaining('Bronmodus beschermt opmaak'), findsNothing);
  });

  testWidgets('het invoeg-palet biedt elk item precies één keer', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Pagina-einde stond er twee keer in — geen zichtbare fout in een test die
    // op tekst zoekt, maar wél een dubbel item in het menu en een `tap()` die
    // niet meer weet welke hij moet hebben.
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('Voor.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    for (final label in [
      'Grafiek',
      'Tabel',
      'Tijdlijn',
      'Mermaid',
      'Afbeelding',
      'Pagina-einde',
      'Inhoudsopgave',
      'Plakken',
    ]) {
      expect(find.text(label), findsOneWidget, reason: '$label in het palet');
    }
  });

  testWidgets('Invoegen → Tijdlijn zet meteen een tijdlijntabel in de bron', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('Voor.'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tijdlijn'));
    await tester.pumpAndSettle();

    // Geen dialoog, geen "eerst een gebeurtenis": een lege rij is geldig.
    expect(find.text('Toepassen'), findsNothing);
    expect(
      n.currentState.document!.source,
      contains('<!-- timeline -->\n| Datum | Gebeurtenis | Status |'),
    );
  });

  testWidgets('het invoeg-palet schrijft een inhoudsopgave-marker', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('Voor.'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inhoudsopgave'));
    await tester.pump();
    await tester.pump(kVisualMarkdownFlushDelay);

    // Alleen de marker: de lijst zelf wordt bij export gegenereerd, zodat een
    // hernoemde kop geen verouderde inhoudsopgave in het bestand achterlaat.
    final source = n.currentState.document!.source;
    expect(source, contains('<!-- toc -->'));
    expect(source, isNot(contains('- [')));
  });

  testWidgets('Visueel: invoegen landt op de cursor, niet onderaan', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse(
          '# Kop een\n\nEerste alinea.\n\nTweede alinea.\n',
        ),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // Cursor in de eerste alinea zetten, zoals een gebruiker doet.
    await tester.tap(find.byType(QuillEditor));
    await tester.pumpAndSettle();
    tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller
        .updateSelection(
          const TextSelection.collapsed(offset: 12),
          ChangeSource.local,
        );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inhoudsopgave'));
    await tester.pumpAndSettle();

    // De regressie: de bron-cursor staat in Visueel stil, dus elke invoeging
    // belandde onderaan het document — wat leest als "er gebeurt niets".
    final source = n.currentState.document!.source;
    expect(
      source,
      contains('Eerste alinea.\n\n<!-- toc -->\n\nTweede alinea.'),
      reason: 'het blok hoort onder de regel van de cursor te landen',
    );
    // En één keer, zonder een gat van witregels eromheen.
    expect(RegExp('<!-- toc -->').allMatches(source).length, 1);
    expect(source, isNot(contains('\n\n\n')));
  });

  testWidgets('Visueel: een pagina-einde wordt een lijn, geen foutblok', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('Voor.\n\n---\n\nNa.\n'));
    await tester.pumpWidget(harness(n));
    await tester.pumpAndSettle();

    // Zonder builder voor de `divider`-embed tekent Quill een RenderErrorBox
    // over het hele schrijfoppervlak.
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.byType(Divider), findsWidgets);
    // En de scheiding blijft `---`: de brug schrijft hem niet als `- - -` terug.
    expect(n.currentState.document!.source, contains('---'));
    expect(n.currentState.document!.source, isNot(contains('- - -')));
  });

  testWidgets('Visueel: een tabel invoegen landt ook op de cursor', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('Eerste alinea.\n\nTweede alinea.\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.byType(QuillEditor));
    await tester.pumpAndSettle();
    tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller
        .updateSelection(
          const TextSelection.collapsed(offset: 3),
          ChangeSource.local,
        );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tabel'));
    await tester.pumpAndSettle();

    // Niet alleen de inhoudsopgave: élke invoeging liep via de bron-cursor.
    final body = n.currentState.document!.body;
    expect(body.indexOf('|'), lessThan(body.indexOf('Tweede alinea.')));
  });

  testWidgets(
    'Invoegen → Afbeelding opent de carrousel, niet alleen Bladeren',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final n = DocumentNotifier()
        ..loadDocument(MarkdownDocument.parse('Tekst.'));
      await tester.pumpWidget(harness(n));
      await tester.pump();

      await tester.tap(find.text('Invoegen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afbeelding'));
      await tester.pump();
      // De scan/I/O van de carrousel; font-overflow in tests is cosmetisch.
      await pumpUntil(
        tester,
        () => find.byType(ImageCarouselPicker).evaluate().isNotEmpty,
        reason: 'de afbeeldingkiezer kwam niet op',
      );
      while (tester.takeException() != null) {}

      expect(find.byType(ImageCarouselPicker), findsOneWidget);
      expect(find.text('Afbeelding kiezen'), findsOneWidget);
    },
  );

  testWidgets(
    'documenteditor bedraadt de carrousel voor veilige deduplicatie',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final project = Directory.systemTemp.createTempSync('doc-image-dedupe');
      addTearDown(() => project.deleteSync(recursive: true));
      final oldPath = p.join(project.path, 'images', 'kopie.png');
      final keeper = p.join(project.path, 'images', 'behouden.png');
      final n = DocumentNotifier()
        ..loadDocument(
          MarkdownDocument.parse('![Foto](images/kopie.png)'),
          projectPath: project.path,
        );
      await tester.pumpWidget(harness(n));
      await tester.pump();

      await tester.tap(find.text('Invoegen'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Afbeelding'));
      await pumpUntil(
        tester,
        () => find.byType(ImageCarouselPicker).evaluate().isNotEmpty,
        reason: 'de afbeeldingkiezer kwam niet op',
      );
      while (tester.takeException() != null) {}

      final picker = tester.widget<ImageCarouselPicker>(
        find.byType(ImageCarouselPicker),
      );
      expect(picker.usageOf, isNotNull);
      expect(picker.onReplaceUsages, isNotNull);
      expect(oldPath, isNot(keeper));
    },
  );

  testWidgets(
    'opmaakknop Afbeelding opent de carrousel, dumpt geen placeholder',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final n = DocumentNotifier()
        ..loadDocument(MarkdownDocument.parse('video en meer tekst'));
      await tester.pumpWidget(harness(n));
      await openSource(tester);

      await tester.tap(find.byTooltip('Afbeelding'));
      await tester.pump();
      await pumpUntil(
        tester,
        () => find.byType(ImageCarouselPicker).evaluate().isNotEmpty,
        reason: 'de afbeeldingkiezer kwam niet op',
      );
      while (tester.takeException() != null) {}

      expect(find.byType(ImageCarouselPicker), findsOneWidget);
      expect(n.currentState.document!.source, 'video en meer tekst');
      expect(n.currentState.document!.source, isNot(contains('pad-of-url')));
    },
  );

  testWidgets('Overzicht: klik springt in Visueel; inklappen werkt', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('# Een\n\ntekst\n\n# Twee\n\nmeer\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    expect(find.text('OVERZICHT'), findsOneWidget);
    final outlineTwee = find.descendant(
      of: find.byKey(const Key('document-outline-rail')),
      matching: find.text('Twee'),
    );
    await tester.tap(outlineTwee);
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Overzicht inklappen'));
    await tester.pump();
    expect(find.text('OVERZICHT'), findsNothing);
    expect(find.byTooltip('Overzicht uitklappen'), findsOneWidget);
  });

  testWidgets('undo/redo-knoppen volgen canUndo/canRedo', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('a'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);
    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pump();

    expect(n.currentState.canUndo, isTrue);
    await tester.tap(find.byTooltip('Ongedaan maken'));
    await tester.pump();
    expect(n.currentState.document!.source, 'a');
    expect(n.currentState.canRedo, isTrue);

    await tester.tap(find.byTooltip('Opnieuw'));
    await tester.pump();
    expect(n.currentState.document!.source, 'ab');
  });

  testWidgets('⋮-menu in documentmodus biedt Instellingen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('x'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    expect(find.text('Instellingen'), findsOneWidget);
  });

  // Regressie (#1674): de Instellingen-knop in de documentwerkbalk opende het
  // presentatie-stijlprofieltabblad in plaats van iets relevants voor een
  // document. De fix opent op `appearance` (App-thema).
  testWidgets(
    'Instellingen vanuit documentwerkbalk opent op appearance, niet presentation',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse('x'));
      await tester.pumpWidget(harness(n));
      await tester.pump();

      await tester.tap(find.byTooltip('Meer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Instellingen'));
      // Geen pumpAndSettle: de dialoog heeft eigen timers die niet snel
      // settelen. De widget staat wel in de boom na een pump.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final dialog = tester.widget<SettingsDialog>(find.byType(SettingsDialog));
      expect(dialog.initialSection, SettingsSection.appearance);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'de opmaak-knoppenbalk in bron muteert de bron en stroomt naar de notifier',
    (tester) async {
      final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse(''));
      await tester.pumpWidget(harness(n));
      await openSource(tester);
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pump();

      await tester.tap(find.byTooltip('Vet'));
      await tester.pump();

      expect(n.currentState.document!.source, contains('**'));
      expect(n.currentState.isDirty, isTrue);
    },
  );

  testWidgets(
    'het palet zet hoofdstukafbrekingen in de bron, ongedaan te maken',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final n = DocumentNotifier()
        ..loadDocument(
          MarkdownDocument.parse(
            '---\ntheme: Zakelijk\n---\n\n'
            '# Een\n\nAlfa\n\n# Twee\n\nBeta\n',
          ),
        );
      await tester.pumpWidget(harness(n));
      await openSource(tester);

      await tester.tap(find.text('Invoegen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoofdstukken op nieuwe pagina'));
      await tester.pumpAndSettle();

      final source = n.currentState.document!.source;
      expect(source, contains('Alfa\n\n---\n\n# Twee'));
      // De frontmatter blijft staan: de bewerking raakt alleen de body.
      expect(source, startsWith('---\ntheme: Zakelijk\n---\n'));
      expect(
        find.text('Elk hoofdstuk begint nu op een nieuwe pagina'),
        findsOneWidget,
      );

      // Eén discrete stap in de geschiedenis: ongedaan maken brengt de bron
      // precies terug.
      expect(n.currentState.canUndo, isTrue);
      n.undo();
      expect(n.currentState.document!.source, isNot(contains('Alfa\n\n---')));
    },
  );

  testWidgets('een tweede keer toepassen verandert de bron niet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('# Een\n\nAlfa\n\n---\n\n# Twee\n'),
      );
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoofdstukken op nieuwe pagina'));
    await tester.pumpAndSettle();

    expect(n.currentState.document!.source, '# Een\n\nAlfa\n\n---\n\n# Twee\n');
    // Niets veranderd, dus ook geen bewerking in de geschiedenis — en de
    // melding zegt eerlijk dat het al zo stond.
    expect(n.currentState.isDirty, isFalse);
    expect(
      find.text('Elk hoofdstuk begon al op een nieuwe pagina'),
      findsOneWidget,
    );
  });

  testWidgets('kwaliteitscontrole toont bevindingen en springt naar de regel', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse(
          '<!-- ocideck:risks v1 id=hoofd method=fmea cols=id,failure,s_b -->\n'
          '| ID | Faalwijze | S b |\n'
          '|---|---|---|\n'
          '| R-1 | Sensor valt uit | 7 |\n'
          '| R-1 | Kabel breekt | 4 |\n',
        ),
      );
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.byTooltip('Risico-kwaliteitscontrole'));
    await tester.pumpAndSettle();

    // Een dubbel ID is een blokkerende fout met een 'Ga naar'-knop.
    expect(find.text('Blokkerende fouten'), findsOneWidget);
    expect(find.textContaining('R-1'), findsWidgets);
    await tester.tap(find.text('Ga naar'));
    await tester.pumpAndSettle();

    expect(find.text('Blokkerende fouten'), findsNothing);
  });

  testWidgets('presenteren opent direct, zonder aanwijsdialoog (#2743)', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse(
          '# Risico\n\n'
          '| ID | Faalwijze |\n'
          '|---|---|\n'
          '| R-1 | Sensor valt uit |\n',
        ),
      );
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.byTooltip('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Presenteer document…'));
    await tester.pumpAndSettle();

    // Geen aanwijsdialoog meer: de presentatie gaat direct open. Tabellen
    // staan alleen-lezen en worden per tabel bewerkbaar in de sessie (#2743).
    // De sessieroute zelf draait niet headless (wakelock/schermgrenzen), dus
    // blijft de toets op de afwezige aanwijzing en het ongemoeide document.
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(find.textContaining('Tabel 1'), findsNothing);
    expect(n.currentState.document!.source, contains('| R-1 |'));
  });

  /// Roekt een sneltoets aan via de [CallbackShortcuts]-binding, zoals de
  /// zoom-test hierboven: een toetsaanslag komt in een test niet bij
  /// `CallbackShortcuts` zonder focus in de boom.
  void invokeShortcut(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool meta = false,
    bool control = false,
  }) {
    for (final widget in tester.widgetList<CallbackShortcuts>(
      find.byType(CallbackShortcuts),
    )) {
      for (final entry in widget.bindings.entries) {
        final activator = entry.key;
        if (activator is SingleActivator &&
            activator.trigger == key &&
            activator.meta == meta &&
            activator.control == control) {
          entry.value();
          return;
        }
      }
    }
    fail('geen sneltoets gebonden aan ${key.keyLabel}');
  }

  for (final mode in ["Pagina's", 'Visueel']) {
    testWidgets('$mode: zoeken blijft staan en toont de treffer buiten beeld', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final source =
          '${List.generate(45, (i) => 'Alinea $i met veel gewone tekst. ').join('\n\n')}\n\nSlot met **zoekdoel** en een tweede zoekdoel.';
      final notifier = DocumentNotifier()
        ..loadDocument(MarkdownDocument.parse(source));
      await tester.pumpWidget(harness(notifier));
      await tester.pumpAndSettle();
      if (mode == "Pagina's") {
        await tester.tap(find.text("Pagina's"));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Zoeken'));
      await tester.pumpAndSettle();
      final query = find
          .descendant(
            of: find.byType(MarkdownFindBar),
            matching: find.byType(TextField),
          )
          .first;
      await tester.enterText(query, 'zoekdoel');
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(query).focusNode!.hasFocus, isTrue);
      expect(find.text('Treffer 1 van 2'), findsOneWidget);
      if (mode == "Pagina's") {
        expect(find.byType(PagedDocumentView), findsOneWidget);
        final scrollable = find
            .descendant(
              of: find.byType(PagedDocumentView),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first;
        final position = tester.state<ScrollableState>(scrollable).position;
        expect(position.pixels, greaterThan(100));
      } else {
        final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
        expect(quill.scrollController.offset, greaterThan(100));
        final plain = quill.controller.document.toPlainText();
        final selection = quill.controller.selection;
        expect(plain.substring(selection.start, selection.end), 'zoekdoel');
      }
      expect(notifier.currentState.document!.body, source);
      expect(notifier.currentState.isDirty, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Treffer 2 van 2'), findsOneWidget);
      expect(tester.widget<TextField>(query).focusNode!.hasFocus, isTrue);
      if (mode == "Pagina's") {
        await tester.tap(find.text('Visueel'));
        await tester.pumpAndSettle();
        final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
        final plain = quill.controller.document.toPlainText();
        expect(quill.controller.selection.start, plain.lastIndexOf('zoekdoel'));
        expect(quill.scrollController.offset, greaterThan(100));
        expect(find.text('Treffer 2 van 2'), findsOneWidget);
      }
    });
  }

  testWidgets('Visueel: twee tabeltreffers tonen elk hun eigen cel buiten beeld', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final source =
        '${List.filled(40, 'Gewone alinea.').join('\n\n')}\n\n| Kolom |\n| --- |\n| kat |\n| een tweede kat |';
    final notifier = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(harness(notifier));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Zoeken'));
    await tester.pumpAndSettle();
    final query = find
        .descendant(
          of: find.byType(MarkdownFindBar),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(query, 'kat');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final first = tester.getRect(
      find.byKey(const Key('document-search-highlight')).first,
    );
    expect(
      first.center.dy,
      inInclusiveRange(250, 780),
      reason:
          'scroll=${tester.widget<QuillEditor>(find.byType(QuillEditor)).scrollController.offset}, max=${tester.widget<QuillEditor>(find.byType(QuillEditor)).scrollController.position.maxScrollExtent}',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final second = tester.getRect(
      find.byKey(const Key('document-search-highlight')).first,
    );
    expect(second.center.dy, inInclusiveRange(250, 780));
    expect(second, isNot(first));
    expect(find.text('Treffer 2 van 2'), findsOneWidget);
    expect(tester.widget<TextField>(query).focusNode!.hasFocus, isTrue);
    expect(notifier.currentState.document!.body, source);
    expect(notifier.currentState.isDirty, isFalse);
  });

  testWidgets('Bron: zoeken telt matches en Volgende springt', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('alpha beta alpha gamma'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.byTooltip('Zoeken'));
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFindBar), findsOneWidget);

    final queryField = find
        .descendant(
          of: find.byType(MarkdownFindBar),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(queryField, 'alpha');
    await tester.pumpAndSettle();

    // Twee treffers, de eerste geselecteerd: "1 / 2".
    expect(find.text('Treffer 1 van 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Volgende'));
    await tester.pumpAndSettle();
    expect(find.text('Treffer 1 van 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Volgende'));
    await tester.pumpAndSettle();
    expect(find.text('Treffer 2 van 2'), findsOneWidget);

    // Terug naar de eerste.
    await tester.tap(find.byTooltip('Vorige'));
    await tester.pumpAndSettle();
    expect(find.text('Treffer 1 van 2'), findsOneWidget);
  });

  testWidgets('Bron: Ctrl+F opent de zoekbalk', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('een twee drie'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    expect(find.byType(MarkdownFindBar), findsNothing);
    invokeShortcut(tester, LogicalKeyboardKey.keyF, control: true);
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFindBar), findsOneWidget);
  });

  testWidgets('Bron: Ctrl+H opent zoeken-en-vervangen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('een twee drie'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    invokeShortcut(tester, LogicalKeyboardKey.keyH, control: true);
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFindBar), findsOneWidget);
    // De vervangrij is open: de "Vervang alles"-knop staat er.
    expect(find.text('Vervang alles'), findsOneWidget);
  });

  testWidgets('macOS Ctrl+H opent vervangen via de fysieke H-toets', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('een twee drie'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);
    await tester.tap(find.byType(TextField).last);
    await tester.showKeyboard(find.byType(TextField).last);

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.controlLeft,
      physicalKey: PhysicalKeyboardKey.controlLeft,
      platform: 'macos',
    );
    await tester.sendKeyEvent(
      LogicalKeyboardKey.backspace,
      physicalKey: PhysicalKeyboardKey.backspace,
      platform: 'macos',
    );
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.controlLeft,
      physicalKey: PhysicalKeyboardKey.controlLeft,
      platform: 'macos',
    );
    debugDefaultTargetPlatformOverride = null;
    await tester.pumpAndSettle();

    expect(find.byType(MarkdownFindBar), findsOneWidget);
    expect(find.text('Vervang alles'), findsOneWidget);
    expect(n.currentState.document!.body, 'een twee drie');
  });

  testWidgets('een Ctrl+H-aanvraag buiten het schrijfvlak opent vervangen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('een twee drie'));
    await tester.pumpWidget(harness(n));
    await tester.pump();
    n.requestFind(showReplace: true);
    await tester.pumpAndSettle();

    expect(find.byType(MarkdownFindBar), findsOneWidget);
    expect(find.text('Vervang alles'), findsOneWidget);
  });

  testWidgets('Bron: Vervang alles vervangt elke treffer in de bron', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('kat hond kat muis kat'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    invokeShortcut(tester, LogicalKeyboardKey.keyH, control: true);
    await tester.pumpAndSettle();

    final fields = find.descendant(
      of: find.byType(MarkdownFindBar),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'kat');
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), 'vogel');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vervang alles'));
    await tester.pumpAndSettle();

    expect(n.currentState.document!.source, 'vogel hond vogel muis vogel');
  });

  testWidgets('Bron: Vervang vervangt alleen de huidige treffer', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('kat hond kat muis kat'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    invokeShortcut(tester, LogicalKeyboardKey.keyH, control: true);
    await tester.pumpAndSettle();

    final fields = find.descendant(
      of: find.byType(MarkdownFindBar),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'kat');
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), 'vogel');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vervang'));
    await tester.pumpAndSettle();

    // Alleen de eerste treffer is vervangen; de andere twee staan er nog.
    expect(n.currentState.document!.source, 'vogel hond kat muis kat');
  });

  testWidgets('Bron: Hoofdlettergevoelig onderscheidt KAT van kat', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('kat KAT kat'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.byTooltip('Zoeken'));
    await tester.pumpAndSettle();

    final queryField = find
        .descendant(
          of: find.byType(MarkdownFindBar),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(queryField, 'kat');
    await tester.pumpAndSettle();
    // Hoofdletterongevoelig: drie treffers.
    expect(find.text('Treffer 1 van 3'), findsOneWidget);

    // Aan zetten: alleen de twee kleine-lettervarianten.
    await tester.tap(
      find.descendant(
        of: find.byType(MarkdownFindBar),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Treffer 1 van 2'), findsOneWidget);
  });

  testWidgets('Visueel: zoeken telt matches op de bron', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('alpha beta alpha gamma'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // Standaard Visueel: de zoekbalk werkt daar ook.
    await tester.tap(find.byTooltip('Zoeken'));
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFindBar), findsOneWidget);

    final queryField = find
        .descendant(
          of: find.byType(MarkdownFindBar),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(queryField, 'alpha');
    await tester.pumpAndSettle();
    expect(find.text('Treffer 1 van 2'), findsOneWidget);

    // Volgende springt de Quill-cursor naar de tweede treffer zonder crash.
    await tester.tap(find.byTooltip('Volgende'));
    await tester.pumpAndSettle();
    expect(find.text('Treffer 1 van 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Volgende'));
    await tester.pumpAndSettle();
    expect(find.text('Treffer 2 van 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Visueel: Vervang alles schrijft door naar de notifier', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('kat hond kat'));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    invokeShortcut(tester, LogicalKeyboardKey.keyH, control: true);
    await tester.pumpAndSettle();

    final fields = find.descendant(
      of: find.byType(MarkdownFindBar),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'kat');
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), 'vogel');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vervang alles'));
    await tester.pumpAndSettle();

    expect(n.currentState.document!.source, contains('vogel'));
    expect(n.currentState.document!.source, isNot(contains('kat')));
  });

  testWidgets('Visueel: Vervang alles houdt de plek in het document vast', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final source = '${List.filled(60, 'kat regel').join('\n\n')}\n\nSlot.';
    final n = DocumentNotifier()..loadDocument(MarkdownDocument.parse(source));
    await tester.pumpWidget(harness(n));
    await tester.pump();

    var quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    quill.controller.updateSelection(
      TextSelection.collapsed(
        offset: quill.controller.document.toPlainText().indexOf('Slot'),
      ),
      ChangeSource.local,
    );
    await tester.pump();

    invokeShortcut(tester, LogicalKeyboardKey.keyH, control: true);
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(MarkdownFindBar),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.first, 'kat');
    await tester.enterText(fields.at(1), 'vogel');
    await tester.tap(find.text('Vervang alles'));
    await tester.pumpAndSettle();

    quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    final plain = quill.controller.document.toPlainText();
    expect(quill.controller.selection.baseOffset, plain.indexOf('Slot'));
  });

  testWidgets('Escape sluit de zoekbalk', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(MarkdownDocument.parse('alpha beta'));
    await tester.pumpWidget(harness(n));
    await openSource(tester);

    await tester.tap(find.byTooltip('Zoeken'));
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFindBar), findsOneWidget);

    // De zoekbalk vangt Escape zelf (de query-field heeft focus).
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(MarkdownFindBar), findsNothing);
  });

  testWidgets('Visueel: een spacer valt niet terug op ruwe markdown', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse(
          'Eerste alinea.\n\n<!-- spacer -->\n\nTweede alinea.\n',
        ),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    // De regressie: `<!-- spacer -->` is HTML-commentaar — zonder de
    // uitzondering wierp de visuele modus het hele document terug op brontekst.
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.textContaining('Bronmodus beschermt opmaak'), findsNothing);
    // En de embed toont zijn aanduiding, geen letterlijke marker.
    expect(find.text('Extra ruimte'), findsOneWidget);
    expect(find.textContaining('<!-- spacer -->'), findsNothing);
  });

  testWidgets('Visueel: Extra ruimte invoegen landt op de cursor', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('Eerste alinea.\n\nTweede alinea.\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pump();

    await tester.tap(find.byType(QuillEditor));
    await tester.pumpAndSettle();
    tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller
        .updateSelection(
          const TextSelection.collapsed(offset: 12),
          ChangeSource.local,
        );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Invoegen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Extra ruimte'));
    await tester.pumpAndSettle();

    final source = n.currentState.document!.source;
    expect(
      source,
      contains('Eerste alinea.\n\n<!-- spacer -->\n\nTweede alinea.'),
      reason: 'het blok hoort onder de regel van de cursor te landen',
    );
    expect(RegExp('<!-- spacer -->').allMatches(source).length, 1);
    expect(source, isNot(contains('\n\n\n')));
  });

  testWidgets('Visueel: Backspace haalt de spacer als \u00e9\u00e9n blok weg', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('Voor.\n\n<!-- spacer -->\n\nNa.\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pumpAndSettle();

    // De embed is \u00e9\u00e9n teken in het Quill-document: 'Voor.\n' is zes
    // tekens en de embed staat op offset 6. De caret hoort op offset 7 — het
    // einde van het embedblok — zodat Backspace het blok zelf weghaalt en niet
    // alleen de regeleinde erachter (waarmee 'Na.' aan de marker zou plakken).
    await tester.tap(find.byType(QuillEditor));
    await tester.pumpAndSettle();
    final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    quill.controller.updateSelection(
      const TextSelection.collapsed(offset: 7),
      ChangeSource.local,
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await pumpUntil(
      tester,
      () => !n.currentState.document!.source.contains('<!-- spacer -->'),
    );

    final source = n.currentState.document!.source;
    expect(source, isNot(contains('<!-- spacer -->')));
    expect(source, contains('Voor.'));
    expect(source, contains('Na.'));
  });

  testWidgets('Visueel: Undo zet een weggehaalde spacer terug', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final n = DocumentNotifier()
      ..loadDocument(
        MarkdownDocument.parse('Voor.\n\n<!-- spacer -->\n\nNa.\n'),
      );
    await tester.pumpWidget(harness(n));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(QuillEditor));
    await tester.pumpAndSettle();
    final quill = tester.widget<QuillEditor>(find.byType(QuillEditor));
    quill.controller.updateSelection(
      const TextSelection.collapsed(offset: 7),
      ChangeSource.local,
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await pumpUntil(
      tester,
      () => !n.currentState.document!.source.contains('<!-- spacer -->'),
    );

    n.undo();
    await pumpUntil(
      tester,
      () => n.currentState.document!.source.contains('<!-- spacer -->'),
    );
    expect(n.currentState.document!.source, contains('<!-- spacer -->'));
  });
}
