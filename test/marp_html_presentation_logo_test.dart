import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/services/marp_html_service.dart';

/// Reads the vendored libraries straight from the repo (tests run at the root).
Future<String> _diskLoader(String asset) => File(asset).readAsString();

/// A deck with one ordinary slide (keeps the logo) and one that opts out via the
/// `no-logo` class the export serialiser writes for a slide with `showLogo:
/// false`.
const _md = '''
---
marp: true
---

# Dia met logo

Inhoud.

---

<!-- _class: no-logo -->

# Dia zonder logo
''';

const _mdWithFooter = '''
---
marp: true
footer: Vertrouwelijk
---

# Dia met footer en logo
''';

MarpHtmlService _service() => MarpHtmlService(
  loadAsset: _diskLoader,
  // Elke asset — het logo én het gebundelde font — komt als dezelfde vier bytes
  // terug, base64 `AQIDBA==`, zodat de test kan vastpinnen dat juist het
  // logobestand offline in het document belandt.
  loadBytes: (_) async => Uint8List.fromList([1, 2, 3, 4]),
);

void main() {
  // Het presentatielogo — dat de presentator, de beamer en de PDF/PPTX op elke
  // dia tonen — hoort ook in de zelfstandige HTML-dia-export te zitten. Vóór de
  // fix kwam het niet mee: de export kende alleen het documentlogo van de
  // doorlopende modus.
  const bottomRight = ThemeProfile(
    logoPath: 'asset:assets/images/vigilis-logo.png',
    logoPosition: 'bottom-right',
    logoSize: 96,
  );

  test(
    'het presentatielogo reist zichtbaar en offline mee in de dia-modus',
    () async {
      final html = await _service().build(_md, theme: bottomRight);

      // Het logo staat als ingesloten data:-URI in de opmaak — geen los bestand.
      expect(html, contains('.slide.logo-safe::before{'));
      expect(
        html,
        contains(
          'background:url("data:image/png;base64,AQIDBA==") '
          'center/contain no-repeat',
        ),
      );
      // Zelfde vak en zelfde hoekinzet als _LogoOverlay bij een 1280px-dia:
      // 96×96, rechtsonder op 96·0.28 en 96·0.12.
      expect(html, contains('width:96px;height:96px'));
      expect(html, contains('bottom:12px;right:27px'));
    },
  );

  test('alleen logo-dia\'s krijgen het logo; een no-logo-dia niet', () async {
    final html = await _service().build(_md, theme: bottomRight);

    // De eerste dia toont het logo en houdt er ruimte voor vrij (logoSafeReserve
    // bij 1280px, #1932: gereduceerd tot size*edgeInset + gap), de tweede zet
    // het uit.
    expect(html, contains('<section class="slide logo-safe">'));
    // 96*0.12 + 1280*0.014 = 11.52 + 17.92 ≈ 29px.
    expect(html, contains('.slide.logo-safe{padding-bottom:125px}'));
    // Tabel/grafiek vullen de resthoogte: hele logo-vak (96*1.12 + 17.92).
    expect(
      html,
      contains('.slide.logo-safe.logo-occupy{padding-bottom:125px}'),
    );
    // De no-logo-dia blijft een kale dia zonder de logo-safe-haak.
    expect(html, contains('<section class="slide">'));
  });

  test('een linksboven-logo krijgt de spiegelbeeldige hoek en strook', () async {
    const topLeft = ThemeProfile(
      logoPath: 'asset:assets/images/vigilis-logo.png',
      logoPosition: 'top-left',
      logoSize: 96,
    );
    final html = await _service().build(_md, theme: topLeft);

    // 96·0.42 vanaf boven, 96·0.28 vanaf links; de strook staat nu bovenaan.
    // #1932: gereduceerd tot size*edgeInset + gap = 96*0.42 + 1280*0.014 ≈ 58px.
    expect(html, contains('top:40px;left:27px'));
    expect(html, contains('.slide.logo-safe{padding-top:154px}'));
    expect(html, contains('.slide.logo-safe.logo-occupy{padding-top:154px}'));
  });

  test(
    'deckfooter verplaatst een linksonder-logo ook in HTML naar boven',
    () async {
      const bottomLeft = ThemeProfile(
        logoPath: 'asset:assets/images/vigilis-logo.png',
        logoPosition: 'bottom-left',
        logoSize: 96,
      );

      final withFooter = await _service().build(
        _mdWithFooter,
        theme: bottomLeft,
      );
      final withoutFooter = await _service().build(_md, theme: bottomLeft);

      expect(withFooter, contains('top:40px;left:27px'));
      expect(withFooter, contains('.slide.logo-safe{padding-top:154px}'));
      expect(withFooter, isNot(contains('bottom:12px;left:27px')));

      expect(withoutFooter, contains('bottom:12px;left:27px'));
      expect(withoutFooter, contains('.slide.logo-safe{padding-bottom:125px}'));
    },
  );

  test('een thema zonder logo laat de dia-export ongemoeid', () async {
    const noLogo = ThemeProfile(logoPath: null);
    final html = await _service().build(_md, theme: noLogo);

    expect(html, isNot(contains('.slide.logo-safe::before')));
    expect(html, isNot(contains('class="slide logo-safe"')));
  });

  test('HTML lijnt het gekozen punt van een middenlogo uit', () async {
    final profile = bottomRight.copyWith(
      logoPosition: 'top-center',
      slideLogoAnchorX: 0.25,
    );
    final html = await _service().build(_md, theme: profile);

    expect(html, contains('top:0px;left:50%;transform:translateX(-25.0000%)'));
    expect(html, contains('25.0000% top/contain no-repeat'));
  });

  test(
    'een logo dat niet ingesloten kan worden, laat geen haak achter',
    () async {
      // Een bestandspad-logo zonder resolver kan niet in het document; dan hoort
      // er ook geen lege logo-opmaak te verschijnen (spiegelt de app, die een
      // onvindbaar logo geruisloos weglaat).
      const missing = ThemeProfile(
        logoPath: 'logos/staat-niet-op-schijf.png',
        logoPosition: 'bottom-right',
      );
      final html = await _service().build(_md, theme: missing);

      expect(html, isNot(contains('.slide.logo-safe::before')));
    },
  );

  test(
    'middenlogo op de buitenste dia’s en afgerond kader op elke dia',
    () async {
      const profile = ThemeProfile(
        name: 'Eigen profiel',
        logoPath: 'asset:assets/images/vigilis-logo.png',
        logoPosition: 'top-center',
        slideLogoCoverAndClosingOnly: true,
        slideRoundedPanel: true,
      );
      const deck = '''
---
marp: true
---

<!-- ocideck_style: Eigen profiel -->

# Voorblad

---

# Inhoud

---

# Slot
''';
      final html = await _service().build(
        deck,
        theme: bottomRight,
        slideStyles: {profile.name: profile},
      );
      final sections = RegExp(
        '<section class="([^"]+)"',
      ).allMatches(html).map((match) => match.group(1)!.split(' '));
      expect(sections, hasLength(3));
      expect(sections, everyElement(contains('ocideck-rounded-panel')));
      expect(
        sections.where((classes) => classes.contains('logo-safe')),
        hasLength(2),
      );
      expect(sections.elementAt(1), isNot(contains('logo-safe')));
      expect(html, contains('.slide.stijl-eigen-profiel.logo-safe::before'));
      expect(html, contains('top:0px;left:50%;transform:translateX(-50%)'));
      expect(html, contains('border-radius:0 64px 0 0'));
    },
  );

  test('de doorlopende documentmodus houdt zijn eigen logo-band', () async {
    // Documentmodus heeft het documentlogo al (band boven/onder); de dia-haak
    // hoort daar niet ook nog eens te verschijnen.
    final html = await _service().build(
      _md,
      theme: bottomRight,
      continuous: true,
    );

    expect(html, isNot(contains('.slide.logo-safe::before')));
  });
}
