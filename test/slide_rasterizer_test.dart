import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/deck.dart';
import 'package:ocideck/models/document_signature.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/models/timeline.dart';
import 'package:ocideck/services/export_service.dart';
import 'package:ocideck/services/mermaid_render_service.dart';
import 'package:ocideck/services/privacy/privacy_projection.dart';
import 'package:ocideck/services/slide_rasterizer.dart';
import 'package:ocideck/services/web_asset_store.dart';

import 'slide_fixtures.dart';

/// De rasterizer is de ENIGE renderweg naar PDF en PPTX — en naar "dia als
/// afbeelding kopiëren". Wat hier uitkomt is letterlijk het artefact dat de
/// klant in handen krijgt; de HTML-export loopt er langs (die krijgt markdown)
/// en raakt hem dus niet.
///
/// Deze tests roepen `rasterize` echt aan en kijken naar de bytes: aantal,
/// afmetingen, en dat er ook werkelijk iets ánders op dia 2 staat dan op dia 1.
/// Stil nul dia's teruggeven, tweemaal hetzelfde beeld capturen of een lege
/// buffer opleveren moet rood worden — dat zijn precies de manieren waarop een
/// export leeg bij de ontvanger aankomt zonder dat er iets klapt.

Deck _deck() => Deck(
  title: 'Pentestrapport',
  slides: [
    Slide.create(
      SlideType.title,
    ).copyWith(title: 'Beveiligingsonderzoek', subtitle: 'Eindrapportage'),
    Slide.create(SlideType.bullets).copyWith(
      title: 'Belangrijkste bevindingen',
      bullets: const [
        'Verouderde TLS-configuratie op de portal',
        'Sessiecookie zonder HttpOnly',
        'Geen snelheidsbegrenzing op het aanmeldformulier',
      ],
    ),
    Slide.create(SlideType.table).copyWith(
      title: 'Planning',
      tableRows: const [
        ['Fase', 'Start', 'Eind'],
        ['Verkenning', '2026-01-05', '2026-01-09'],
        ['Uitbuiting', '2026-01-12', '2026-01-16'],
      ],
    ),
    Slide.create(SlideType.quote).copyWith(
      title: 'Zonder bewijs is het een mening.',
      subtitle: 'De tester',
    ),
  ],
);

/// Pompt een gastboom en geeft een context terug met een root-[Overlay] — dat
/// is wat de rasterizer nodig heeft om zijn onzichtbare diahost in te hangen.
Future<BuildContext> _hostContext(WidgetTester tester) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) {
            captured = context;
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  await tester.pump();
  return captured;
}

/// Draait `rasterize` en pompt ondertussen frames.
///
/// Beide zijn nodig en geen van beide alleen is genoeg: het capturen
/// (`boundary.toImage`) is echt asynchroon werk en vraagt dus [runAsync], maar
/// de rasterizer wacht per dia op `endOfFrame` en die komt onder de testbinding
/// alleen als iemand pompt. Dus: de future starten, niet meteen afwachten, en
/// pompen tot hij klaar is. De lus is begrensd — blijft de rasterizer hangen,
/// dan valt de test om in plaats van de suite op te hangen.
Future<List<Uint8List>> _rasterize(
  WidgetTester tester,
  Deck deck, {
  int targetWidth = 640,
  void Function(int done, int total)? onProgress,
  void Function(String phase, int done, int total)? onStage,
  bool Function()? isCancelled,
  int maxExportBytes = kMaxRasterExportBytes,
  Duration frameTimeout = SlideRasterizer.frameTimeout,
  int framePumps = 900,
}) async {
  final context = await _hostContext(tester);
  final audience = PrivacyProjection.forAudience(deck);

  List<Uint8List>? result;
  Object? failure;
  await tester.runAsync(() async {
    unawaited(
      SlideRasterizer.rasterize(
        context: context,
        audience: audience,
        targetWidth: targetWidth,
        onProgress: onProgress,
        onStage: onStage,
        isCancelled: isCancelled,
        maxExportBytes: maxExportBytes,
        frameTimeout: frameTimeout,
      ).then(
        (value) => result = value,
        onError: (Object error) => failure = error,
      ),
    );
    for (var i = 0; i < framePumps && result == null && failure == null; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  });

  if (failure != null) fail('rasterize wierp: $failure');
  expect(
    result,
    isNotNull,
    reason:
        'rasterize werd niet klaar binnen de lus '
        '(pendingRenders=${MermaidRenderService.instance.pendingRenders})',
  );
  return result!;
}

/// Decodeert [png] echt — een lege of afgekapte buffer komt hier niet doorheen.
Future<({int width, int height, Uint8List rgba})> _decode(
  WidgetTester tester,
  Uint8List png,
) async {
  late ({int width, int height, Uint8List rgba}) out;
  await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    final rgba = await frame.image.toByteData(
      format: ui.ImageByteFormat.rawRgba,
    );
    out = (
      width: frame.image.width,
      height: frame.image.height,
      rgba: rgba!.buffer.asUint8List(),
    );
    frame.image.dispose();
    codec.dispose();
  });
  return out;
}

/// Schrijft een effen PNG van 64x64 naar [dir] en geeft het bestand terug.
Future<File> _writeSolidPng(Directory dir, String name, Color colour) async {
  final file = File('${dir.path}/$name');
  file.writeAsBytesSync(await _solidPngBytes(colour));
  return file;
}

Future<Uint8List> _solidPngBytes(Color colour) async {
  final recorder = ui.PictureRecorder();
  Canvas(
    recorder,
  ).drawRect(const Rect.fromLTWH(0, 0, 64, 64), Paint()..color = colour);
  final image = await recorder.endRecording().toImage(64, 64);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Een ingebedde handtekening-tekening, zoals het tekenvenster hem opslaat.
Future<String> _signatureDataUri() async {
  final bytes = await _solidPngBytes(const Color(0xFF102030));
  return 'data:image/png;base64,${base64Encode(bytes)}';
}

/// Of [colour] ergens in het beeld voorkomt (met wat speling voor schaling en
/// anti-aliasing).
bool _hasColourNear(
  ({int width, int height, Uint8List rgba}) img,
  Color colour, {
  int tolerance = 40,
}) {
  final wantR = (colour.r * 255).round();
  final wantG = (colour.g * 255).round();
  final wantB = (colour.b * 255).round();
  for (var i = 0; i + 3 < img.rgba.length; i += 4) {
    if ((img.rgba[i] - wantR).abs() <= tolerance &&
        (img.rgba[i + 1] - wantG).abs() <= tolerance &&
        (img.rgba[i + 2] - wantB).abs() <= tolerance &&
        img.rgba[i + 3] > 200) {
      return true;
    }
  }
  return false;
}

/// Hoeveel verschillende kleuren er in het beeld staan. Eén betekent: een
/// egale vlakte, dus niets getekend.
int _distinctColours(Uint8List rgba) {
  final seen = <int>{};
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    seen.add(
      (rgba[i] << 24) | (rgba[i + 1] << 16) | (rgba[i + 2] << 8) | rgba[i + 3],
    );
    if (seen.length > 8) break;
  }
  return seen.length;
}

void main() {
  testWidgets(
    'PDF export cost grows with the slide count',
    (tester) async {
      final temp = Directory.systemTemp.createTempSync(
        'slide-export-benchmark',
      );
      addTearDown(() => temp.deleteSync(recursive: true));
      var run = 0;
      Future<int> pdf(int count, int width) async {
        final deck = Deck(
          title: 'Slide export measurement',
          slides: [
            for (var i = 0; i < count; i++)
              Slide.create(SlideType.bullets).copyWith(
                title: 'Workshop page $i',
                bullets: const [
                  'Preparation',
                  'Review findings',
                  'Record actions',
                ],
              ),
          ],
        );
        final watch = Stopwatch()..start();
        final images = await _rasterize(
          tester,
          deck,
          targetWidth: width,
          framePumps: 24000,
        );
        expect(images, hasLength(count));
        final output = await tester.runAsync(
          () => ExportService().export(
            '${temp.path}/deck-${run++}.md',
            ExportFormat.pdf,
            images,
          ),
        );
        expect(output?.success, isTrue, reason: output?.error);
        expect(File(output!.outputPath!).lengthSync(), greaterThan(0));
        return watch.elapsedMicroseconds;
      }

      await pdf(4, 640);
      Future<int> twoSmall() async => await pdf(32, 640) + await pdf(32, 640);
      final ratios = <double>[];
      for (var i = 0; i < 3; i++) {
        final first = await (i.isEven ? twoSmall() : pdf(64, 640));
        final second = await (i.isEven ? pdf(64, 640) : twoSmall());
        ratios.add(i.isEven ? second / first : first / second);
      }
      ratios.sort();
      printOnFailure('PDF scale ratios: $ratios');
      expect(ratios[1], lessThan(1.6));

      final elapsed = await pdf(150, 1920);
      // Record a reproducible observation without a host-specific time limit.
      printOnFailure('PDF 150 slides at 1920px: ${elapsed ~/ 1000} ms');
      if (Platform.environment['OCIDECK_EXPORT_TIMINGS'] == '1') {
        stdout.writeln('PDF_SLIDES_150_MS=${elapsed ~/ 1000}');
      }
    },
    tags: 'benchmark',
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'een export boven het totaalbudget wordt vooraf geweigerd (#1047)',
    (tester) async {
      // De budgetweigering staat vóór het inhangen van de diahost en de
      // precache, dus bij een te krap budget wordt er geen enkele dia getekend
      // — dat is precies wat het piekgeheugen begrenst. We bewaken hier dus niet
      // dát de export eindigt, maar dát hij niets rendert.
      final context = await _hostContext(tester);
      final audience = PrivacyProjection.forAudience(_deck());
      final fasen = <String>[];
      Object? fout;
      await tester.runAsync(() async {
        try {
          await SlideRasterizer.rasterize(
            context: context,
            audience: audience,
            targetWidth: 640,
            onStage: (fase, _, _) => fasen.add(fase),
            maxExportBytes: 1024, // veel kleiner dan één capture
          );
        } catch (e) {
          fout = e;
        }
      });
      expect(fout, isA<RasterExportBudgetExceeded>());
      expect(
        fasen,
        isEmpty,
        reason: 'geen enkele dia mag gerenderd zijn bij een budgetweigering',
      );
    },
  );

  testWidgets('precies op het totaalbudget rendert de export nog (#1047)', (
    tester,
  ) async {
    final deck = _deck();
    // De schatting is een bovengrens: dia's × breedte × hoogte × 4 (16:9).
    final estimate = deck.slides.length * 640 * 360 * 4;
    final images = await _rasterize(tester, deck, maxExportBytes: estimate);
    expect(
      images,
      hasLength(deck.slides.length),
      reason: 'op de grens (niet erover) hoort de export gewoon door te gaan',
    );
  });

  testWidgets('levert per dia decodeerbare PNG-bytes in 16:9', (tester) async {
    final deck = _deck();
    final images = await _rasterize(tester, deck);

    expect(
      images.length,
      deck.slides.length,
      reason: 'elke dia hoort één afbeelding op te leveren',
    );

    for (var i = 0; i < images.length; i++) {
      final png = images[i];
      expect(png, isNotEmpty, reason: 'dia $i leverde een lege buffer');
      // PNG-magie: \x89PNG. Een willekeurige byte-brij komt hier niet langs.
      expect(png.sublist(0, 4), [
        0x89,
        0x50,
        0x4E,
        0x47,
      ], reason: 'dia $i is geen PNG');

      final img = await _decode(tester, png);
      expect(img.width, 640);
      expect(img.height, 360, reason: '16:9 hoort bij 640 breed 360 hoog');
      expect(
        _distinctColours(img.rgba),
        greaterThan(1),
        reason: 'dia $i is een egale vlakte — er is niets getekend',
      );
    }
  });

  testWidgets('elke dia krijgt zijn eigen beeld, niet steeds hetzelfde', (
    tester,
  ) async {
    final deck = _deck();
    final images = await _rasterize(tester, deck);
    // Eerst het aantal: met een lege lijst is "alles uniek" triviaal waar.
    expect(images, hasLength(deck.slides.length));

    // De rasterizer hangt één diahost op en wisselt de dia daarin om. Wisselt
    // hij niet (of capture hij vóór de herbouw), dan komen er N identieke
    // afbeeldingen uit en ziet niemand dat aan de bestandsgrootte.
    final unique = images.map(Object.hashAll).toSet();
    expect(
      unique.length,
      images.length,
      reason: 'vier verschillende diatypen mogen geen identiek beeld geven',
    );
  });

  testWidgets('de standaardbreedte is de gedocumenteerde 1920x1080', (
    tester,
  ) async {
    final deck = Deck(
      title: 'Eén dia',
      slides: [
        Slide.create(SlideType.title).copyWith(title: 'Volledige resolutie'),
      ],
    );

    late List<Uint8List> images;
    // targetWidth niet meegeven: dit toetst de standaardwaarde uit de API.
    final context = await _hostContext(tester);
    final audience = PrivacyProjection.forAudience(deck);
    await tester.runAsync(() async {
      List<Uint8List>? result;
      unawaited(
        SlideRasterizer.rasterize(
          context: context,
          audience: audience,
        ).then((value) => result = value),
      );
      for (var i = 0; i < 900 && result == null; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      images = result!;
    });

    final img = await _decode(tester, images.single);
    expect(img.width, 1920);
    expect(img.height, 1080);
  });

  testWidgets('meldt voortgang tot en met de laatste dia', (tester) async {
    final progress = <int>[];
    final stages = <String>{};
    final deck = _deck();

    final images = await _rasterize(
      tester,
      deck,
      onProgress: (done, _) => progress.add(done),
      onStage: (phase, _, _) => stages.add(phase),
    );

    expect(images.length, deck.slides.length);
    expect(progress, [
      for (var i = 1; i <= deck.slides.length; i++) i,
    ], reason: 'de voortgang loopt op van 1 tot het aantal dias');
    // De fasen die het exportvenster als tekst toont; valt er één weg, dan
    // blijft de gebruiker naar "renderen…" kijken zonder dat er iets beweegt.
    expect(stages, containsAll(['precache', 'prepare', 'render', 'done']));
  });

  testWidgets('afbreken stopt en ruimt de deels verzamelde renders op', (
    tester,
  ) async {
    final deck = _deck();
    var rendered = 0;

    final images = await _rasterize(
      tester,
      deck,
      onProgress: (done, _) => rendered = done,
      // Na de eerste dia vragen om te stoppen.
      isCancelled: () => rendered >= 1,
    );

    // Een afgebroken export laat niets rondslingeren: de partiële renders zijn
    // opgeruimd, dus de aanroeper krijgt een lege lijst i.p.v. gigabytes aan
    // half werk (#1047).
    expect(images, isEmpty);
  });

  testWidgets('een deck zonder dias levert niets op', (tester) async {
    final images = await _rasterize(tester, const Deck(title: 'Leeg'));
    expect(images, isEmpty);
  });

  // De beeldweg is de plek waar het één keer echt is misgegaan: de globale
  // beeldcache heeft een bescheiden budget, dus bij een deck met foto's werden
  // de eerste dia's uit de cache gegooid voordat de latere gecaptured waren en
  // verdween élke afbeelding na een handvol dia's. Vandaar dat het voorladen
  // hier ook echt door de rasterizer heen loopt, met bestanden op schijf.
  testWidgets('laadt dia-afbeeldingen en het logo voor en tekent ze', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('ocideck_raster');
    addTearDown(() => dir.deleteSync(recursive: true));

    late Deck deck;
    await tester.runAsync(() async {
      await _writeSolidPng(dir, 'foto.png', const Color(0xFFE10000));
      await _writeSolidPng(dir, 'logo.png', const Color(0xFF00A0FF));
      deck = Deck(
        title: 'Met beeld',
        projectPath: dir.path,
        themeProfile: const ThemeProfile(logoPath: 'logo.png', logoSize: 48),
        // Een tekening als handtekening: een ingebedde data-URI, dus geen
        // bestandspad. Die gaat via een eigen tak door het voorladen.
        signature: DocumentSignature(
          name: 'A. Tester',
          role: 'Onderzoeker',
          imagePath: await _signatureDataUri(),
        ),
        slides: [
          Slide.create(SlideType.image).copyWith(
            title: 'Bewijsmateriaal',
            imagePath: 'foto.png',
            imageCaption: 'Schermafdruk van de portal',
          ),
          Slide.create(SlideType.bullets).copyWith(
            title: 'Toelichting',
            bullets: const ['De afdruk hierboven hoort bij bevinding 1'],
          ),
        ],
      );
    });

    final images = await _rasterize(tester, deck, targetWidth: 640);
    expect(images, hasLength(2));

    final withPhoto = await _decode(tester, images.first);
    expect(withPhoto.width, 640);
    expect(withPhoto.height, 360);
    expect(
      _hasColourNear(withPhoto, const Color(0xFFE10000)),
      isTrue,
      reason:
          'de dia-afbeelding staat niet in het raster — precies het geval '
          'waarin de export leeg oogt zonder dat er iets klapt',
    );
    expect(
      _hasColourNear(withPhoto, const Color(0xFF00A0FF)),
      isTrue,
      reason: 'het logo uit het stijlprofiel ontbreekt in het raster',
    );
  });

  testWidgets('laadt de merkstrook voor en tekent haar in de export', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('ocideck_raster_brand');
    addTearDown(() => dir.deleteSync(recursive: true));

    late Deck deck;
    await tester.runAsync(() async {
      await _writeSolidPng(dir, 'logo.png', const Color(0xFF00A0FF));
      await _writeSolidPng(dir, 'merkstrook.png', const Color(0xFFFF8A00));
      deck = Deck(
        title: 'Met merkstrook',
        projectPath: dir.path,
        themeProfile: const ThemeProfile(
          logoPath: 'logo.png',
          brandStripPath: 'merkstrook.png',
          brandStripHeight: 0.13,
          titleSubtitleInBrandStrip: true,
        ),
        slides: [
          Slide.create(SlideType.title).copyWith(
            title: 'Opening',
            subtitle: 'Naamregel',
            customMarkdown: '16 mei 2025',
          ),
        ],
      );
    });

    var precacheTotal = 0;
    final images = await _rasterize(
      tester,
      deck,
      targetWidth: 640,
      onStage: (phase, _, total) {
        if (phase == 'precache') precacheTotal = total;
      },
    );
    final raster = await _decode(tester, images.single);
    expect(precacheTotal, 2, reason: 'logo en merkstrook moeten beide laden');
    expect(
      _hasColourNear(raster, const Color(0xFFFF8A00)),
      isTrue,
      reason: 'de merkstrook ontbreekt in het PDF/PPTX-raster',
    );
  });

  // Een afbeelding in de vrije tekst moet net zo goed voorgeladen worden als
  // eentje in een afbeeldingsveld: zonder precache is hij nog niet gedecodeerd
  // wanneer het beeldje wordt vastgelegd, en staat er een leeg vak in de PDF.
  // Het voorladen meldt zijn totaal via onStage, dus dáár is te zien of hij
  // meegeteld is.
  testWidgets('laadt ook een afbeelding uit de vrije tekst voor', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('ocideck_raster_inline');
    addTearDown(() => dir.deleteSync(recursive: true));

    late Deck deck;
    await tester.runAsync(() async {
      await _writeSolidPng(dir, 'tekstfoto.png', const Color(0xFF7B1FA2));
      deck = Deck(
        title: 'Tekst met beeld',
        projectPath: dir.path,
        slides: [
          Slide.create(SlideType.freeMarkdown).copyWith(
            title: 'Verhaal',
            customMarkdown: 'Kijk:\n\n![w:400 de foto](tekstfoto.png)\n',
          ),
        ],
      );
    });

    var precacheTotal = 0;
    await _rasterize(
      tester,
      deck,
      targetWidth: 640,
      onStage: (phase, _, total) {
        if (phase == 'precache') precacheTotal = total;
      },
    );

    expect(
      precacheTotal,
      1,
      reason: 'de afbeelding uit de tekst hoort in het voorladen te zitten',
    );
  });

  // Twee paden die géén bestand op schijf zijn en die de gewone padresolutie
  // dus ongemoeid moet laten: een `mem:`-afbeelding (webversie, bytes in het
  // geheugen) en een `asset:`-logo (ingebouwd stijlprofiel). Gaat een van beide
  // toch door `resolveSlideAssetPath`, dan valt hij eruit als "buiten het
  // project" en rastert de dia zonder beeld.
  testWidgets('mem:- en asset:-paden overleven de padresolutie', (
    tester,
  ) async {
    addTearDown(() => WebAssetStore.retain(const {}));

    late Deck deck;
    await tester.runAsync(() async {
      final memPath = WebAssetStore.put(
        await _solidPngBytes(const Color(0xFF00C853)),
        name: 'geheugen.png',
      );
      deck = Deck(
        title: 'Zonder schijf',
        // Bewust géén projectPath: een mem:-pad hoort ook zonder project door
        // te komen.
        themeProfile: ThemeProfile.libreKat,
        slides: [
          Slide.create(
            SlideType.image,
          ).copyWith(title: 'Uit het geheugen', imagePath: memPath),
        ],
      );
    });

    final images = await _rasterize(tester, deck);
    final img = await _decode(tester, images.single);

    expect(
      _hasColourNear(img, const Color(0xFF00C853)),
      isTrue,
      reason: 'de mem:-afbeelding staat niet in het raster',
    );
  });

  testWidgets('opwarmframes leveren een PNG terwijl normale frames uitstaan', (
    tester,
  ) async {
    final context = await _hostContext(tester);
    final deck = _deck();
    final audience = PrivacyProjection.forAudience(
      deck.copyWith(slides: [deck.slides.first]),
    );

    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(ui.AppLifecycleState.hidden);
    List<Uint8List>? images;
    try {
      expect(binding.framesEnabled, isFalse);
      images = await tester.runAsync(
        () => SlideRasterizer.rasterize(
          context: context,
          audience: audience,
          targetWidth: 320,
          frameTimeout: const Duration(seconds: 2),
        ),
      );
    } finally {
      binding.handleAppLifecycleStateChanged(ui.AppLifecycleState.resumed);
    }

    expect(tester.takeException(), isNull);
    final image = await _decode(tester, images!.single);
    expect((image.width, image.height), (320, 180));
    expect(_distinctColours(image.rgba), greaterThan(1));
  });

  testWidgets('zonder frames geeft de export op, en meldt dát hij begon', (
    tester,
  ) async {
    // Pomp geen frames en laat de testdeadline verstrijken vóór de terugval.
    // De export moet ook zonder getekend frame voortgang en een fout melden.
    final context = await _hostContext(tester);
    final audience = PrivacyProjection.forAudience(_deck());

    final fasen = <String>[];
    Object? fout;
    await tester.runAsync(() async {
      try {
        await SlideRasterizer.rasterize(
          context: context,
          audience: audience,
          targetWidth: 320,
          onStage: (fase, _, _) => fasen.add(fase),
          frameTimeout: const Duration(milliseconds: 50),
        );
      } catch (e) {
        fout = e;
      }
    });

    expect(
      fout,
      isA<SlideRasterizerNoFrameException>(),
      reason:
          'zonder frames hoort de export te stoppen, niet te blijven wachten',
    );
    expect(
      fasen.first,
      'precache',
      reason:
          'de eerste melding moet vóór het eerste wachten komen, anders '
          'ziet de gebruiker bij een blokkade helemaal niets',
    );
    expect(
      '${fout!}',
      contains('venster'),
      reason:
          'de fout moet zeggen wat eraan scheelt, niet alleen dát het faalde',
    );
  });

  // #615: van de 24 slidetypes kwamen er negen door géén enkele exporttest —
  // section, twoBullets, twoImages, code, cockpit, question, timeline, finding
  // en signOff. Export is wat de gebruiker uit OciDeck meeneemt, en een type dat
  // als lege pagina rastert is een fout die de gebruiker als eerste ziet in
  // plaats van de suite. Uitputtend dus, over het enum, met dezelfde fixture die
  // de markdown-ronde-trip gebruikt: één lijst, want twee lijsten lopen uiteen.
  group('elk slidetype rastert iets', () {
    for (final type in SlideType.values) {
      testWidgets(type.name, (tester) async {
        final images = await _rasterize(
          tester,
          Deck(title: 'D', slides: [slideMetInhoud(type)]),
        );
        expect(images, hasLength(1));
        final img = await _decode(tester, images.single);
        expect(
          _distinctColours(img.rgba),
          greaterThan(1),
          reason:
              'een ${type.name}-dia rastert als een egale vlakte — dat is een '
              'lege pagina in de PDF en de PPTX',
        );
      });
    }
  });

  testWidgets('raster export includes the final event of a long timeline', (
    tester,
  ) async {
    Slide longTimeline(int currentIndex) =>
        Slide.create(SlideType.timeline).copyWith(
          title: 'Lange tijdlijn',
          bullets: [
            for (var i = 1; i <= 64; i++)
              '$i :: Gebeurtenis $i :: Toelichting $i',
          ],
          timelineLayout: TimelineLayout.vertical,
          timelineReveal: TimelineReveal.instant,
          timelineCurrentIndex: currentIndex,
        );

    final images = await _rasterize(
      tester,
      Deck(
        title: 'Tijdlijn',
        slides: [
          longTimeline(63),
          // Ongeldig wijst niets aan. Als export per ongeluk alleen het eerste
          // scrollvenster vangt, zijn deze twee dia's pixelgelijk omdat het
          // enige verschil — de markering op gebeurtenis 64 — buiten beeld is.
          longTimeline(99),
        ],
      ),
    );

    expect(images, hasLength(2));
    expect(
      images[0],
      isNot(orderedEquals(images[1])),
      reason:
          'de statische rasterroute moet gebeurtenis 64 tekenen, inclusief '
          'zijn huidige-puntmarkering',
    );
  });

  group('mermaid in de rasterexport (#2358)', () {
    // Een minimale SVG die `sanitizeMermaidSvg` ongemoeid laat (svg, rect,
    // viewBox en fill staan allemaal op de toelatingslijst) en die in het
    // gerasterde beeld aan één kleur te herkennen is — de bronfallback
    // (monospace brontekst op een licht vlak) bevat die kleur nooit.
    const markerSvg =
        '<svg viewBox="0 0 100 60"><rect width="100" height="60" '
        'fill="#FF00FF"/></svg>';
    const marker = Color(0xFFFF00FF);

    Deck mermaidDeck() => Deck(
      title: 'Met diagram',
      slides: [
        Slide.create(SlideType.title).copyWith(title: 'Eerste dia'),
        Slide.create(SlideType.freeMarkdown).copyWith(
          title: 'Flow',
          customMarkdown: '```mermaid\ngraph TD; A-->B\n```\n',
        ),
      ],
    );

    void resetRenderer() =>
        MermaidRenderService.instance.debugRenderOverride = null;

    testWidgets('rasteren wacht op de mermaid-eindtoestand', (tester) async {
      addTearDown(resetRenderer);
      // De render afronden staat onder controle van de test: pas als de poort
      // opengaat komt er een SVG. Zo is aantoonbaar dat de rasteraar wacht —
      // anders had hij de laad-indicator al vastgelegd.
      final gate = Completer<void>();
      MermaidRenderService.instance.debugRenderOverride = (_) async {
        await gate.future;
        return markerSvg;
      };

      try {
        final context = await _hostContext(tester);
        final audience = PrivacyProjection.forAudience(mermaidDeck());
        List<Uint8List>? result;
        Object? failure;
        final service = MermaidRenderService.instance;
        await tester.runAsync(() async {
          unawaited(
            SlideRasterizer.rasterize(
              context: context,
              audience: audience,
              targetWidth: 640,
            ).then((v) => result = v, onError: (Object e) => failure = e),
          );
          // Pompt frames tot de render daadwerkelijk loopt — geen klokgok:
          // de poort houdt de render dicht tot de test hem zelf opent.
          for (
            var i = 0;
            i < 400 &&
                service.pendingRenders == 0 &&
                result == null &&
                failure == null;
            i++
          ) {
            await tester.pump(const Duration(milliseconds: 16));
            await pumpEventQueue();
          }
          expect(
            service.pendingRenders,
            greaterThan(0),
            reason: 'de rasteraar bereikte de mermaid-dia nooit',
          );
          // Een handvol frames verder mag de export nog niet klaar zijn: de
          // capture mag pas na de eindtoestand vallen.
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            await pumpEventQueue();
          }
          expect(
            result,
            isNull,
            reason:
                'de export afronden terwijl de render nog liep betekent dat de '
                'laad-indicator werd vastgelegd',
          );

          gate.complete();
          for (var i = 0; i < 900 && result == null && failure == null; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            await pumpEventQueue();
          }
        });
        if (failure != null) fail('rasterize wierp: $failure');
        expect(result, hasLength(2));
        final img = await _decode(tester, result![1]);
        expect(
          _hasColourNear(img, marker, tolerance: 2),
          isTrue,
          reason:
              'de raster van de mermaid-dia moet het diagram bevatten, niet de '
              'laad-indicator of de bronfallback',
        );
      } finally {
        if (!gate.isCompleted) gate.complete();
        // Ruim op zolang de fake testzone nog gepompt kan worden.
        await tester.pump();
        resetRenderer();
        expect(MermaidRenderService.instance.pendingRenders, 0);
      }
    });

    testWidgets('een falende mermaid-render blokkeert de export niet', (
      tester,
    ) async {
      addTearDown(resetRenderer);
      var renderCalls = 0;
      MermaidRenderService.instance.debugRenderOverride = (_) async {
        renderCalls++;
        return null;
      };

      final images = await _rasterize(tester, mermaidDeck());

      expect(images, hasLength(2));
      expect(renderCalls, greaterThan(0));
      final img = await _decode(tester, images[1]);
      expect(
        _distinctColours(img.rgba),
        greaterThan(1),
        reason:
            'de bronfallback tekent de brontekst — een egale vlakte zou '
            'betekenen dat er helemaal niets werd vastgelegd',
      );
      expect(
        _hasColourNear(img, marker, tolerance: 2),
        isFalse,
        reason: 'zonder SVG hoort de bronfallback in de export',
      );
    });

    testWidgets('een hangende mermaid-render blijft begrensd', (tester) async {
      // De poort blijft dicht tot de export besluit het wachten op te geven;
      // daarna mag hij alsnog opengaan. Afronden in finally is nodig om
      // op te ruimen: anders blijft `pendingRenders` op de
      // gedeelde dienst hoog en zou élke latere rasterize in dit bestand
      // per dia het volle frameTimeout wachten.
      final gate = Completer<String?>();
      addTearDown(resetRenderer);
      // Rondt niet af binnen de export: de export mag daar niet eindeloos op
      // blijven wachten.
      MermaidRenderService.instance.debugRenderOverride = (_) => gate.future;

      try {
        final images = await _rasterize(
          tester,
          mermaidDeck(),
          frameTimeout: const Duration(milliseconds: 400),
        );

        expect(images, hasLength(2));
      } finally {
        if (!gate.isCompleted) gate.complete(null);
        // Teardown draait nadat de widgetbinding haar fake zone afsloot.
        await tester.pump();
        resetRenderer();
        expect(MermaidRenderService.instance.pendingRenders, 0);
      }
    });
  });
}
