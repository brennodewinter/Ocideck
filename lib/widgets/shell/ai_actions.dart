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

/// Opens an editable text snapshot of the active slide for a local review.
Future<void> _reviewSlideWithLaya(BuildContext context, WidgetRef ref) async {
  final deck = ref.read(deckProvider).deck;
  if (!isDesktopNative || deck == null || deck.slides.isEmpty) return;
  final editor = ref.read(editorProvider);
  final slide =
      deck.slides[editor.selectedIndex.clamp(0, deck.slides.length - 1)];
  final markdown =
      editor.markdownScope == MarkdownScope.slide &&
          editor.hasMarkdownDraft &&
          editor.markdownDraftSlideId == slide.id
      ? editor.markdownBuffer
      : ref
            .read(markdownServiceProvider)
            .generateSlide(
              slide.copyWith(
                notes: '',
                audioPath: '',
                videoPath: '',
                videoCaptions: '',
              ),
              forExport: true,
            );
  await showLayaReviewDialog(
    context,
    text: visibleMarkdownText(markdown).trim(),
  );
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
