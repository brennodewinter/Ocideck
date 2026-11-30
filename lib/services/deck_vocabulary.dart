/// Gedeelde deck-vocabulaire: de class-tokens, fence-types, Marp-thema's en
/// comment-directives die de structuurcontrole ([MarkdownValidator]) én de
/// Marp-compatibiliteitscontrole ([MarpCompatibility]) allebei nodig hebben.
///
/// Deze lijsten stonden eerst verspreid als private consts; met twee checkers
/// die over dezelfde schrijfwijze oordelen zou elke kopie uit de pas lopen —
/// een token dat de parser kent maar hier mist, geeft een vals alarm. Keep
/// them in step with the parser in `markdown_service.dart`.
library;

/// Alle class-tokens die de OciDeck-parser kent: slidetypes, layout-varianten
/// en opgeheven namen die we nog teruglezen. Een token buiten deze set krijgt
/// in de structuurcontrole een "onbekende class"-waarschuwing.
const kKnownClassTokens = {
  'title',
  'section',
  'two-bullets',
  'split',
  'quote',
  'video',
  'table',
  // Vrije Markdown: het token bewaart het type over een rondgang (#3109).
  'free-markdown',
  'code',
  'chart',
  'cockpit',
  'question',
  'timeline',
  'scorecard',
  'actions',
  // Keuze-menu (#1162): blokken als link-bullets.
  'menu',
  'assets',
  'discoveries',
  'finding',
  'findings-summary',
  'checklist',
  'scope-matrix',
  'sign-off',
  // Procesverbetering-engines (PROCESS_IMPROVEMENT §6).
  'matrix',
  'canvas',
  'tree',
  'flow',
  'phase-gate',
  // Managementsysteem-module (ISO_MANAGEMENTSYSTEEM §4).
  'control-status',
  'gantt',
  // eLearning-module (#1999).
  'objective',
  'module',
  'feedback',
  'assessment-summary',
  // Opgeheven types waarvan het token leesbaar blijft, zodat een bestaand deck
  // niet ineens een waarschuwing krijgt: zie _retiredSlideTypeClasses.
  'kennischeck',
  'menu-grid',
  'menu-list',
  'menu-circle',
  // Afbeeldingsgroep (#2838): `gallery` is het typetoken, `gallery-stack` de
  // lay-outoptie — het raster is de stille standaard zonder token.
  'gallery',
  'gallery-stack',
  'timeline-horizontal',
  'timeline-vertical',
  'timeline-steps',
  'timeline-static',
  'logo-safe',
  'ocideck-rounded-panel',
  'no-logo',
  'no-footer',
  'table-editable',
  // Deze twee schrijft de serialiser zelf (markdown_service.dart) en leest de
  // parser terug, maar de structuurcontrole kende ze niet — dus klaagde OciDeck
  // over een dia die OciDeck zelf had geschreven. `table-overdue` kwam bij de
  // ISO-tabellen binnen, `image-title-above` bij #1407; allebei aan het licht
  // gekomen toen de proef de schrijver de lijst liet opleveren.
  'table-overdue',
  'image-title-above',
};

/// De subset van [kKnownClassTokens] die een OciDeck-slidetype draagt en bij
/// Marp nergens op staat: Marp negeert de class en rendert de platte
/// markdown-inhoud (tabel, bullets, codeblok). De overige bekende tokens zijn
/// pure CSS uit het meegeleverde thema en werken in Marp mee zodra het thema
/// resolveert — die krijgen dus geen eigen compat-bevinding.
const kOciDeckOnlyClassTokens = {
  'chart',
  'cockpit',
  'question',
  'timeline',
  'scorecard',
  'actions',
  'menu',
  'gallery',
  'assets',
  'discoveries',
  'finding',
  'findings-summary',
  'checklist',
  'scope-matrix',
  'sign-off',
  'matrix',
  'canvas',
  'tree',
  'flow',
  'phase-gate',
  'control-status',
  'gantt',
  'objective',
  'module',
  'feedback',
  'assessment-summary',
  'kennischeck',
};

/// Fenced codeblokken die OciDeck als slide-inhoud interpreteert (grafiek,
/// cockpit, quiz) of als diagram rendert (mermaid). Marp kent ze niet en
/// toont ze als letterlijk codeblok.
const kOciDeckFenceTypes = {'chart', 'cockpit', 'question', 'mermaid'};

/// De drie thema's die in elke marp-cli zitten. Een andere `theme:`-waarde
/// werkt alleen wanneer de schrijver het thema meelevert (`.marprc.yml` +
/// `themes/` in de projectmap); in een los .md-bestand is hij onbekend.
const kMarpBuiltinThemes = {'default', 'gaia', 'uncover'};

const kValidListStyles = {'bullets', 'numbered', 'checklist', 'richText'};

// De front-matter-sleutels staan niet hier maar in `front_matter_merge.dart`
// ([kOwnedFrontMatterKeys]) — de checkers lezen diezelfde lijst.
//
// Dat is geen gemakzucht maar een gelijkheid die uit het formaatcontract volgt:
// een sleutel die OciDeck schrijft, leest hij ook (anders zou hij hem bij het
// opslaan kwijtraken), en een sleutel die hij leest maar niet schrijft zou bij
// het eerste opslaan verdwijnen. De twee lijsten zijn dus per definitie
// dezelfde, en twee kopieën ervan lopen alleen maar uit de pas. Deze stond
// eerder los en miste toen precies zeven sleutels die de parser wél las.

/// Comment directives `_parseBlockDirectives` understands. A comment that looks
/// like a directive (`_key:` / `ocideck_key:`) but is not one of these is
/// passed through without visual effect — e.g. Marp's per-slide `_paginate`,
/// `_header`, `_footer`, `_color` — so the validator explains the limitation.
const kSupportedCommentDirectives = {
  '_class',
  '_style',
  '_color',
  '_backgroundColor',
  '_backgroundImage',
  '_header',
  '_footer',
  'tlp',
  'advance',
  'skip',
  'ocideck_detail',
  'ocideck_list_style',
  'ocideck_checklist_progress',
  // Checklist<->scope-koppeling; `_parseFindingLink` licht deze.
  'ocideck_checklist_scope',
  'ocideck_continue_numbering',
  'ocideck_continue_split',
  'ocideck_split_image_side',
  'ocideck_title_image_overlay',
  'ocideck_quote_image_overlay_strength',
  'ocideck_image_overlay_strength',
  'ocideck_title_text_color',
  'ocideck_bullet_marker',
  'ocideck_timeline_duration',
  'ocideck_timeline_current',
  // Opgeheven per 0.1.0: de tweekolomsdia draagt haar inhoud in de zichtbare
  // `<ul><li>`. Nog wel bekend, zodat een bestand van vóór die versie niet vol
  // waarschuwingen komt te staan over commentaren die het gewoon nog mag
  // hebben; bij het opslaan verdwijnen ze.
  'ocideck_two_bullets_left',
  'ocideck_two_bullets_right',
  'ocideck_two_bullets_left_title',
  'ocideck_two_bullets_right_title',
  // Per-slide attestation link comments (PENTEST_MIAUW §3.1 / AI_ASSIST §16.3):
  // the parser lifts these in `_parseFindingLink`, so the checker must not flag
  // them as unsupported.
  'ocideck_finding_id',
  'ocideck_finding_role',
  'ocideck_ai_assisted',
  // Per-image directives the parser lifts before the generic scan
  // (crop focal point + WCAG alt-text, AI_ASSIST §6.1).
  'ocideck_image_focus',
  'ocideck_image_focus2',
  'ocideck_image_alt',
  'ocideck_image_alt2',
  // Paneelzoom (0=cover, 100=contain, >100=inzoomen) en de gelijke-hoogte-
  // layout van een twoImages-dia (#2867); `_parseImageFocus` licht beiden.
  'ocideck_image_zoom',
  'ocideck_two_images_layout',
  // Per-slide privacy disposition (OCIWACHT §4.2): accept / shield /
  // redact. Zonder deze regel meldt de checker een onbekende directive.
  'ocideck_privacy',
  // Per-slide kwaliteitsdispositie: accept. De tegenhanger van
  // `ocideck_privacy` voor contrast-, dichtheids- en alt-tekstmeldingen.
  'ocideck_quality',
  // Stijlwissel vanaf deze dia (#2996): de naam van het profiel dat geldt tot
  // een volgende markering, of `deck` voor terugkeer naar de deckstijl.
  'ocideck_style',
  // Welk verbetersjabloon een engine-dia volgt (PROCESS_IMPROVEMENT §3.1).
  'ocideck_template',
  'ocideck_layout',
  'ocideck_gantt_scale',
  'ocideck_gantt_sections',
  // Niet-lineaire navigatie (#1162): het stabiele dia-anker waar een menublok of
  // sprong-uit naar wijst, en de per-dia sprong-uit zelf.
  'ocideck_slide_anchor',
  'ocideck_next',
  // Taalbewuste getalnotatie in tabelcellen (render-time, opt-in per kolom).
  'ocideck_table_num_cols',
  // Display-window directives (#672): de import schrijft deze op slides met
  // meer dan kImportedBulletLimit/kImportedTableRowLimit items, en de editor
  // kan ze per dia instellen. DisplayWindowSpec.toComments produceert ze.
  'ocideck_view_limit',
  'ocideck_view_mode',
  'ocideck_view_key',
  'ocideck_view_remainder',
  'ocideck_view_show_count',
};
