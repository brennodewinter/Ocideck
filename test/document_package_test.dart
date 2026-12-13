import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/models/markdown_kind.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/services/web_asset_store.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/widgets/shell/dropped_files.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

final _image = Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 1, 2, 3]);

Uint8List _archive(Map<String, List<int>> members) {
  final archive = Archive();
  for (final entry in members.entries) {
    archive.add(ArchiveFile(entry.key, entry.value.length, entry.value));
  }
  return ZipEncoder().encodeBytes(archive);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late ProviderContainer container;
  late FileService files;
  late TabsNotifier tabs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('ocideckdoc-test-');
    container = ProviderContainer();
    files = container.read(fileServiceProvider);
    tabs = container.read(tabsProvider.notifier);
    final destination = Directory(p.join(root.path, 'ontvanger'))..createSync();
    await container
        .read(settingsProvider.notifier)
        .addLibrary('Ontvanger', destination.path);
  });

  tearDown(() {
    container.dispose();
    WebAssetStore.clear();
    root.deleteSync(recursive: true);
  });

  test(
    'opent een overgedragen document met bronopmaak, afbeeldingen en grafiek',
    () async {
      final sender = Directory(p.join(root.path, 'afzender'))..createSync();
      void add(String path, List<int> bytes) {
        final file = File(p.join(sender.path, path));
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync(bytes);
      }

      final otherImage = Uint8List.fromList([..._image, 4]);
      add('a/foto met spaties.png', _image);
      add('b/foto met spaties.png', otherImage);
      add('data/jaar.csv', utf8.encode('Jaar,Verkoop\n2026,12\n'));
      const frontMatter =
          '---\r\ntheme: eigen-stijl\r\npapersize: a5\r\n'
          'reference-location: document\r\n---\r\n';
      const source =
          '$frontMatter# Rapport\r\n\r\n![w:40%](<a/foto met spaties.png>)\r\n'
          '![dezelfde](a/foto met spaties.png)\r\n'
          '<img src="b/foto met spaties.png">\r\n'
          '![op afstand](https://example.org/foto.png)\r\n'
          '`![voorbeeld](geen-bestand.png)`\r\n\r\n'
          '```md\r\n![voorbeeld](ook-geen-bestand.png)\r\n```\r\n'
          '```chart\r\n{"type":"bar","source":"data/jaar.csv"}\r\n```';
      final original = MarkdownDocument.parse(source, hasUtf8Bom: true);
      final bytes = await buildDocumentPackageBytes(
        original,
        title: 'Rapport',
        projectPath: sender.path,
      );
      expect(original.source, source);
      sender.deleteSync(recursive: true);
      final zip = File(p.join(root.path, 'Rapport.ocideckdoc'))
        ..writeAsBytesSync(bytes);
      expect(droppedKind(zip.path), DroppedKind.deck);

      expect(await tabs.openFileByPath(zip.path), OpenResult.opened);
      final tab = tabs.currentState.current!;
      expect(tab.kind, MarkdownKind.document);
      final state = tab.documentNotifier!.currentState;
      final document = state.document!;
      expect(document.frontMatter, frontMatter);
      expect(document.hasUtf8Bom, isTrue);
      expect(document.body, contains('![w:40%](images/image-1.png)\r\n'));
      expect(document.body, contains('![dezelfde](images/image-1.png)'));
      expect(document.body, contains('<img src="images/image-2.png">'));
      expect(document.body, contains('https://example.org/foto.png'));
      expect(document.body, contains('`![voorbeeld](geen-bestand.png)`'));
      expect(document.body, contains('![voorbeeld](ook-geen-bestand.png)'));
      expect(document.body, contains('"Verkoop"'));
      expect(document.body, isNot(contains('data/jaar.csv')));
      expect(document.body.endsWith('```'), isTrue);
      final received = p.dirname(state.filePath!);
      expect(
        File(p.join(received, 'images', 'image-1.png')).readAsBytesSync(),
        _image,
      );
      expect(
        File(p.join(received, 'images', 'image-2.png')).readAsBytesSync(),
        otherImage,
      );
    },
  );

  test(
    'pakket uit browsergeheugen opent en kan opnieuw worden verpakt',
    () async {
      final image = WebAssetStore.put(_image, name: 'voorbeeld.png');
      final bytes = await buildDocumentPackageBytes(
        MarkdownDocument.parse('![foto]($image)'),
        title: 'Afbeelding',
      );
      WebAssetStore.clear();

      expect(
        await tabs.openDeckFromBytes(bytes, 'Afbeelding.ocideckdoc'),
        OpenResult.opened,
      );
      final tab = tabs.currentState.current!;
      expect(tab.kind, MarkdownKind.document);
      final state = tab.documentNotifier!.currentState;
      expect(state.filePath, isNull);
      final document = state.document!;
      expect(document.source, startsWith('![foto](mem:'));
      final reopened = await buildDocumentPackageBytes(
        document,
        title: 'Afbeelding',
      );
      final imageEntry = files
          .decodePackageEntries(reopened)!
          .singleWhere((entry) => entry.name == 'images/image-1.png');
      expect(imageEntry.bytes, _image);
    },
  );

  test(
    'weigert ontbrekend lokaal beeld bij het bouwen van het pakket',
    () async {
      await expectLater(
        buildDocumentPackageBytes(
          MarkdownDocument.parse('![foto](images/ontbreekt.png)'),
          title: 'Rapport',
          projectPath: root.path,
        ),
        throwsA(isA<DocumentPackageAssetUnavailable>()),
      );
    },
  );

  test(
    'weigert een onjuiste pakketversie, presentatiebron of ontbrekend beeld',
    () async {
      for (final (version, source) in [
        (2, '# Document'),
        (1, '---\nmarp: true\n---\n# Presentatie'),
        (1, '![foto](images/image-1.png)'),
      ]) {
        final bytes = _archive({
          documentPackageManifest: utf8.encode(
            jsonEncode({
              'format': 'ocideck-document',
              'version': version,
              'document': 'rapport.md',
            }),
          ),
          'rapport.md': utf8.encode(source),
        });
        expect(
          await tabs.openDeckFromBytes(bytes, 'Rapport.ocideckdoc'),
          OpenResult.unreadable,
        );
        final result = await files.importPackageBytesDetailed(
          bytes,
          p.join(root.path, 'ontvanger'),
          requireDocumentPackage: true,
        );
        expect(result.failure, ImportFailure.corrupt);
      }
      expect(tabs.currentState.current!.isOpen, isFalse);
    },
  );

  test('een documentextensie dwingt herkenning van het manifest af', () async {
    final legacy = _archive({'rapport.md': utf8.encode('# Rapport')});
    expect(
      await tabs.openDeckFromBytes(legacy, 'Rapport.ocideckdoc'),
      OpenResult.unreadable,
    );
    expect(
      await tabs.openDeckFromBytes(legacy, 'Rapport.ocideck'),
      OpenResult.opened,
    );
    expect(tabs.currentState.current!.kind, MarkdownKind.document);
  });
}
