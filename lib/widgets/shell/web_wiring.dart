part of '../app_shell.dart';

/// Web-wiring rond formulieruitnodigingen, de `?deck=`-deeplink (#2826)
/// en de postMessage-browserkoppeling (#2827). Losse top-level functies in
/// dezelfde library — [_AppShellState] riep ze als methodes aan, maar ze
/// dragen geen eigen widget-state en droegen alleen bij aan de omvang van
/// die klasse. `isMounted` gaat mee als callback omdat een top-level
/// functie zelf geen `mounted` heeft.
///
/// Het stuk dat UI én de openpoort raakt ([answerMarkdownTransfer]) staat
/// apart als gewone library — een `part` is niet los te testen.

/// De postMessage-browserkoppeling (#2827): een insluitende site kan één
/// Markdown-tekst aanbieden. Top-level in deze library — er is maar één
/// AppShell, en de bridge bewaakt geen UI-state.
MarkdownTransferBridge? _markdownTransferBridge;

/// Opent een vastgelegde formulieruitnodiging of de gewone `?deck=`-deeplink.
Future<void> _openWebDeepLink(
  BuildContext context,
  WidgetRef ref,
  bool Function() isMounted,
  String? invitation,
) async {
  if (!isMounted()) return;
  if (invitation == null) {
    await _openDeckDeepLink(context, ref, isMounted);
    return;
  }
  await showFormIntakeInvitationDialog(
    context,
    initialLink: invitation,
    onOpenPath: (path) =>
        ref.read(tabsProvider.notifier).openFileByPath(path).then((_) {}),
    onOpenText: (text, session) => ref
        .read(tabsProvider.notifier)
        .newDocumentFromMarkdown(text, intakeSession: session),
  );
}

/// Web-deeplink: `?deck=<url>` haalt de presentatie op en opent haar —
/// één link deelt zo de app én de inhoud. De volledige importpoort
/// (CORS/hulppunt, veiligheidsscan met alarm, marp-controle) blijft gelden.
Future<void> _openDeckDeepLink(
  BuildContext context,
  WidgetRef ref,
  bool Function() isMounted,
) async {
  if (!isWebPlatform || !isMounted()) return;
  final deckUrl = deckDeepLinkFrom(Uri.base);
  if (deckUrl == null) return;
  final file = OciServeFileSource.from(Uri.base, deckUrl);
  if (file != null) {
    replaceAddressBar(withoutDeckParam(Uri.base));
    await _openOciServeFile(context, ref, file);
    return;
  }
  if (isOciServeShareUrl(deckUrl)) {
    replaceAddressBar(withoutDeckParam(Uri.base));
    await tryOpenOciServeShare(context, ref, deckUrl);
    return;
  }
  // De deck-deeplink kent geen inhoudsrouter: een feed-URL is hier gewoon
  // geen presentatie en krijgt de eerlijke misluk-melding.
  final result = (await _importUrlWeb(context, ref, deckUrl)).result;
  // Besluit (#2826): bij een geopend deck wissen we `?deck=` uit de
  // adresbalk — anders haalt elke herlading het bestand opnieuw binnen
  // als extra tabblad. Bij een míslukte open blijft hij bewust staan:
  // dan is herladen om opnieuw te proberen juist het nuttige gedrag.
  if (result == OpenResult.opened) {
    replaceAddressBar(withoutDeckParam(Uri.base));
  }
}

/// Bestanden levert een naam naast de bytes. Gebruik dezelfde poorten
/// als bij kiezen en slepen, inclusief de importmodule en bevestiging.
Future<void> _openOciServeFile(
  BuildContext context,
  WidgetRef ref,
  OciServeFileSource source,
) async {
  final file = await source.read();
  if (!context.mounted) return;
  if (file == null) {
    _reportOpenFailure(
      ScaffoldMessenger.of(context),
      context.l10n,
      OpenResult.unreadable,
    );
    return;
  }
  final (:bytes, :name) = file;
  final ext = p.posix.extension(name).toLowerCase();
  if (ext == '.pdf') {
    await _openPdfBytes(context, bytes, name);
    return;
  }
  switch (droppedKind(name)) {
    case DroppedKind.document:
    case DroppedKind.presentation:
      await importDroppedFiles(context, ref, [file]);
      return;
    case DroppedKind.media:
      if (await openMediaBytesIfMedia(context, bytes, name)) return;
    case DroppedKind.image:
      final accepted = prepareImportedImageBytes(bytes, name: name);
      if (accepted != null) {
        final image = ImageService.storeWebImage(accepted, name: name);
        final path = image.path;
        if (path == null) {
          showErrorSnackBar(
            ScaffoldMessenger.of(context),
            context.l10n,
            webAssetBudgetMessage(context.l10n),
          );
          return;
        }
        ref
            .read(tabsProvider.notifier)
            .newDeckInNewTab(
              stemOfFileName(name),
              slides: [Slide.create(SlideType.image).copyWith(imagePath: path)],
            );
        return;
      }
    case DroppedKind.deck:
    case null when ext == '.markdown' || ext == '.txt':
      final result = await ref
          .read(tabsProvider.notifier)
          .openDeckFromBytes(bytes, name, remoteOrigin: source.uri.toString());
      if (!context.mounted) return;
      _reportOpenFailure(
        ScaffoldMessenger.of(context),
        context.l10n,
        result,
        reason: ref.read(openFailureProvider),
      );
      return;
    case null:
      break;
  }
  if (!context.mounted) return;
  _reportOpenFailure(
    ScaffoldMessenger.of(context),
    context.l10n,
    OpenResult.unreadable,
  );
}

/// Start de postMessage-browserkoppeling (#2827): luistert naar een
/// insluitende site en stuurt elke aanbieding via
/// [inboundMarkdownRequestProvider] aan de toestemmingsvraag. De bridge
/// bewaakt het protocol (init → ready → één overdracht); vóór
/// `ocideck:ready` gaat geen tekst de openpoort in.
void _initMarkdownTransfer(WidgetRef ref, bool Function() isMounted) {
  if (!isWebPlatform) return;
  unawaited(() async {
    final origins = await fetchTrustedMessageOrigins();
    final bridge = MarkdownTransferBridge(
      trustedOrigins: origins,
      onRequest: (request) {
        // De luisteraar overleeft de shell; zonder deze check schrijft een
        // laat binnenkomend bericht op een weggegooide ref.
        if (!isMounted()) return;
        ref.read(inboundMarkdownRequestProvider.notifier).state = request;
      },
    );
    startMarkdownListener(bridge.handleMessage);
    if (isMounted()) _markdownTransferBridge = bridge;
  }());
}

/// Een externe website biedt Markdown aan via postMessage (#2827): de
/// toestemmingsvraag met de origin, en pas na "Openen" dezelfde openpoort
/// als geplakte tekst. Het antwoord aan de site draagt nooit inhoud.
void _watchMarkdownTransferRequests(BuildContext context, WidgetRef ref) {
  ref.listen<InboundMarkdownRequest?>(inboundMarkdownRequestProvider, (
    _,
    request,
  ) {
    if (request == null) return;
    ref.read(inboundMarkdownRequestProvider.notifier).state = null;
    unawaited(
      answerMarkdownTransfer(context, ref, request, _markdownTransferBridge),
    );
  });
}
