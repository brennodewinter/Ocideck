import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart' as ui;
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/marp_style.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/services/image_service.dart';
import 'package:ocideck/services/markdown_service.dart';
import 'package:ocideck/services/style_font_store.dart';
import 'package:ocideck/widgets/slides/slide_preview.dart';
import 'package:path/path.dart' as p;

/// Genoeg PNG-magic-bytes om de signature-check te halen; de inhoud erna doet
/// er voor het in- en uitpakken niet toe.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  1, 2, 3, 4, 5, 6, 7, 8,
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late FileService file;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ocideck_style_profile_test');
    file = FileService(
      MarkdownService(),
      ImageService(),
      () => const ThemeProfile(),
      saveDestination: ({dialogTitle, fileName, initialDirectory}) async =>
          p.join(tmp.path, fileName!),
    );
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Map<String, Object?> envelopeOf(Uint8List bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;

  Uint8List envelopeBytes(Map<String, Object?> envelope) =>
      Uint8List.fromList(utf8.encode(jsonEncode(envelope)));

  testWidgets('een ingesloten afsluitbeeld wordt zonder projectmap getoond', (
    tester,
  ) async {
    final png = img.encodePng(img.Image(width: 4, height: 2));
    final encoded = base64Encode(png);
    final slide = Slide.create(SlideType.freeMarkdown).copyWith(
      customMarkdown:
          '# Einde\n\n![Afsluitbeeld](data:image/png;base64,$encoded)',
    );
    await tester.pumpWidget(
      ui.MaterialApp(
        home: ui.Center(
          child: ui.SizedBox(
            width: 720,
            child: SlidePreviewWidget(
              slide: slide,
              themeProfile: const ThemeProfile(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is ui.Image && widget.semanticLabel == 'Afsluitbeeld',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('diagnostiek verraadt geen Windows-bronpad', () async {
    final profile = const ThemeProfile(
      closingSlideEnabled: true,
      closingSlideMarkdown: r'![Oud beeld](C:\Users\private\one.png)',
    );
    final built = await file.buildStyleProfileBytes(profile);
    expect(utf8.decode(built.bytes), isNot(contains('private')));
    expect(built.assetIssues.single.detail, 'one.png');
  });

  test(
    'een verdwenen ingesteld logo meldt de reden voor het opslaan',
    () async {
      final style = ThemeProfile(
        name: 'RET',
        logoPath: p.join(tmp.path, 'lost.png'),
      );
      final result = await file.exportStyleProfile(
        style,
        confirmPartial: (issues) async {
          expect(issues, [
            (
              part: StyleAssetPart.logo,
              reason: StyleAssetReason.unavailable,
              detail: null,
            ),
          ]);
          return false;
        },
      );
      expect(result.saved, isFalse);
      expect(File(p.join(tmp.path, 'RET.ocideckstyle')).existsSync(), isFalse);
      final empty = await file.buildStyleProfileBytes(
        const ThemeProfile(name: 'RET'),
      );
      expect(empty.assetIssues, isEmpty);
    },
  );

  test(
    'de combinatie van twee logo’s meldt het donkere logo boven de exportgrens',
    () async {
      final bytes = Uint8List(7 * 1024 * 1024)..setRange(0, _png.length, _png);
      final light = File(p.join(tmp.path, 'light.png'))
        ..writeAsBytesSync(bytes);
      final dark = File(p.join(tmp.path, 'dark.png'))..writeAsBytesSync(bytes);
      final built = await file.buildStyleProfileBytes(
        ThemeProfile(logoPath: light.path, logoDarkPath: dark.path),
      );
      expect(
        built.bytes.length,
        lessThanOrEqualTo(FileService.maxStyleProfileBytes),
      );
      expect(built.logoOmitted, isTrue);
      expect(
        built.assetIssues,
        contains((
          part: StyleAssetPart.logoDark,
          reason: StyleAssetReason.tooLarge,
          detail: null,
        )),
      );
      final incoming = await file.importStyleProfileBytes(
        built.bytes,
        logoBaseDir: tmp,
      );
      expect(incoming.profile!.logoDarkPath, isNull);
      expect(incoming.assetIssues, built.assetIssues);
    },
  );

  test(
    'absolute en projectrelatieve afsluitbeelden reizen zonder bronpad',
    () async {
      final origin = Directory(p.join(tmp.path, 'origin'))..createSync();
      final first = File(p.join(origin.path, 'one.png'))
        ..writeAsBytesSync(_png);
      File(p.join(origin.path, 'two.png')).writeAsBytesSync(_png);
      final profile = ThemeProfile(
        closingSlideEnabled: true,
        closingSlideMarkdown:
            '# Einde\n\n![Eerste](<${first.path}>)\n\n![Tweede](two.png)',
      );
      final bytes = await file.buildStyleProfileBytes(
        profile,
        projectPath: origin.path,
      );
      origin.deleteSync(recursive: true);
      final stored = utf8.decode(bytes.bytes);
      expect(stored, isNot(contains(origin.path)));
      expect(stored, isNot(contains('two.png')));
      expect(bytes.assetIssues, isEmpty);
      final imported = await file.importStyleProfileBytes(
        bytes.bytes,
        logoBaseDir: tmp,
      );
      final encoded = base64Encode(_png);
      expect(imported.profile!.closingSlideEnabled, isTrue);
      expect(
        imported.profile!.closingSlideMarkdown,
        '# Einde\n\n![Eerste](data:image/png;base64,$encoded)\n\n![Tweede](data:image/png;base64,$encoded)',
      );
    },
  );

  test(
    'eigen bodyletter en kopletter worden meegenomen en lokaal geladen',
    () async {
      final body = StyleFontFamily('Proef Body', [
        File('assets/fonts/Roboto-Variable.ttf').readAsBytesSync(),
      ]);
      final heading = StyleFontFamily('Proef Heading', [
        File('assets/fonts/Inter-Variable.ttf').readAsBytesSync(),
      ]);
      final bodyAlias = await registerStyleFontFamily(body, baseDir: tmp);
      final headingAlias = await registerStyleFontFamily(heading, baseDir: tmp);
      expect(bodyAlias, body.alias);
      expect(headingAlias, heading.alias);
      final package = await file.buildStyleProfileBytes(
        ThemeProfile(
          fontFamily: bodyAlias!,
          documentHeadingFontFamily: headingAlias,
        ),
      );
      final receiver = Directory(p.join(tmp.path, 'receiver'))..createSync();
      final incoming = await file.importStyleProfileBytes(
        package.bytes,
        logoBaseDir: receiver,
      );
      expect(incoming.assetIssues, isEmpty);
      expect(incoming.profile!.fontFamily, body.alias);
      expect(
        incoming.profile!.effectiveDocumentHeadingFontFamily,
        heading.alias,
      );
      expect(incoming.profile!.exportFontFamily, body.name);
      expect(incoming.profile!.exportDocumentHeadingFontFamily, heading.name);
      expect(
        Directory(p.join(receiver.path, 'style_fonts')).listSync(),
        hasLength(2),
      );
    },
  );

  test(
    'de ingebouwde Rijkshuisstijl behoudt alle profielinstellingen',
    () async {
      const original = ThemeProfile.middenlogoAfgerondeHoek;
      final export = await file.exportStyleProfile(original);
      expect(export.saved, isTrue);
      expect(export.logoOmitted, isFalse);

      final bytes = await File(
        p.join(tmp.path, 'Rijkshuisstijl.ocideckstyle'),
      ).readAsBytes();
      final imported = await file.importStyleProfileBytes(
        bytes,
        logoBaseDir: tmp,
      );
      expect(imported.failure, isNull);
      final profile = imported.profile!;
      expect(profile.toJson(), original.toJson());
      expect(profile.fontFamily, 'Verdana');
      expect(profile.exportFontFamily, 'RijksoverheidSansText');
      expect(
        profile.exportDocumentHeadingFontFamily,
        'RijksoverheidSansHeading',
      );
      expect(profile.logoPosition, 'top-center');
      expect(profile.documentLogoPosition, 'top-center');
      expect(profile.allowsSlideLogo(1, 3), isTrue);
      expect(profile.allowsSlideLogo(2, 3), isFalse);
      expect(profile.allowsSlideLogo(3, 3), isTrue);
      expect(profile.slideRoundedPanel, isTrue);
    },
  );

  test(
    'een aangepaste Rijkshuisstijl reist met instellingen en afbeeldingen',
    () async {
      final sources = Directory(p.join(tmp.path, 'bron'))..createSync();
      File writeImage(String name, int width) => File(
        p.join(sources.path, '$name.png'),
      )..writeAsBytesSync(img.encodePng(img.Image(width: width, height: 2)));
      final logo = writeImage('logo', 1);
      final darkLogo = writeImage('donker', 2);
      final documentLogo = writeImage('document', 3);
      final brandStrip = writeImage('merkstrook', 4);
      final titleBackground = writeImage('titel', 5);
      final contentBackground = writeImage('inhoud', 6);
      final original = ThemeProfile.middenlogoAfgerondeHoek.copyWith(
        name: 'Eigen Rijkshuisstijl',
        fontFamily: 'RijksoverheidSansText',
        documentHeadingFontFamily: 'RijksoverheidSansHeading',
        documentHeaderText: 'Documentkop',
        documentFooterText: 'Vertrouwelijk',
        documentLogoSize: 136,
        slideLogoAnchorX: 0.62,
        logoPath: logo.path,
        logoDarkPath: darkLogo.path,
        documentLogoPath: documentLogo.path,
        brandStripPath: brandStrip.path,
        brandStripHeight: 0.15,
        titleSubtitleInBrandStrip: true,
        slideBackgroundImages: {
          'title': titleBackground.path,
          'content': contentBackground.path,
        },
        closingSlideEnabled: true,
        closingSlideMarkdown: '# Vragen?',
      );
      final sourceBytes = {
        for (final image in [
          logo,
          darkLogo,
          documentLogo,
          brandStrip,
          titleBackground,
          contentBackground,
        ])
          image.path: await image.readAsBytes(),
      };
      final export = await file.exportStyleProfile(original);
      expect(export.saved, isTrue);
      expect(export.logoOmitted, isFalse);
      final target = File(
        p.join(tmp.path, 'Eigen_Rijkshuisstijl.ocideckstyle'),
      );
      final bytes = await target.readAsBytes();
      final serialized = utf8.decode(bytes);
      for (final sourcePath in sourceBytes.keys) {
        expect(serialized, isNot(contains(jsonEncode(sourcePath))));
      }
      await sources.delete(recursive: true);

      final receiver = FileService(
        MarkdownService(),
        ImageService(),
        () => const ThemeProfile(),
      );
      final support = Directory(p.join(tmp.path, 'ontvanger'));
      final result = await receiver.importStyleProfileBytes(
        bytes,
        logoBaseDir: support,
      );
      expect(result.failure, isNull);
      expect(result.logoOmitted, isFalse);
      final imported = result.profile!;
      final restoredPaths = {
        logo.path: imported.logoPath,
        darkLogo.path: imported.logoDarkPath,
        documentLogo.path: imported.documentLogoPath,
        brandStrip.path: imported.brandStripPath,
        titleBackground.path: imported.slideBackgroundImages['title'],
        contentBackground.path: imported.slideBackgroundImages['content'],
      };
      for (final MapEntry(key: source, value: restored)
          in restoredPaths.entries) {
        expect(restored, isNotNull, reason: source);
        expect(p.dirname(restored!), p.join(support.path, 'style_logos'));
        expect(await File(restored).readAsBytes(), sourceBytes[source]);
      }
      // Na herstel wijzen de afbeeldingsvelden naar nieuwe lokale bestanden.
      final comparable = imported.copyWith(
        logoPath: original.logoPath,
        logoDarkPath: original.logoDarkPath,
        documentLogoPath: original.documentLogoPath,
        brandStripPath: original.brandStripPath,
        slideBackgroundImages: original.slideBackgroundImages,
      );
      expect(comparable.toJson(), original.toJson());
    },
  );

  test('stijlprofiel hergebruikt en verpakt twee dia-achtergronden', () async {
    final titleImage = File(p.join(tmp.path, 'title.png'))
      ..writeAsBytesSync(_png);
    final contentBytes = Uint8List.fromList([..._png, 9]);
    final contentImage = File(p.join(tmp.path, 'content.png'))
      ..writeAsBytesSync(contentBytes);
    final original = ThemeProfile(
      name: 'Huisstijl',
      accentColor: '#4472C4',
      titleTextColor: '#1B2E54',
      slideBackgroundImages: {
        'title': titleImage.path,
        'content': contentImage.path,
      },
    );
    final built = await file.buildStyleProfileBytes(original);
    expect(built.logoOmitted, isFalse);
    expect(utf8.decode(built.bytes), isNot(contains(tmp.path)));

    final result = await file.importStyleProfileBytes(
      built.bytes,
      logoBaseDir: tmp,
    );
    final profile = result.profile!;
    expect(profile.accentColor, '#4472C4');
    expect(profile.titleTextColor, '#1B2E54');
    expect(
      File(profile.slideBackgroundImage(title: true)!).readAsBytesSync(),
      _png,
    );
    expect(
      File(profile.slideBackgroundImage(title: false)!).readAsBytesSync(),
      contentBytes,
    );

    final deck = Deck(
      title: 'Nieuw',
      themeProfile: profile,
      slides: [
        Slide.create(SlideType.title),
        Slide.create(SlideType.bullets),
        Slide.create(
          SlideType.bullets,
        ).copyWith(marpStyle: const MarpStyle(backgroundImage: 'none')),
      ],
    );
    final md = MarkdownService();
    final export = md.parseDeck(md.generateDeck(deck, forExport: true))!;
    expect(export.slides.map((slide) => slide.marpStyle.backgroundImage), [
      marpAssetUrl(profile.slideBackgroundImages['title']!),
      marpAssetUrl(profile.slideBackgroundImages['content']!),
      'none',
    ]);
    final members = await file.buildPackageMembers(deck);
    final carried = ThemeProfile.fromJson(
      Map<String, Object?>.from(
        jsonDecode(utf8.decode(members['ocideck-style.json']!)) as Map,
      ),
    );
    expect(members[carried.slideBackgroundImages['title']], _png);
    expect(members[carried.slideBackgroundImages['content']], contentBytes);
    final project = Directory(p.join(tmp.path, 'project'))..createSync();
    final path = p.join(project.path, 'deck.md');
    final saved = await file.saveDeck(deck, path);
    expect(
      saved.themeProfile.slideBackgroundImages.values,
      everyElement(startsWith('logos/')),
    );
    final opened = (await file.openDeck(path))!;
    for (final slot in ThemeProfile.slideBackgroundSlots) {
      final image = opened.themeProfile.slideBackgroundImages[slot]!;
      final landed = p.isAbsolute(image) ? image : p.join(project.path, image);
      expect(
        File(landed).readAsBytesSync(),
        slot == 'title' ? _png : contentBytes,
      );
    }
  });

  test(
    'een profiel zonder logo overleeft een export/import round-trip',
    () async {
      const profile = ThemeProfile(
        name: 'Mijn stijl',
        slideBackgroundColor: '#101010',
        textColor: '#FAFAFA',
        accentColor: '#FF8800',
        bulletMarker: BulletMarker.customSvg,
        customBulletSvg:
            '<svg viewBox="0 0 10 10" xmlns="http://www.w3.org/2000/svg">'
            '<path d="M0 0h10v10z"/></svg>',
        logoPosition: 'top-center',
        slideLogoCoverAndClosingOnly: true,
        slideRoundedPanel: true,
        documentLogoPosition: 'top-center',
        documentLogoSize: 224,
        fontFamily: 'Lokale Tekstletter',
        documentHeadingFontFamily: 'Lokale Kopletter',
        preferredFontFamily: 'Mijn Huisstijl Sans',
        preferredDocumentHeadingFontFamily: 'Mijn Huisstijl Kop',
        documentBandTextColor: '#F8FAFC',
        documentBandBackgroundColor: '#172033',
        footerText: 'Vertrouwelijk',
        footerShowPageNumbers: true,
        closingSlideEnabled: true,
        animationDurationMs: 1200,
        severityCriticalColor: '#AA0000',
      );

      final built = await file.buildStyleProfileBytes(profile);
      expect(built.logoOmitted, isFalse);

      final out = await file.importStyleProfileBytes(built.bytes);
      expect(out.failure, isNull);
      expect(envelopeOf(built.bytes)['version'], 1);
      expect(out.profile!.toJson(), profile.toJson());
    },
  );

  test(
    'het bestand is leesbaar geformatteerd (newlines en indentatie)',
    () async {
      final built = await file.buildStyleProfileBytes(const ThemeProfile());
      final text = utf8.decode(built.bytes);
      // Pretty-print: meerdere regels en 2-spatie indent — niet één regel.
      expect(text.contains('\n'), isTrue);
      expect(text.contains('  '), isTrue);
      // De round-trip blijft heel ondanks de witruimte.
      final out = await file.importStyleProfileBytes(built.bytes);
      expect(out.failure, isNull);
    },
  );

  test('het bestand draagt de marker en de formaatversie', () async {
    final built = await file.buildStyleProfileBytes(const ThemeProfile());
    final envelope = envelopeOf(built.bytes);
    expect(envelope['ocideck'], 'style-profile');
    expect(envelope['version'], 1);
    expect(envelope['profile'], isA<Map<String, Object?>>());
    expect(envelope.containsKey('logo'), isFalse);
  });

  test(
    'een eigen logo reist ingesloten mee en wordt bij import teruggezet',
    () async {
      final src = File(p.join(tmp.path, 'logo.png'))..writeAsBytesSync(_png);
      final profile = const ThemeProfile(
        name: 'Met logo',
      ).copyWith(logoPath: src.path);

      final built = await file.buildStyleProfileBytes(profile);
      expect(built.logoOmitted, isFalse);

      // Het lokale pad lekt niet mee; de bytes wél.
      final envelope = envelopeOf(built.bytes);
      expect((envelope['profile']! as Map)['logoPath'], isNull);
      expect((envelope['logo']! as Map)['mime'], 'image/png');

      final out = await file.importStyleProfileBytes(
        built.bytes,
        logoBaseDir: tmp,
      );
      expect(out.failure, isNull);
      expect(out.logoOmitted, isFalse);

      final landed = out.profile!.logoPath!;
      expect(p.dirname(landed), p.join(tmp.path, 'style_logos'));
      expect(File(landed).readAsBytesSync(), _png);
      // Een verse kopie, niet het bronbestand.
      expect(landed, isNot(src.path));
    },
  );

  test('een ingebouwd asset:-logo blijft een verwijzing', () async {
    const profile = ThemeProfile(
      name: 'Ingebouwd',
      logoPath: 'asset:assets/images/librekat-logo.png',
    );

    final built = await file.buildStyleProfileBytes(profile);
    final envelope = envelopeOf(built.bytes);
    expect(
      (envelope['profile']! as Map)['logoPath'],
      'asset:assets/images/librekat-logo.png',
    );
    expect(envelope.containsKey('logo'), isFalse);

    final out = await file.importStyleProfileBytes(built.bytes);
    expect(out.profile!.logoPath, 'asset:assets/images/librekat-logo.png');
  });

  test(
    'een afwijkend documentlogo reist naast het gedeelde logo mee',
    () async {
      final presentation = File(p.join(tmp.path, 'presentatie.png'))
        ..writeAsBytesSync(_png);
      final document = File(p.join(tmp.path, 'document.png'))
        ..writeAsBytesSync(_png);
      final profile = ThemeProfile(
        name: 'Twee logo\'s',
        logoPath: presentation.path,
        documentLogoPath: document.path,
      );

      final built = await file.buildStyleProfileBytes(profile);
      final envelope = envelopeOf(built.bytes);
      expect(envelope['logo'], isA<Map<String, Object?>>());
      expect(envelope['documentLogo'], isA<Map<String, Object?>>());
      final profileJson = envelope['profile']! as Map<String, Object?>;
      expect(profileJson['logoPath'], isNull);
      expect(profileJson['documentLogoPath'], isEmpty);

      final out = await file.importStyleProfileBytes(
        built.bytes,
        logoBaseDir: tmp,
      );
      expect(out.logoOmitted, isFalse);
      expect(File(out.profile!.logoPath!).readAsBytesSync(), _png);
      expect(File(out.profile!.documentLogoPath!).readAsBytesSync(), _png);
    },
  );

  test(
    'een verdwenen logobestand levert een profiel zonder logo plus een melding',
    () async {
      final profile = const ThemeProfile(
        name: 'Kapot logo',
      ).copyWith(logoPath: p.join(tmp.path, 'bestaat-niet.png'));

      final built = await file.buildStyleProfileBytes(profile);
      expect(built.logoOmitted, isTrue);

      final out = await file.importStyleProfileBytes(built.bytes);
      expect(out.failure, isNull);
      expect(out.profile!.logoPath, isNull);
    },
  );

  test(
    'een los logopad zonder ingesloten afbeelding wordt weggegooid',
    () async {
      // Een handgemaakt bestand dat naar de schijf van de afzender wijst.
      final bytes = envelopeBytes({
        'ocideck': 'style-profile',
        'version': 1,
        'profile': {
          'name': 'Vreemd',
          'logoPath': '/Users/iemand/geheim/logo.png',
        },
      });

      final out = await file.importStyleProfileBytes(bytes);
      expect(out.profile!.logoPath, isNull);
    },
  );

  test(
    'een logo-blok dat geen afbeelding is levert een profiel zonder logo',
    () async {
      final bytes = envelopeBytes({
        'ocideck': 'style-profile',
        'version': 1,
        'profile': {'name': 'Nep'},
        'logo': {
          'mime': 'image/png',
          'data': base64.encode([1, 2, 3, 4, 5, 6]),
        },
      });

      final out = await file.importStyleProfileBytes(bytes);
      expect(out.failure, isNull);
      expect(out.logoOmitted, isTrue);
      expect(out.profile!.logoPath, isNull);
    },
  );

  test('fromJson blijft de gehardende poort voor een vreemd bestand', () async {
    final bytes = envelopeBytes({
      'ocideck': 'style-profile',
      'version': 1,
      'profile': {
        'name': 'Kwaadaardig',
        'textColor': 'red}</style><style>body{display:none}',
        'fontFamily': 'ArialX; behavior:url(evil.htc)',
      },
    });

    final out = await file.importStyleProfileBytes(bytes);
    expect(out.profile!.textColor, '#222222');
    expect(out.profile!.fontFamily, 'Arial');
  });

  group('weigeringen', () {
    test('geen JSON', () async {
      final out = await file.importStyleProfileBytes(
        utf8.encode('geen json {{'),
      );
      expect(out.failure, StyleProfileImportFailure.invalid);
    });

    test('JSON zonder marker (bv. een willekeurig .json-bestand)', () async {
      final out = await file.importStyleProfileBytes(
        envelopeBytes({'name': 'Mijn stijl', 'textColor': '#FFFFFF'}),
      );
      expect(out.failure, StyleProfileImportFailure.invalid);
    });

    test('een nieuwere formaatversie', () async {
      final out = await file.importStyleProfileBytes(
        envelopeBytes({
          'ocideck': 'style-profile',
          'version': 4,
          'profile': {'name': 'Toekomst'},
        }),
      );
      expect(out.failure, StyleProfileImportFailure.unsupportedVersion);
    });

    test('een profiel dat geen object is', () async {
      final out = await file.importStyleProfileBytes(
        envelopeBytes({
          'ocideck': 'style-profile',
          'version': 1,
          'profile': 'nope',
        }),
      );
      expect(out.failure, StyleProfileImportFailure.invalid);
    });

    test('een leeg bestand', () async {
      final out = await file.importStyleProfileBytes(<int>[]);
      expect(out.failure, StyleProfileImportFailure.tooLarge);
    });

    test('een bestand boven de cap', () async {
      final out = await file.importStyleProfileBytes(
        Uint8List(FileService.maxStyleProfileBytes + 1),
      );
      expect(out.failure, StyleProfileImportFailure.tooLarge);
    });
  });
}
