part of '../app_shell.dart';

/// Webkoppeling voor formulieruitnodigingen, de `?deck=`-deeplink (#2826)
/// en postMessage (#2827).
///
/// Het stuk dat UI én de openpoort raakt ([answerMarkdownTransfer]) staat
/// apart als gewone library — een `part` is niet los te testen.

/// De postMessage-browserkoppeling (#2827): een insluitende site kan één
/// Markdown-tekst aanbieden. Top-level in deze library — er is maar één
/// AppShell, en de bridge bewaakt geen UI-state.
MarkdownTransferBridge? _markdownTransferBridge;

/// De toestemmingspoort bouwt de shell pas na akkoord. Wacht vervolgens
/// op de voorkeuren vóór we de keuze overnemen. Wordt de shell tijdens
/// het wachten vervangen, dan kan de nieuwe shell de keuze nog oppakken.
extension _WebLaunch on _AppShellState {
  Future<void> _openWebDeepLink() async {
    final invitation = widget.intakeInvitation;
    if (invitation != null) {
      await showFormIntakeInvitationDialog(
        context,
        initialLink: invitation,
        onOpenPath: (path) =>
            ref.read(tabsProvider.notifier).openFileByPath(path).then((_) {}),
        onOpenText: (text, session) => ref
            .read(tabsProvider.notifier)
            .newDocumentFromMarkdown(text, intakeSession: session),
      );
      return;
    }
    final launch = widget.webDeck;
    if (launch == null || !launch.pending) return;
    try {
      await ref.read(settingsProvider.notifier).ready;
      if (!mounted) return;
      final page = launch.take();
      if (page != null) await _openDeckDeepLink(context, ref, page);
    } catch (e, stack) {
      // Ook na het sluiten van het licentiescherm hoort een fout zichtbaar
      // te blijven. URL en bestandsinhoud horen niet in de log.
      logError(
        'OciDeck: openen via webkoppeling mislukt',
        e.runtimeType,
        stack,
      );
      if (mounted) {
        showErrorSnackBar(
          ScaffoldMessenger.of(context),
          context.l10n,
          context.l10n.d('Kon dit bestand niet openen.'),
        );
      }
    } finally {
      _finishWebLaunch();
    }
  }
}

/// De adresbalk is geen opslag voor de openopdracht. Ook als de browser de
/// geschiedenis niet laat aanpassen, moet het gekozen bestand nog openen.
void _clearDeckLink(String url) {
  if (!isWebPlatform) return;
  try {
    final current = Uri.base;
    if (deckDeepLinkFrom(current) == url) {
      replaceAddressBar(withoutDeckParam(current));
    }
  } catch (e) {
    logWarning('OciDeck: adresbalk kon niet worden bijgewerkt', e.runtimeType);
  }
}

/// Web-deeplink: kies de bestaande lees- of importroute voor de oorspronkelijke
/// pagina. Een nadere navigatie kan de bron niet vervangen.
Future<void> _openDeckDeepLink(
  BuildContext context,
  WidgetRef ref,
  Uri page,
) async {
  final deckUrl = deckDeepLinkFrom(page);
  if (deckUrl == null) return;
  final file = OciServeFileSource.from(page, deckUrl);
  if (file != null) {
    _clearDeckLink(deckUrl);
    await _openOciServeFile(context, ref, file);
    return;
  }
  if (isOciServeShareUrl(deckUrl)) {
    _clearDeckLink(deckUrl);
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
    _clearDeckLink(deckUrl);
  }
}

/// Bestanden levert een naam naast de bytes. Gebruik dezelfde poorten
/// als bij kiezen en slepen, inclusief de importmodule en bevestiging.
Future<void> _openOciServeFile(
  BuildContext context,
  WidgetRef ref,
  OciServeFileSource source, {
  bool resumed = false,
}) async {
  int? status;
  final file = await source.read(onStatus: (value) => status = value);
  if (!context.mounted) return;
  if (file == null) {
    if (status == 401 && !resumed && context.mounted) {
      final login = source.uri.resolve('/files/');
      final again = await promptOciServeLogin(context, login);
      if (again && context.mounted) {
        await _openOciServeFile(context, ref, source, resumed: true);
      }
      return;
    }
    final l10n = context.l10n;
    showErrorSnackBar(ScaffoldMessenger.of(context), l10n, switch (status) {
      401 => l10n.d('Meld u opnieuw aan bij OciServe.'),
      403 => l10n.d('U hebt geen toegang tot deze bestanden of deze actie.'),
      _ => l10n.d('Kon dit bestand niet openen.'),
    });
    return;
  }
  await source.indexRelativeAssets();
  if (!context.mounted) return;
  final (:bytes, :name) = file;
  final ext = p.posix.extension(name).toLowerCase();
  if (ext == '.pdf') {
    await _openPdfBytes(context, bytes, name);
    return;
  }
  switch (droppedKind(name)) {
    case DroppedKind.document:
      await importDocument(context, fileOverride: file, server: source);
      return;
    case DroppedKind.presentation:
      await importPresentation(
        context,
        ref,
        fileOverride: file,
        server: source,
      );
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
        final tabs = ref.read(tabsProvider.notifier);
        tabs.newDeckInNewTab(
          stemOfFileName(name),
          slides: [Slide.create(SlideType.image).copyWith(imagePath: path)],
        );
        final notifier = tabs.currentState.current!.deckNotifier;
        notifier.serverFile = OciServeEdit.open(name, bytes, source: source);
        final state = notifier.currentState;
        notifier.markBrowserSaved(state.deck!, state.revision);
        refreshServerTab(tabs);
        return;
      }
    case DroppedKind.deck:
    case null when ext == '.markdown' || ext == '.txt':
      final result = await ref
          .read(tabsProvider.notifier)
          .openDeckFromBytes(
            bytes,
            name,
            remoteOrigin: source.uri.toString(),
            serverFile: OciServeEdit.open(name, bytes, source: source),
          );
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
