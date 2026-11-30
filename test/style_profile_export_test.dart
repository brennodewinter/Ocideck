import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/marp_style.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/services/image_service.dart';
import 'package:ocideck/services/markdown_service.dart';
import 'package:path/path.dart' as p;

/// Genoeg PNG-magic-bytes om de signature-check te halen; de inhoud erna doet
/// er voor het in- en uitpakken niet toe.
final _png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  1, 2, 3, 4, 5, 6, 7, 8,
]);

void main() {
  late Directory tmp;
  late FileService file;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('ocideck_style_profile_test');
    file = FileService(
      MarkdownService(),
      ImageService(),
      () => const ThemeProfile(),
    );
  });

  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Map<String, Object?> envelopeOf(Uint8List bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;

  Uint8List envelopeBytes(Map<String, Object?> envelope) =>
      Uint8List.fromList(utf8.encode(jsonEncode(envelope)));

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
          'version': 3,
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
