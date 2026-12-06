part of '../app_shell.dart';

/// AI-related shell actions, split into a `part of` file to keep
/// `app_shell_main_layout.dart` under the line limit — and written as
/// top-level functions because members of an extension on `_MainLayoutState`
/// still count toward its class-size ceiling, while these do not.

/// Safety net (AI_ASSIST §6.4): wipe every still-unreviewed AI-generated image
/// alt-text, keeping human-written and reviewed ones. Confirmed and undoable.
Future<void> clearAiAltTexts(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final notifier = ref.read(deckProvider.notifier);
  final count = notifier.aiGeneratedAltTextCount;
  if (count == 0) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.d('AI-alt-teksten wissen')),
      content: Text(
        '${l10n.d('Verwijder alle nog niet-nagekeken AI-alt-teksten? Handmatige en nagekeken alt-teksten blijven staan.')} '
        '(${l10n.d('aantal')}: $count)',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l10n.t('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(l10n.d('Wissen')),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final cleared = notifier.clearAiGeneratedAltTexts();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('$cleared ${l10n.d('AI-alt-teksten gewist.')}')),
  );
}

Deck _deckForExternalAi(Deck deck, WidgetRef ref) {
  final settings = ref.read(settingsProvider);
  final projected = PrivacyProjection.forExternalProcessing(
    deck,
    disabledRules: settings.privacyDisabledRules,
    ownIdentity: OwnIdentity.fromLines(settings.privacyOwnIdentity),
  ).deck;
  final restoredSlides = [
    for (var i = 0; i < projected.slides.length; i++)
      projected.slides[i].copyWith(
        imagePath: deck.slides[i].imagePath,
        imagePath2: deck.slides[i].imagePath2,
        videoPath: deck.slides[i].videoPath,
        audioPath: deck.slides[i].audioPath,
        marpStyle: projected.slides[i].marpStyle.copyWith(
          backgroundImage: deck.slides[i].marpStyle.backgroundImage,
        ),
      ),
  ];
  return projected.copyWith(slides: restoredSlides);
}

const _structuredAiBodyTypes = {
  SlideType.question,
  SlideType.chart,
  SlideType.cockpit,
  SlideType.code,
};

Deck _restoreStructuredAiBodies(Deck original, Deck translated) {
  return translated.copyWith(
    slides: [
      for (var i = 0; i < translated.slides.length; i++)
        _structuredAiBodyTypes.contains(original.slides[i].type)
            ? translated.slides[i].copyWith(
                customMarkdown: original.slides[i].customMarkdown,
              )
            : translated.slides[i],
    ],
  );
}

/// "Vertaal met AI…" — vertaalt het hele deck (zichtbare tekst én
/// speakernotities) en opent de vertaling als onopgeslagen kopie in een
/// nieuw tabblad. Het origineel blijft ongemoeid; de kopie krijgt
/// `aiAssistedFields`-markeringen zodat de vertaling als concept te
/// herkennen blijft.
Future<void> translateDeckWithAi(BuildContext context, WidgetRef ref) async {
  final l10n = context.l10n;
  final deck = ref.read(deckProvider).deck;
  if (deck == null || deck.slides.isEmpty) return;
  final result = await showAiTranslateDialog(
    context,
    // De doeltaal staat standaard op de interface-taal; is die toevallig
    // de deck-taal zelf, dan kiest de gebruiker zelf anders.
    initialLanguageCode: l10n.languageCode,
    translate: (code, name, onProgress, isCancelled) async {
      final settings = ref.read(settingsProvider).aiSettings;
      final client = AiClientService(
        settings: settings,
        hasOutboundConsent: ref.read(consentProvider).hasAccepted,
        apiKey: await ref
            .read(secretStoreProvider)
            .readAiApiKey(settings.baseUrl),
      );
      final translated = await AiTranslateService(client).translateDeck(
        deck: _deckForExternalAi(deck, ref),
        languageCode: code,
        languageName: name,
        onProgress: onProgress,
        isCancelled: isCancelled,
      );
      if (translated == null) return null;
      return DeckTranslationResult(
        deck: _restoreStructuredAiBodies(deck, translated.deck),
        translatedSlides: translated.translatedSlides,
        failedSlides: translated.failedSlides,
      );
    },
  );
  if (result == null || !context.mounted) return;
  openDeckCopyInTab(ref.read(tabsProvider.notifier), result.deck);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        result.failedSlides == 0
            ? l10n.d('Vertaalde kopie geopend in nieuw tabblad.')
            : '${l10n.d('Vertaalde kopie geopend in nieuw tabblad.')} '
                  '${result.failedSlides} '
                  "${l10n.d("dia's overgeslagen — originele tekst behouden.")}",
      ),
    ),
  );
}

/// Opens the active excerpt and the visible slide-by-slide review snapshots.
Future<void> _reviewSlideWithLaya(BuildContext context, WidgetRef ref) async {
  final deck = ref.read(deckProvider).deck;
  if (!isDesktopNative || deck == null || deck.slides.isEmpty) return;
  final editor = ref.read(editorProvider);
  final markdown = ref.read(markdownServiceProvider);
  final activeIndex = editor.selectedIndex.clamp(0, deck.slides.length - 1);
  var activeSlide = deck.slides[activeIndex];
  if (editor.markdownScope == MarkdownScope.slide &&
      editor.hasMarkdownDraft &&
      editor.markdownDraftSlideId == activeSlide.id) {
    final draft = markdown.parseDeck(editor.markdownBuffer);
    if (draft != null && draft.slides.length == 1) {
      activeSlide = draft.slides.single;
    }
  }

  final l10n = AppLocalizations.of(context);
  final parts = <LayaReviewPart>[];
  var activeText = '';
  for (var index = 0; index < deck.slides.length; index++) {
    final slide = index == activeIndex ? activeSlide : deck.slides[index];
    final visibleSource = _stripHiddenLayaSlideMarkup(
      markdown.generateSlide(
        slide.copyWith(
          notes: '',
          audioPath: '',
          videoPath: '',
          videoCaptions: '',
        ),
        forExport: true,
      ),
    );
    final text = visibleMarkdownText(visibleSource).trim();
    if (index == activeIndex) activeText = text;
    final titleSource = slide.title.isEmpty
        ? buildMarkdownOutline(
            visibleSource,
          ).where((entry) => entry.level == 1).firstOrNull?.title
        : _stripHiddenLayaSlideMarkup(slide.title);
    final title = visibleMarkdownText(titleSource ?? '').trim();
    final number = '${l10n.d('Dia')} ${index + 1}';
    parts.add(
      LayaReviewPart(
        label: title.isEmpty ? number : '$number: $title',
        text: text,
      ),
    );
  }
  await showLayaReviewDialog(context, text: activeText, parts: parts);
}

const _layaHtmlAttributes = r'''(?:[^>"']|"[^"]*"|'[^']*')*''';
final _layaSlideMarkup = RegExp(
  r'(?<fence>^[ \t]*(?:`{3,}|~{3,})[^\r\n]*(?:\r?\n|$))|'
  r'<!--[\s\S]*?(?:-->|(?![\s\S]))|'
  '<(?<player>audio|video|iframe)\\b$_layaHtmlAttributes>'
  r'[\s\S]*?</\k<player>\s*>|'
  '</?(?:audio|video|iframe|source|track)\\b$_layaHtmlAttributes>',
  caseSensitive: false,
  multiLine: true,
);

/// A raw Marp body can retain speaker comments and HTML players. Keep code
/// examples literal, while dropping comments and player markup outside them.
String _stripHiddenLayaSlideMarkup(String source) {
  final visible = StringBuffer();
  var offset = 0;
  while (offset < source.length) {
    final markup = _layaSlideMarkup.allMatches(source, offset).firstOrNull;
    if (markup == null) break;
    visible.write(source.substring(offset, markup.start));
    offset = markup.end;
    final fenceStart = markup.namedGroup('fence');
    if (fenceStart == null) {
      visible.write(' ');
      continue;
    }
    final fence = markdownFenceOpen(fenceStart.trim())!;
    while (offset < source.length) {
      final newline = source.indexOf('\n', offset);
      final end = newline == -1 ? source.length : newline + 1;
      final closed = fence.closes(source.substring(offset, end).trim());
      offset = end;
      if (closed) break;
    }
    visible.write(source.substring(markup.start, offset));
  }
  return (visible..write(source.substring(offset))).toString();
}

/// De AI-commando's voor het commandopalet. Top-level zodat ze niet op het
/// plafond van `_MainLayoutState` drukken — zelfde patroon als
/// [collabPaletteCommands].
List<PaletteCommand> aiPaletteCommands(
  BuildContext context,
  WidgetRef ref,
  AppLocalizations l10n,
  Deck deck,
  DeckNotifier deckNotifier,
) => [
  if (isDesktopNative && deck.slides.isNotEmpty)
    PaletteCommand(
      label: l10n.d('Beoordelen met Laya'),
      icon: Icons.fact_check_outlined,
      keywords: const ['laya', 'ollaya', 'review', 'beoordelen'],
      onInvoke: () => _reviewSlideWithLaya(context, ref),
    ),
  PaletteCommand(
    label: l10n.d('Wis AI-alt-teksten'),
    icon: Icons.auto_delete_outlined,
    keywords: const ['ai', 'alt', 'accessibility', 'undo'],
    enabled: deckNotifier.aiGeneratedAltTextCount > 0,
    onInvoke: () => clearAiAltTexts(context, ref),
  ),
  PaletteCommand(
    label: l10n.d('Vertaal met AI'),
    icon: Icons.translate,
    keywords: const ['ai', 'translate', 'vertalen', 'taal', 'language'],
    enabled:
        ref.read(settingsProvider).aiSettings.isConfigured &&
        deck.slides.isNotEmpty,
    onInvoke: () => translateDeckWithAi(context, ref),
  ),
];

/// De AI-items voor het ⋮-menu. Laya heeft een eigen lokale verbinding.
List<PopupMenuEntry<String>> aiShellMenuEntries(
  WidgetRef ref,
  AppLocalizations l10n,
) => [
  if (isDesktopNative && ref.read(deckProvider).deck?.slides.isNotEmpty == true)
    shellMenuItem(
      'review_laya',
      Icons.fact_check_outlined,
      l10n.d('Beoordelen met Laya'),
    ),
  if (ref.read(settingsProvider).aiSettings.isConfigured)
    shellMenuItem('translate_ai', Icons.translate, l10n.d('Vertaal met AI…')),
];
