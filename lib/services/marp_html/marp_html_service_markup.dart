// Part of the marp_html_service library — see ../marp_html_service.dart.
// Split out for navigability (markdown-commentaren per dia, en het ontsnappen van HTML/JS); all imports live in the main library
// file. These were private MarpHtmlService helpers; as top-level private
// functions they share the library and are called by bare name.
part of '../marp_html_service.dart';

String _htmlNonce() {
  final rng = math.Random.secure();
  return base64.encode(List<int>.generate(16, (_) => rng.nextInt(256)));
}

final RegExp _listStyleComment = RegExp(r'<!--\s*ocideck_list_style:\s*(\w+)');
final RegExp _bulletMarkerComment = RegExp(
  r'<!--\s*ocideck_bullet_marker:\s*(\w+)',
);
final RegExp _slideClassComment = RegExp(r'<!--\s*_class:\s*([^>]*?)\s*-->');

/// Strict hex so the matched value can never break out of the `style`
/// attribute it is written into (see [_titleColorSectionStyle]).
final RegExp _titleColorComment = RegExp(
  r'<!--\s*ocideck_title_text_color:\s*(#[0-9A-Fa-f]{3,8})',
);

/// Strict slug so the matched value can never break out of the `id` attribute
/// it is written into. Anchors are `[a-z0-9-]` by construction (see
/// `slugifyAnchor`), so anything else is not one of ours and is ignored.
final RegExp _slideAnchorComment = RegExp(
  r'<!--\s*ocideck_slide_anchor:\s*([a-z0-9-]+)',
);

/// The `id` a slide's `<section>` carries so an in-page `#anchor` link — a
/// choice-menu block, a jump-out — actually lands on it in the HTML export, or
/// `''` when the slide has no anchor. marked (v18) generates no heading ids, so
/// without this every `[label](#anchor)` fragment link would scroll nowhere.
String _slideAnchorIdAttr(String slideMarkdown) {
  final anchor = _slideAnchorComment.firstMatch(slideMarkdown)?.group(1);
  return anchor == null ? '' : ' id="$anchor"';
}

/// Extra `<section>` class (` split`) for a bulletsImage slide, so the export
/// stylesheet's grid layout applies. The serialiser writes `<!-- _class: split
/// -->` via [SlideType.bulletsImage.marpClass]; without this token on the
/// section the text and image stack vertically instead of sitting side by side
/// (#1855).
String _splitSectionClass(String slideMarkdown) {
  final raw = _slideClassComment.firstMatch(slideMarkdown)?.group(1) ?? '';
  return raw.split(RegExp(r'\s+')).contains('split') ? ' split' : '';
}

/// Extracts `--image-width: N%` from the `<!-- _style: … -->` directive so the
/// split grid's image column matches the panel width the author chose. Returns
/// `''` when absent — the CSS default (40%) then applies.
/// Extra `<section>` class (` two-eq-height`) voor een twoImages-dia met de
/// 'Gelijke hoogte'-keuze (#2867). De serialisatie schrijft
/// `<!-- ocideck_two_images_layout: equalHeight -->`; de stylesheet geeft de
/// twee `![bg …]`-beelden dan één vaste hoogte.
final RegExp _twoImagesLayoutComment = RegExp(
  r'<!--\s*ocideck_two_images_layout:\s*(\w+)',
);

String _twoImagesLayoutSectionClass(String slideMarkdown) =>
    _twoImagesLayoutComment.firstMatch(slideMarkdown)?.group(1) == 'equalHeight'
    ? ' two-eq-height'
    : '';

final RegExp _styleImageWidthComment = RegExp(r'--image-width:\s*(\d+)%');

String _splitImageWidthStyle(String slideMarkdown) {
  final m = _styleImageWidthComment.firstMatch(slideMarkdown);
  final width = m == null ? '' : '--image-width:${m.group(1)}%';
  const leftSide = '<!-- ocideck_split_image_side: left -->';
  if (!slideMarkdown.contains(leftSide)) return width;
  return '$width;--split-direction:rtl;--split-padding-left:0px;--split-padding-right:48px';
}

final RegExp _safeCssGradient = RegExp(
  r'^(?:(?:repeating-)?(?:linear|radial|conic)-gradient)\([#(),.%a-zA-Z0-9+\- ]+\)$',
);
final RegExp _cssImageUrl = RegExp(r'''^url\((['"]?)([^'"\)]+)\1\)$''');
final RegExp _embeddedBackgroundIndex = RegExp(r'^url\(#ocideck-img-(\d+)\)$');

String _marpBackgroundImage(String value) {
  final trimmed = value.trim();
  if (trimmed == 'none' || _safeCssGradient.hasMatch(trimmed)) return trimmed;
  final url = _cssImageUrl.firstMatch(trimmed)?.group(2)?.trim();
  return url != null && url.startsWith('data:image/') ? trimmed : '';
}

String _marpCssFilters(List<String> filters) {
  final safe = <String>[];
  for (final filter in filters.take(kMaxRenderedMarpImageFilters)) {
    final parts = filter.toLowerCase().split(':');
    final name = parts.first;
    if ({'grayscale', 'sepia', 'invert'}.contains(name) && parts.length == 1) {
      safe.add('$name(1)');
      continue;
    }
    if (parts.length != 2) continue;
    final value = parts[1];
    final cssValue =
        name == 'blur' && RegExp(r'^\d+(?:\.\d+)?$').hasMatch(value)
        ? '${value}px'
        : value;
    final valid = switch (name) {
      'blur' => RegExp(
        r'^(?:0|\d+(?:\.\d+)?(?:px|em|rem))$',
      ).hasMatch(cssValue),
      'brightness' ||
      'saturate' => RegExp(r'^\d+(?:\.\d+)?%?$').hasMatch(cssValue),
      _ => false,
    };
    if (valid) safe.add('$name($cssValue)');
  }
  return safe.join(' ');
}

({String classes, String attributes}) _marpSectionStyle(
  String slideMarkdown,
  MarpStyle style,
) {
  final css = <String>[];
  final color = normalizeMarpColor(style.color);
  final backgroundColor = normalizeMarpColor(style.backgroundColor);
  final backgroundImage = _marpBackgroundImage(style.backgroundImage);
  final backgroundIndex = _embeddedBackgroundIndex
      .firstMatch(style.backgroundImage.trim())
      ?.group(1);
  final filter = _marpCssFilters(style.imageFilters);
  final titleColor = _titleColorComment.firstMatch(slideMarkdown)?.group(1);
  if (color != null) css.add('color:$color');
  if (backgroundColor != null) {
    css.add('background-color:$backgroundColor');
  }
  if (backgroundImage.isNotEmpty) css.add('background-image:$backgroundImage');
  if (backgroundImage.isNotEmpty || backgroundIndex != null) {
    css.add('background-repeat:no-repeat');
    css.add('background-position:center');
    css.add(
      'background-size:${style.imageFit == 'contain' ? 'contain' : 'cover'}',
    );
  }
  final effectiveTitleColor = titleColor ?? color;
  if (effectiveTitleColor != null) {
    css.add('--ocideck-title-color:$effectiveTitleColor');
  }
  // The split grid's image-column width rides on the section as a CSS custom
  // property, matching the theme CSS. Without it the column falls back to the
  // 40% default even when the author chose a different panel width (#1855).
  final imageWidth = _splitImageWidthStyle(slideMarkdown);
  if (imageWidth.isNotEmpty) css.add(imageWidth);
  final attrs = StringBuffer();
  if (backgroundIndex != null) {
    attrs.write(' data-marp-bg-index="$backgroundIndex"');
  }
  if (style.imageFit == 'contain') attrs.write(' data-marp-bg-fit="contain"');
  if (filter.isNotEmpty) {
    attrs.write(' data-marp-bg-filter="${MarpHtmlService._htmlAttr(filter)}"');
  }
  if (css.isNotEmpty) {
    attrs.write(' style="${MarpHtmlService._htmlAttr(css.join(';'))}"');
  }
  return (
    classes: style.headingFit ? ' marp-heading-fit' : '',
    attributes: attrs.toString(),
  );
}

String _marpChromeSource(String position, String markdown) {
  if (markdown.isEmpty) return '';
  return '<span hidden class="marp-$position-source" data-markdown="'
      '${MarpHtmlService._htmlAttr(markdown)}"></span>\n';
}

/// Extra `<section>` class (` logo-safe`) that shows the presentation logo on
/// this slide and reserves room for it — the hook [_presentationLogoCss] styles.
/// Or `''` when the deck has no logo, or the slide opts out.
///
/// [hasLogo] is the deck-wide fact (the theme carries a `logoPath`); the
/// per-slide decision comes from the `no-logo` token the export serialiser
/// writes for a slide with `showLogo: false` (see `MarkdownService`). Together
/// they mirror `hasLogo && slide.showLogo` there, so the HTML shows the logo on
/// exactly the slides the app, presenter and PDF/PPTX do.
String _logoSectionClass(String slideMarkdown, bool hasLogo) {
  if (!hasLogo) return '';
  final raw = _slideClassComment.firstMatch(slideMarkdown)?.group(1) ?? '';
  final optsOut = raw.split(RegExp(r'\s+')).contains('no-logo');
  return optsOut ? '' : ' logo-safe';
}

/// Extra class on logo-safe sections whose content fills the slide, so the
/// CSS can reserve the whole logo box rather than the reduced text strip.
String _logoOccupySectionClass(Slide? slide, String logoClass) {
  if (logoClass.isEmpty || slide == null) return '';
  return logoRequiresOccupancyReserve(slide.type) ? ' logo-occupy' : '';
}

/// Extra `<section>` class that selects a non-dot marker for this slide's plain
/// bullets, or `''`. The decision is taken entirely from the
/// `ocideck_bullet_marker` comment that the *export* markdown carries for
/// every paw-rendering bullet slide (see `MarkdownService`, `forExport`). A
/// free-markdown slide that merely contains a `-` list never carries that
/// comment, so it never gets a paw — keeping HTML, app and PDF/PPTX identical.
/// Numbered, checklist and rich-text slides keep their own markers.
String _bulletMarkerSectionClass(String slideMarkdown) {
  final style = _listStyleComment.firstMatch(slideMarkdown)?.group(1);
  if (style == 'numbered' || style == 'checklist' || style == 'richText') {
    return '';
  }
  final marker = _bulletMarkerComment.firstMatch(slideMarkdown)?.group(1);
  return switch (bulletMarkerFromToken(marker)) {
    BulletMarker.paw => ' paw-bullets',
    BulletMarker.customSvg => ' custom-svg-bullets',
    _ => '',
  };
}

/// A self-contained cat-paw as an inline SVG `data:` URI, with [accent] baked
/// in as the fill. Used as the `li::before` marker for paw bullet lists. The
/// whole SVG is percent-encoded, so the (theme-controlled) colour value can
/// never break out of the attribute.
String _pawDataUri(String accent) {
  final svg = pawBulletSvg(accent);
  return 'data:image/svg+xml,${Uri.encodeComponent(svg)}';
}

/// De CSS voor de niet-stip-bullets: het pootje (alleen op slides met de
/// sectieklasse `paw-bullets`) en de eigen SVG (`custom-svg-bullets`). De stip
/// wordt weggehaald en de marker absoluut in de goot gezet, zodat hij met de
/// tekst meeschaalt en de regelafstand nooit verstoort.
String _bulletMarkerCss(ThemeProfile t) =>
    '.slide.paw-bullets ul{list-style:none;padding-left:1.5em}'
    '.slide.paw-bullets ul li{position:relative}'
    '.slide.paw-bullets ul li::before{content:"";position:absolute;'
    'left:-1.4em;top:.5em;width:.78em;height:.78em;'
    'background:url("${_pawDataUri(t.accentColor)}") center/contain no-repeat}'
    '${_customBulletSvgCss(t)}';

String _customBulletSvgDataUri(String svg) =>
    'data:image/svg+xml,${Uri.encodeComponent(svg)}';

String _customBulletSvgCss(ThemeProfile theme) {
  final svg = theme.customBulletSvg;
  if (svg == null || svg.isEmpty) return '';
  return '.slide.custom-svg-bullets ul{list-style:none;padding-left:1.5em}'
      '.slide.custom-svg-bullets ul li{position:relative}'
      '.slide.custom-svg-bullets ul li::before{content:"";position:absolute;'
      'left:-1.4em;top:.5em;width:.78em;height:.78em;'
      'background:url("${_customBulletSvgDataUri(svg)}") center/contain no-repeat}';
}

/// Neutralise any `</script` inside inlined content so it can't break out of
/// the surrounding <script> element. Case-insensitive — `</ScRiPt>` must not
/// slip through. Safe for both JS (string contexts) and the embedded Markdown
/// payloads.
final RegExp _scriptClose = RegExp(r'</(script)', caseSensitive: false);

/// Maakt [s] veilig als inhoud van een `<script type="text/markdown">`.
///
/// `</script` is niet de enige uitgang. De HTML-tokenizer kent binnen een
/// script-element ook *script data escaped*: een `<!--` zet hem in die stand,
/// en een daaropvolgende `<script` in *double escaped* — en dáár sluit een
/// echte `</script>` het element níét meer, hij zet alleen één stand terug.
/// Alles erna wordt scripttekst: de rest van de dia's, én het renderscript dat
/// de markdown-houders pas zichtbaar maakt. De export opende dan als een lege
/// witte pagina, zonder enige foutmelding.
///
/// Dat is geen exotische invoer. Een codedia die kwetsbare paginabron citeert
/// — precies wat een pentestrapport doet — bevat routineus een uitgezette
/// `<script>` in commentaar. In de app, de presenter en de PDF klopte die dia.
///
/// Het renderscript draait de ontsnapping terug vóórdat marked de tekst ziet
/// (zie [_renderScript]). Zonder die terugdraai zou een `<!-- _class: … -->`
/// als zichtbare tekst mét backslash in het document belanden — en dat was al
/// het geval voor `</script`, dat werd ontsnapt maar nooit hersteld.
String _guardMarkdown(String s) => _guardScript(s).replaceAll('<!--', r'<\!--');

/// Strips a leading YAML front-matter block from [markdown] and normalises
/// `\r\n` to `\n`, **without** splitting on `---`. The exact strip that
/// [MarpHtmlService.marpSlides] does before it splits, lifted out so the
/// continuous document mode can reuse it: a document renders this whole body as
/// one flow, so a `---` in the body must survive as text (marked turns it into
/// a real `<hr>`) instead of becoming a page break.
String _stripFrontMatter(String markdown) => _splitFrontMatter(markdown).body;

/// Dezelfde splitsing, maar met de kop erbij in plaats van weggegooid.
///
/// Wie iets vóór de body zet — de kop- en voetband van de documentmodus — moet
/// dat ná de front matter doen. Anders staat die kop niet meer op teken 0, en
/// dan ziet [_stripFrontMatter] hem niet meer en
/// [MarpHtmlService.signatureFields] evenmin: de eerste laat `marp: true` als
/// zichtbare tekst tussen twee streepjeslijnen in het document staan, de tweede
/// verliest stilzwijgend de handtekening van een `.md` van vóór 0.1.0.
({String head, String body}) _splitFrontMatter(String markdown) {
  final text = markdown.replaceAll('\r\n', '\n');
  if (!text.startsWith('---\n')) return (head: '', body: text);
  final close = text.indexOf('\n---', 4);
  if (close == -1) return (head: '', body: text);
  final nl = text.indexOf('\n', close + 1);
  if (nl == -1) return (head: '$text\n', body: '');
  return (head: text.substring(0, nl + 1), body: text.substring(nl + 1));
}

/// Past de blok-transformaties op één body toe — een losse dia óf de hele
/// documentbody in de doorlopende modus. De omzettingsketen loopt van binnen
/// naar buiten: elke stap laat inhoud die haar niet aangaat onveranderd, dus de
/// volgorde is vrij; het rapportagetype gaat als eerste omdat het de hele body
/// vervangt. Gedeeld zodat dia- en documentmodus door exact dezelfde renderlaag
/// lopen — geen tweede route.
String _renderBodyBlocks(
  String body, {
  required ThemeProfile? theme,
  required CockpitColorScheme cockpitColorScheme,
  required Map<String, String> signature,
  required ImprovementY01Metric exportY01,
  Slide? slide,
}) {
  var out = MarpHtmlService.renderReportingSlide(body, theme: theme);
  out = renderMatrixSlide(out, theme: theme);
  out = renderCanvasSlide(out, theme: theme);
  out = renderTreeSlide(out, theme: theme);
  out = renderFlowSlide(out, theme: theme);
  out = renderMenuSlide(out, theme: theme);
  out = MarpHtmlService.renderChartBlocks(out, theme: theme, y01: exportY01);
  out = MarpHtmlService.renderQuestionBlocks(out);
  out = MarpHtmlService.renderMediaRedacted(out);
  out = MarpHtmlService.renderVideoNotice(out);
  out = MarpHtmlService.renderTimelineBlocks(out);
  out = MarpHtmlService.renderSignOffBlock(
    out,
    signature,
    sealedAt: signature['ocideck_seal_at'] ?? '',
  );
  out = MarpHtmlService.renderCockpitBlocks(
    out,
    theme: theme,
    scheme: cockpitColorScheme,
  );
  // Image callouts run last: they need the final body so the split-image div
  // and bullet list are in their settled form, and they only act when the
  // slide carries callout data.
  if (slide != null) out = renderImageCallouts(out, slide);
  return out;
}

/// Eén stijlbereik van de stijlwissel (#2996) voor de export: het gebruikte
/// profiel en het class-token waarop zijn gescope CSS bindt.
typedef _SlideStyleRange = ({String name, ThemeProfile profile});

/// De stijlwissel (#2996) in twee lijsten voor de export: [classes] is het
/// `' stijl-…'`-attribuutdeel per diaindex (leeg buiten een bereik) en
/// [ranges] de opgeloste profielen waarvoor [_slideStylesCss] een gescope
/// variant bouwt. Alleen namen die in [slideStyles] oplossen tellen mee — een
/// onbekende naam valt op de deckstijl terug en draagt dus ook geen token.
({List<String> classes, List<_SlideStyleRange> ranges}) _slideStyleRanges(
  List<Slide> slides,
  Map<String, ThemeProfile> slideStyles,
) => (
  classes: [
    for (var i = 0; i < slides.length; i++)
      slideStyleNameAt(slides, i) != null &&
              slideStyles.containsKey(slideStyleNameAt(slides, i))
          ? ' ${slideStyleClassToken(slideStyleNameAt(slides, i)!)}'
          : '',
  ],
  ranges: [
    for (final name in usedSlideStyleNames(slides))
      if (slideStyles[name] != null) (name: name, profile: slideStyles[name]!),
  ],
);

/// De gescope CSS voor elke gebruikte diastijl (#2996): `.slide.stijl-…` wint
/// op specificiteit van de kale `.slide`-regels van de deckstijl. De
/// `body{…}`-regel hoort bij het omringende document en wordt niet
/// meegescoped — een dia is nooit een voorouder van `body`.
extension _HtmlSlideStyling on MarpHtmlService {
  Future<({List<String> classes, String scopeCss, String logoAndPanelCss})>
  _slideStyling(
    Deck? deck,
    ThemeProfile? theme,
    Map<String, ThemeProfile> slideStyles,
    HtmlImageResolver? embedImage,
  ) async {
    final ranges = _slideStyleRanges(deck?.slides ?? const [], slideStyles);
    final slideAspect = slideAspectRatio(deck?.slideSize);
    return (
      classes: ranges.classes,
      logoAndPanelCss: theme == null
          ? ''
          : await _presentationThemeCss(
              theme,
              embedImage,
              loadBytes,
              slideAspect: slideAspect,
            ),
      scopeCss: [
        for (final range in ranges.ranges)
          scopeThemeCss(
            (await _themedCss(
                  range.profile,
                )).replaceAll(RegExp(r'body\{[^}]*\}'), '') +
                await _presentationThemeCss(
                  range.profile,
                  embedImage,
                  loadBytes,
                  slideAspect: slideAspect,
                ),
            root: '.slide',
            token: slideStyleClassToken(range.name),
          ),
      ].join('\n'),
    );
  }
}

/// Rendert [markdown] naar de `<section>`(s) met inerte markdown-payload.
///
/// [continuous] false is het dia-pad: splits op `---`, elke dia een
/// `<section class="slide…">`. [continuous] true is de documentmodus: geen
/// split, de hele front-matter-gestripte body als één `<section class="document">`.
/// Beide leggen hun body als payload in een `<script type="text/markdown">` via
/// [_guardMarkdown] — nooit rechtstreeks gerenderde HTML, zodat de client-side
/// marked+DOMPurify-poort de enige renderroute blijft.
String _renderSections(
  String markdown, {
  ThemeProfile? theme,
  required CockpitColorScheme cockpitColorScheme,
  required Map<String, String> signature,
  bool continuous = false,
  MarpStyle deckMarpStyle = const MarpStyle(),
  List<MarpStyle> slideMarpStyles = const [],
  List<Slide> slides = const [],

  /// De effectieve stijlklasse per dia (#2996) — `''` of `' stijl-…'`,
  /// parallel aan [slides]. Een dia buiten een bereik draagt geen token en
  /// rendert op de deckstijl.
  List<String> slideStyleClasses = const [],
  Map<String, ThemeProfile> slideStyles = const {},

  /// #2748: het deckniveau voor de per-dia TLP-badge en het watermerk —
  /// `effectiveTlp` lost de slide-override op zoals de app die toont.
  TlpLevel deckTlp = TlpLevel.none,

  /// De organisatie voor het watermerk, zoals de app hem toont.
  String organization = '',
}) {
  final exportY01 = MarpHtmlService._y01FromExportMarkdown(markdown);
  if (continuous) {
    final documentSource = _stripFrontMatter(markdown).trim().replaceAll(
      RegExp(
        '^${RegExp.escape(documentTimelineMarker)}[ \\t]*\$',
        multiLine: true,
      ),
      '<div class="ocideck-timeline-marker" aria-hidden="true"></div>\n',
    );
    final rendered = _renderBodyBlocks(
      documentSource,
      theme: theme,
      cockpitColorScheme: cockpitColorScheme,
      signature: signature,
      exportY01: exportY01,
    );
    return '<section class="document">'
        '<script type="text/markdown">'
        '${_guardMarkdown(rendered)}'
        '</script></section>';
  }
  final sections = StringBuffer();
  // Deckbrede chrome staat één keer naast de dia's. Een lokale override blijft
  // in de eigen dia; zonder override valt het renderscript op deze bron terug.
  // Zo vermenigvuldigt een grote deck-header/footer niet met het dia-aantal.
  sections
    ..write(_marpChromeSource('header', deckMarpStyle.header))
    ..write(_marpChromeSource('footer', deckMarpStyle.footer));
  final markdownSlides = MarpHtmlService.marpSlides(markdown);
  var slideIndex = 0;
  for (final slideMd in markdownSlides) {
    final localStyle = slideIndex < slideMarpStyles.length
        ? slideMarpStyles[slideIndex]
        : const MarpStyle();
    final marpStyle = localStyle.inherit(deckMarpStyle);
    final slideObj = slideIndex < slides.length ? slides[slideIndex] : null;
    final slideTheme =
        slideStyles[slideStyleNameAt(slides, slideIndex)] ?? theme;
    slideIndex++;
    final renderedBlocks = _renderBodyBlocks(
      slideMd,
      theme: theme,
      cockpitColorScheme: cockpitColorScheme,
      signature: signature,
      exportY01: exportY01,
      slide: slideObj,
    );
    final markerClass = _bulletMarkerSectionClass(slideMd);
    final hasLogo =
        slideTheme != null &&
        slideTheme.logoPath?.trim().isNotEmpty == true &&
        slideTheme.allowsSlideLogo(slideIndex, markdownSlides.length);
    final logoClass = _logoSectionClass(slideMd, hasLogo);
    final panelClass = slideTheme?.slideRoundedPanel == true
        ? ' ocideck-rounded-panel'
        : '';
    final occupyClass = _logoOccupySectionClass(slideObj, logoClass);
    final splitClass = _splitSectionClass(slideMd);
    final twoEqClass = _twoImagesLayoutSectionClass(slideMd);
    final anchorId = _slideAnchorIdAttr(slideMd);
    final styleClass = slideIndex - 1 < slideStyleClasses.length
        ? slideStyleClasses[slideIndex - 1]
        : '';
    final marpSection = _marpSectionStyle(slideMd, marpStyle);
    sections
      ..write(
        '<section class="slide$markerClass$logoClass$occupyClass$splitClass$twoEqClass$styleClass$panelClass${marpSection.classes}"'
        '$anchorId${marpSection.attributes}>',
      )
      ..write('<script type="text/markdown">')
      ..write(_guardMarkdown(_marpChromeSource('header', localStyle.header)))
      ..write(_guardMarkdown(renderedBlocks))
      ..write(_guardMarkdown(_marpChromeSource('footer', localStyle.footer)))
      ..write('</script>')
      // #2748: de classificatie- en privacymarkering uit de app én de PDF
      // reisde niet mee met de HTML — wie naar dia 12 scrolt of één sectie
      // printte, zag niets. Nu tekst en CSS: doorzoekbaar en één keer
      // voorgelezen; het watermerk is decoratief (`aria-hidden`).
      ..write(_slideMarkingHtml(slideObj, deckTlp, organization))
      ..write('</section>');
  }
  return sections.toString();
}

/// De per-dia markering van #2748, uit dezelfde bron als de app: het
/// effectieve TLP (`effectiveTlp`) en de privacy-shield (`PrivacyDisposition`).
/// Alles tekst en CSS — geen afbeelding, zodat de markering leesbaar en
/// doorzoekbaar blijft en in elke sectie meeprint.
String _slideMarkingHtml(Slide? slide, TlpLevel deckTlp, String organization) {
  if (slide == null) return '';
  final tlp = effectiveTlp(deckTlp: deckTlp, slideTlp: slide.tlp);
  final b = StringBuffer();
  if (tlp != TlpLevel.none) {
    final fg =
        '#${tlp.foreground.toRadixString(16).padLeft(8, '0').substring(2)}';
    final org = organization.trim();
    final watermark = org.isEmpty ? tlp.label : '${tlp.label} · $org';
    b.write(
      '<div class="ocideck-tlp-watermark" aria-hidden="true"'
      ' style="color:$fg">${MarpHtmlService._htmlText(watermark)}</div>',
    );
    b.write(
      '<div class="ocideck-tlp-badge" style="color:$fg">'
      '${MarpHtmlService._htmlText(tlp.label)}</div>',
    );
  }
  if (slide.privacy == PrivacyDisposition.shield) {
    b.write(
      '<div class="ocideck-privacy-badge" role="img" '
      'aria-label="PERSOONSGEGEVENS">PERSOONSGEGEVENS</div>',
    );
  }
  return b.toString();
}

/// Neutraliseert `</script` in échte JavaScript.
///
/// Hier bewust géén `<!--`-behandeling: in JavaScript is `<!--` een geldige
/// (legacy) regelcommentaar en `<\!--` een syntaxfout, dus die ontsnapping
/// zou de gebundelde bibliotheken slopen. Nodig is het ook niet — deze code is
/// vendored en vast, geen inhoud uit een deck.
String _guardScript(String s) =>
    s.replaceAllMapped(_scriptClose, (m) => '<\\/${m.group(1)}');

String _htmlHeadMeta(
  ExportDocumentMetadata meta, {
  required String fallbackTitle,
}) {
  final buf = StringBuffer();
  void tag(String name, String content) {
    if (content.trim().isEmpty) return;
    buf.write(
      '<meta name="$name" content="${MarpHtmlService._htmlAttr(content)}">',
    );
  }

  tag('author', meta.documentAuthor);
  tag('keywords', meta.exportKeywords());
  final desc = meta.htmlDescription;
  if (desc != null) tag('description', desc);
  final classification = meta.htmlClassification;
  if (classification != null) {
    tag('classification', classification);
    tag('tlp', meta.tlp.key);
  }
  // AI-verordening art. 50: de markering moet machineleesbaar zijn. Een
  // `<meta>` is dat; de balk hierboven is voor de lezer.
  final aiMarking = meta.htmlAiMarking;
  if (aiMarking != null) {
    tag('ai-generated', aiMarking);
    tag('ai-generated-slides', '${meta.unreviewedAiSlideCount}');
  }
  tag('generator', meta.producer);
  return buf.toString();
}
