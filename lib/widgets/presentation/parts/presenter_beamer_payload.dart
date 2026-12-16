// Part of the fullscreen_presenter library — see ../fullscreen_presenter.dart.
// Split out for navigability; all imports live in the main library file.
part of '../fullscreen_presenter.dart';

enum _PresentationScreens { single, dual, waylandFallback }

enum _WaylandChoice { single, html, retry }

enum _AudienceSupport { available, requiresX11, unknown }

@visibleForTesting
Future<bool> Function()? debugCanCreateLinuxAudience;

Future<_AudienceSupport> _nativeAudienceSupport() async {
  final check = debugCanCreateLinuxAudience;
  if (!isLinuxDesktop && check == null) return _AudienceSupport.available;
  try {
    final available = await (check ?? WindowController.canCreateLinuxAudience)()
        .timeout(const Duration(milliseconds: 500));
    return available
        ? _AudienceSupport.available
        : _AudienceSupport.requiresX11;
  } catch (error) {
    logWarning('Presenter: GTK backend could not be determined', error);
    return _AudienceSupport.unknown;
  }
}

// Alleen de systeempakketten installeren deze starter. Verwijs vanuit een
// AppImage, Flatpak of losse bundel nooit naar een andere installatie.
@visibleForTesting
String? linuxAudienceCommand({required String executable, String? display}) =>
    executable == '/usr/lib/ocideck/ocideck' &&
        display?.trim().isNotEmpty == true
    ? 'GDK_BACKEND=x11 /usr/bin/ocideck'
    : null;

Widget _screenChoiceText(
  BuildContext context,
  _AudienceSupport support, {
  required bool htmlNeedsSave,
}) {
  final l10n = context.l10n;
  final requiresX11 = support == _AudienceSupport.requiresX11;
  final command = requiresX11 && isLinuxDesktop
      ? linuxAudienceCommand(
          executable: Platform.resolvedExecutable,
          display: Platform.environment['DISPLAY'],
        )
      : null;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        requiresX11
            ? l10n.d(
                'OciDeck ziet meerdere schermen. Voor een apart publieksvenster op Linux is X11 of XWayland nodig. Met Doorgaan presenteer je alleen op dit scherm.',
              )
            : l10n.d(
                'OciDeck kon de schermmodus niet controleren. Probeer het opnieuw of kies Doorgaan om alleen op dit scherm te presenteren.',
              ),
      ),
      if (htmlNeedsSave) ...[
        const SizedBox(height: 12),
        Text(l10n.d('Eerst opslaan. Daarna kun je exporteren.')),
      ],
      if (command != null) ...[
        const SizedBox(height: 12),
        Text(
          l10n.d(
            'Sla je werk op en sluit OciDeck volledig af. Start OciDeck daarna vanuit een terminal met deze opdracht.',
          ),
        ),
        const SizedBox(height: 8),
        SelectableText(command, textDirection: TextDirection.ltr),
      ],
    ],
  );
}

Future<_PresentationScreens?> _choosePresentationScreens(
  BuildContext context, {
  bool htmlNeedsSave = false,
  Future<void> Function()? onHtmlExport,
}) async {
  while (context.mounted) {
    final support = await _nativeAudienceSupport();
    if (!context.mounted) return null;
    if (support == _AudienceSupport.available) return _PresentationScreens.dual;
    final l10n = context.l10n;
    final choice = await showDialog<_WaylandChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(l10n.d('Presenteren')),
        content: _screenChoiceText(
          dialogContext,
          support,
          htmlNeedsSave: htmlNeedsSave && onHtmlExport == null,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              MaterialLocalizations.of(dialogContext).cancelButtonLabel,
            ),
          ),
          if (support == _AudienceSupport.unknown)
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _WaylandChoice.retry),
              child: Text(l10n.d('Opnieuw proberen')),
            ),
          if (onHtmlExport != null)
            TextButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _WaylandChoice.html),
              child: Text(l10n.t('exportAsHtml')),
            ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, _WaylandChoice.single),
            child: Text(l10n.d('Doorgaan')),
          ),
        ],
      ),
    );
    if (choice == _WaylandChoice.retry) continue;
    if (choice == _WaylandChoice.html && context.mounted) {
      await onHtmlExport?.call();
    }
    return choice == _WaylandChoice.single
        ? _PresentationScreens.waylandFallback
        : null;
  }
  return null;
}

typedef _AudienceSyncSnapshot = ({
  int index,
  int blank,
  int richTextPage,
  int stepIndex,
  int menuCategory,
  double timelineView,
  int timedPhase,
  int countdown,
});

Future<void> _setAudienceVideoPlaying(
  _FullscreenPresenterState state,
  bool playing,
) async {
  try {
    await AudienceMethod.videoPlayback.send({
      'index': state._index,
      'seq': state._audienceSync.sequence,
      'playing': playing,
    });
  } catch (error) {
    logWarning('FullscreenPresenter: audience video command failed', error);
  }
}

void _syncPresenterAudience(
  _FullscreenPresenterState state, {
  bool force = false,
}) {
  if (state.widget.audience?.isClosed != false) return;
  final snapshot = (
    index: state._index,
    blank: state._blankCode,
    richTextPage: state._richTextPage,
    stepIndex: state._stepIndex,
    menuCategory: state._menuCategory,
    timelineView: state._timelineSync.controller.fraction,
    timedPhase: state.widget.presentationTiming.enabled
        ? state._timedSession.phase.index
        : -1,
    countdown: state._timedSession.countdown,
  );
  final indexChanged = state._audienceSync.indexChanged(snapshot);
  if (!state._audienceSync.begin(snapshot, force: force)) return;
  state._audienceSync.waitForDelivery(
    AudienceMethod.update.send({
      'seq': state._audienceSync.nextSequence,
      'index': snapshot.index,
      'blank': snapshot.blank,
      'richTextPage': snapshot.richTextPage,
      'stepIndex': snapshot.stepIndex,
      'menuCategory': snapshot.menuCategory,
      'timelineView': snapshot.timelineView,
      'timedPhase': snapshot.timedPhase,
      'countdown': snapshot.countdown,
    }),
    () => state._syncAudience(),
  );
  if (!indexChanged) return;
  state._chartHover.setLocal(null);
  state._chartHover.setExternal(null);
  state._pushInk();
}

/// Houdt verzendstatus en een begrensde snelle herkansing voor de beamer bij.
///
/// De presentator blijft hierdoor alleen verantwoordelijk voor zijn huidige
/// toestand. Transportboekhouding hoort niet in die al grote widget state.
class _AudienceSyncTracker {
  final available = ValueNotifier<bool?>(null);
  _AudienceSyncSnapshot? _last;
  Timer? _deadline;
  Timer? _retry;
  bool _retrying = false;
  int _sequence = 0;

  int get sequence => _sequence;
  int get nextSequence => ++_sequence;

  /// Eigen teller voor de momentopnamen van tabel en checklist: die zijn niet
  /// aan de dia-update gebonden, maar een oudere mag een nieuwere niet wissen.
  int _contentSequence = 0;
  int get nextContentSequence => ++_contentSequence;

  bool indexChanged(_AudienceSyncSnapshot snapshot) =>
      snapshot.index != _last?.index;

  bool begin(_AudienceSyncSnapshot snapshot, {required bool force}) {
    if (!force && snapshot == _last) return false;
    // Optimistisch onthouden voorkomt dubbel zenden bij twee builds terwijl
    // dezelfde method-channel-aanroep nog onderweg is.
    _last = snapshot;
    return true;
  }

  void waitForDelivery(Future<Object?> response, VoidCallback retry) {
    _deadline?.cancel();
    _retry?.cancel();
    if (available.value == true) available.value = null;
    const timeout = Duration(seconds: 2);
    final deadline = Timer(timeout, () {
      _deadline = null;
      _failed(
        TimeoutException('Audience window did not respond', timeout),
        retry,
      );
    });
    _deadline = deadline;
    unawaited(
      response.then<void>(
        (_) {
          if (_deadline != deadline) return;
          deadline.cancel();
          _deadline = null;
          _retrying = false;
          available.value = true;
        },
        onError: (Object error, StackTrace _) {
          if (_deadline != deadline) return;
          deadline.cancel();
          _deadline = null;
          _failed(error, retry);
        },
      ),
    );
  }

  void invalidate() {
    _cancelTimers();
    _last = null;
    _retrying = false;
  }

  void _failed(Object error, VoidCallback retry) {
    logWarning('FullscreenPresenter: audience window sync failed', error);
    final retryable =
        error is TimeoutException ||
        (error is WindowChannelException &&
            const {
              'CHANNEL_UNREGISTERED',
              'CHANNEL_NOT_FOUND',
              'NO_HANDLER',
            }.contains(error.code));
    if (!retryable || _retrying) {
      // Bewaar de laatste poging tot de gebruiker navigeert of de beamer
      // zich meldt. Een herbouw mag geen nieuwe reeks pogingen starten.
      available.value = false;
      _retrying = false;
      return;
    }
    _last = null;
    _retrying = true;
    _retry?.cancel();
    _retry = Timer(const Duration(milliseconds: 100), retry);
  }

  void _cancelTimers() {
    _deadline?.cancel();
    _deadline = null;
    _retry?.cancel();
  }

  void disconnected() {
    _cancelTimers();
    available.value = false;
  }

  void dispose() {
    _cancelTimers();
    available.dispose();
  }
}

/// Owns the timeline viewport and its throttled audience transport.
///
/// Keeping this session-only concern outside [_FullscreenPresenterState] means
/// navigation only says "reset"; it does not also carry channel bookkeeping.
class _TimelineViewSync {
  _TimelineViewSync(this.audience, this.index) {
    controller.addListener(_broadcast);
  }

  final AudienceWindowHandle? audience;
  final int Function() index;
  final TimelineViewController controller = TimelineViewController();
  double? _lastSent;

  void reset() {
    _lastSent = null;
    controller.setFraction(0);
    _broadcast();
  }

  void _broadcast() {
    if (audience?.controller == null) return;
    final fraction = controller.fraction;
    if (_lastSent != null && (fraction - _lastSent!).abs() < 0.005) return;
    _lastSent = fraction;
    AudienceMethod.timelineView
        .send({'index': index(), 'fraction': fraction})
        .catchError((Object e) {
          logWarning('FullscreenPresenter: timeline view sync failed', e);
          return null;
        });
  }

  void dispose() {
    controller.removeListener(_broadcast);
    controller.dispose();
  }
}

/// Guards teardown of the secondary audience window so native close is only
/// invoked once (double-close on Linux can crash the embedder).
class AudienceWindowHandle {
  AudienceWindowHandle(
    this.controller, {
    this.displayId,
    bool? parkOnClose,
    Future<void> Function(AudienceWindowController controller)? closeImpl,
  }) : _closeImpl =
           closeImpl ??
           ((c) => (parkOnClose ?? isLinuxDesktop) ? _park(c) : c.close());

  /// Het geparkeerde publieksvenster van deze sessie. Op X11 vernietigt
  /// sluiten-via-destroy het tweede FlView — met GTK's GLX-context als dader
  /// kan dat het hele proces eindigen (flutter/flutter#196709). De engine
  /// blijft daarom bestaan: verbergen bij sluiten, hergebruiken bij de
  /// volgende presentatie met een verse envelop (#3540).
  static WindowController? _parked;
  static Future<void>? _lateParking;
  static bool _openingX11 = false;

  /// Testnaad: het geparkeerde venster is sessie-state; een test begint zonder.
  @visibleForTesting
  static void debugClearParked() {
    _parked = null;
    _lateParking = null;
    _openingX11 = false;
  }

  /// Testnaad: forceer de in-process route waar het platform anders het
  /// beamerkindproces (#3648, #3653) zou starten — de testsuite spawnt geen
  /// echte processen en mockt de in-process kanalen.
  @visibleForTesting
  static bool debugForceInProcessAudience = false;

  static const _windowTimeout = Duration(seconds: 2);
  static const _placementTimeout = Duration(seconds: 5);

  static Future<void> _park(AudienceWindowController c) async {
    // Retain the identity even if the native hide response fails or times out.
    if (c is InProcessAudienceController) _parked = c.inner;
    await c.hide();
  }

  static Future<AudienceWindowHandle> open(
    String arguments, {
    bool? parkOnClose,
  }) async {
    // Op Windows en macOS is het publieksvenster een eigen kindproces
    // (#3648, #3653): een tweede engine in hetzelfde proces legt bij een
    // crash de hele app plat. De kanalen brugt de socketlink; venster-
    // commando's voert het kind op zijn eigen venster uit. Parkeren is een
    // X11-workaround en geldt hier niet.
    if (!kIsWeb &&
        !debugForceInProcessAudience &&
        (Platform.isWindows || Platform.isMacOS)) {
      return _openSocketAudience(arguments);
    }
    final park = parkOnClose ?? isLinuxDesktop;
    if (!park) return _openInProcess(arguments, park: false);

    // Op X11 mag maar één engine de ontvanger van ocideck/audience zijn.
    // Een timeout annuleert de native aanmaak niet. Wacht bij een herstart
    // kort op het parkeren van die engine, ook als het antwoord nog uitblijft.
    if (_openingX11) throw StateError('Audience window is already opening');
    _openingX11 = true;
    try {
      final pending = _lateParking;
      if (pending != null) {
        await pending.timeout(_windowTimeout);
        _lateParking = null;
      }
      return await _openInProcess(arguments, park: true);
    } finally {
      _openingX11 = false;
    }
  }

  static Future<AudienceWindowHandle> _openInProcess(
    String arguments, {
    required bool park,
  }) async {
    final parked = _parked;
    if (park && parked != null) {
      try {
        await parked.hide().timeout(_windowTimeout);
        await AudienceMethod.reopen
            .send({'envelope': jsonDecode(arguments) as Map<String, Object?>})
            .timeout(_windowTimeout);
        _parked = null;
        return AudienceWindowHandle(
          InProcessAudienceController(parked),
          parkOnClose: park,
        );
      } on Object {
        final windows = await WindowController.getAll().timeout(_windowTimeout);
        if (windows.any((window) => window.windowId == parked.windowId)) {
          rethrow;
        }
        if (identical(_parked, parked)) _parked = null;
      }
    }
    final configuration = WindowConfiguration(
      arguments: arguments,
      hiddenAtLaunch: true,
    );
    final creating = isLinuxDesktop
        ? WindowController.createLinuxAudience(configuration)
        : WindowController.create(configuration);
    final opening = creating.then(
      (controller) => AudienceWindowHandle(
        InProcessAudienceController(controller),
        parkOnClose: park,
      ),
    );
    try {
      return await opening.timeout(_placementTimeout);
    } on TimeoutException {
      // Ook een te laat aangemaakt X11-venster blijft verborgen en moet
      // volgens dezelfde parkeerregels herbruikbaar zijn.
      final cleanup = opening.then<void>(
        (handle) => handle.close(),
        onError: (Object _) {},
      );
      if (park) _lateParking = cleanup;
      unawaited(cleanup);
      rethrow;
    }
  }

  /// Spawn het beamerproces en handhaaf de socketlink (#3648, #3653). De
  /// envelop reist via de link zodra de handdruk staat — de lengte van de
  /// deckpayload zou aan de commandoregelgrens kunnen raken.
  static Future<AudienceWindowHandle> _openSocketAudience(
    String arguments,
  ) async {
    final envelope = jsonDecode(arguments) as Map<String, Object?>;
    final link = await BeamerLink.listen();
    link.envelope = envelope;
    Process? process;
    try {
      // Het kind draait dezelfde app en gebruikt dezelfde profiel- en
      // appdatamappen voor de instellingen en het eigen logbestand.
      process = await Process.start(
        Platform.resolvedExecutable,
        ['multi_window', 'sock', '${link.port}', link.token],
        includeParentEnvironment: true,
        runInShell: false,
      );
      // Process.start geeft het kind pijpen in plaats van geërfde stdio —
      // zonder drainage vult de buffer met logregels en blokkeert het kind
      // op een write.
      unawaited(process.stdout.drain<void>());
      unawaited(process.stderr.drain<void>());
      logInfo('beamer: kindproces gestart');
      await link.accept(childExit: process.exitCode);
      logInfo('beamer: handdruk voltooid');
      // De protocolekanalen van dit proces wijzen vanaf hier naar de link —
      // AudienceMethod.send bereikt het kind, PresenterMethod keert terug.
      audienceChannel = link.channel('a');
      presenterChannel = link.channel('p');
    } catch (e) {
      process?.kill();
      await link.close();
      rethrow;
    }
    return AudienceWindowHandle(
      SocketAudienceController(link, process),
      parkOnClose: false,
    );
  }

  final AudienceWindowController controller;

  /// Last successfully placed audience identity; session-only, never an index.
  String? displayId;
  String? _presenterId;
  Timer? _displayCheck;
  final Future<void> Function(AudienceWindowController controller) _closeImpl;
  bool _closed = false;

  bool get isClosed => _closed || controller.isGone;

  /// Detecteer ook bij een stilstaande dia dat het proces of een van de
  /// twee gekozen schermen weg is. Een overgebleven derde scherm telt niet.
  void onDisconnect(VoidCallback callback) {
    stopWatching();
    if (controller case final SocketAudienceController child) {
      unawaited(
        child.link.done.then((_) {
          stopWatching();
          if (!_closed) callback();
        }),
      );
    }
    if (_presenterId == null || displayId == null || isClosed) return;
    var checking = false;
    var empty = false;
    _displayCheck = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (checking || isClosed) return;
      checking = true;
      final pair = (_presenterId, displayId);
      final live = await captureDisplaySnapshot();
      checking = false;
      // Een schermwissel vervangt beide rollen. Een momentopname van vóór
      // de wissel zegt niets over de nieuwe plaatsing.
      if (!timer.isActive || isClosed || pair != (_presenterId, displayId)) {
        return;
      }
      // De eerste lege lijst kan ook een tijdelijke uitleesfout zijn.
      if (live.displays.isEmpty && !empty) {
        empty = true;
        return;
      }
      empty = false;
      if (live.find(_presenterId) != null && live.find(displayId) != null) {
        return;
      }
      logWarning('beamer: gekozen scherm niet meer beschikbaar');
      callback();
      await close();
    });
  }

  void stopWatching() {
    _displayCheck?.cancel();
    _displayCheck = null;
  }

  /// Records a new audience identity only after native placement succeeds.
  Future<void> cover(
    DisplaySnapshot snapshot, {
    DisplayInfo? presenter,
    DisplayInfo? target,
  }) async {
    if (isClosed) throw StateError('Audience window is closed');
    final display = await coverAudienceDisplay(
      controller,
      snapshot,
      presenter: presenter,
      target: target,
    ).timeout(_placementTimeout);
    if (isClosed) throw StateError('Audience closed during display placement');
    _presenterId = (presenter ?? snapshot.presenter)?.nativeId;
    displayId = display.nativeId;
    logInfo('beamer: schermplaatsing bevestigd');
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    stopWatching();
    try {
      // Een vastzittende platform-thread (o.a. Wayland onder Hyprland, #3149)
      // laat de kanaalreactie nooit terugkomen; zonder grens hing het hele
      // afsluitpad en bleef de presentator "bevroren" volledig scherm staan.
      await _closeImpl(controller).timeout(_windowTimeout);
    } catch (e) {
      logWarning('AudienceWindowHandle.close: audience window', e);
    }
  }
}

String _audienceWindowArguments({
  required String markdown,
  required String? projectPath,
  required String? remoteAssetBase,
  required int initialIndex,
  required Map<String, dynamic> inkByIndex,
  required bool showClassificationWatermark,
  required bool allowRemoteMedia,
  required ThemeProfile themeProfile,
  required Map<String, ThemeProfile> slideStyles,
  required MarpStyle marpStyle,
  required CockpitColorScheme cockpitColorScheme,
}) => jsonEncode({
  'markdown': markdown,
  'projectPath': projectPath,
  'remoteAssetBase': remoteAssetBase,
  'index': initialIndex,
  'ink': inkByIndex,
  'classificationWatermarkEnabled': showClassificationWatermark,
  'allowRemoteMedia': allowRemoteMedia,
  // Styling travels beside the readable Markdown because the audience window
  // has no other source for the active profiles.
  beamerStyleProfileKey: themeProfile.toJson(),
  // De diastijlen van de stijlwissel (#2996): per naam het hele profiel — het
  // publieksscherm heeft geen instellingen om ze zelf op te zoeken.
  beamerStyleProfilesKey: {
    for (final e in slideStyles.entries) e.key: e.value.toJson(),
  },
  'marpStyle': marpStyle.toJson(),
  'cockpitColorScheme': cockpitColorScheme.toJson(),
});

/// The markdown payload for the audience window: the slides and the TLP level.
///
/// This payload never touches disk, so everything the beamer cannot look up for
/// itself has to travel with it. Chart data is therefore inlined: a chart that
/// links its data through `source` would otherwise arrive as a bare relative
/// reference the beamer cannot resolve, and render as an empty plot.
///
/// De styling reist er náást mee, niet erin. Ze stond tot 0.1.0 als base64 in
/// de front matter van deze payload, en dat was het laatste stukje base64 dat
/// de markdown-generator kon produceren. Het profiel hoort niet in een
/// document dat een teksteditor moet kunnen lezen; de boodschap naar het
/// tweede venster is een JSON-envelop en heeft er al een veld voor
/// ([beamerStyleProfileKey]).
String buildBeamerMarkdown({
  required List<Slide> slides,
  required String? projectPath,
  // Het profiel staat óók in het Deck: zonder logoPath schrijft de serialisator
  // nooit `no-logo`, en zou het publieksvenster de per-dia logo-opt-out
  // verliezen terwijl de presentator hem wel toepast (#2172).
  required ThemeProfile themeProfile,
  TlpLevel tlp = TlpLevel.none,
  String organization = '',
  String reportLanguage = '',
  ImprovementY01Metric improvementY01 = ImprovementY01Metric.empty,
  PageSizeSpec? slideSize,
}) => MarkdownService().generateDeck(
  Deck(
    title: 'Presentatie',
    // Notities blijven lokaal; ook de transportkopie bevat alleen publieksinhoud.
    slides: [for (final slide in slides) slide.copyWith(notes: '')],
    projectPath: projectPath,
    themeProfile: themeProfile,
    tlp: tlp,
    organization: organization,
    language: reportLanguage,
    improvementY01Metric: improvementY01,
    slideSize: slideSize,
  ),
  inlineChartData: true,
);

/// Mermaid-kijkstand delen met het publieksvenster. Hoort bij [_sendMermaidView]
/// hierboven; als extension op [_FullscreenPresenterState] omdat het de
/// presentertoestand leest die in het hoofdbestand leeft.
extension _PresenterMermaidBroadcast on _FullscreenPresenterState {
  /// Listener op [_mermaidView]: deelt de kijkstand met het publieksvenster en
  /// onthoudt de laatst verzonden waarde voor de throttle. Zie [_sendMermaidView].
  void _broadcastMermaidView() {
    _lastSentMermaidView = _sendMermaidView(
      audience: widget.audience,
      controller: _mermaidView,
      index: _index,
      lastSent: _lastSentMermaidView,
    );
  }

  /// Listener op [_chartHover]: deelt de eigen hover met het publieksvenster.
  /// Leest alleen [ChartHoverController.local] — een van de beamer ontvangen
  /// hover (extern) verandert `local` niet, dus wordt hij niet teruggekaatst.
  void _broadcastChartHover() {
    final hover = _chartHover.local;
    final seq = _chartHoverStream.nextFor(hover);
    if (seq == null) return;
    _sendChartHover(
      audience: widget.audience,
      hover: hover,
      index: _index,
      sequence: seq,
    );
  }

  /// Een 'chartHover' van het beamervenster: toon dezelfde markering op de
  /// presenter-dia, mits het venster nog op onze dia staat (een late hover mag
  /// nooit op een andere dia belanden).
  void _applyBeamerChartHover(Map<String, Object?> args) {
    if (!_chartHoverStream.accept((args['seq'] as num?)?.toInt())) return;
    if ((args['index'] as num).toInt() == _index) {
      _chartHover.setExternal(ChartHover.fromJson(args['hover']));
    }
  }
}

/// Stuurt de huidige lokale grafiek-hover naar het publieksvenster (#930-stijl,
/// naast [_sendMermaidView]). Alleen bij een echte wijziging: de hover verspringt
/// pas als de aanwijzer een andere reeks/punt/taartpunt raakt, dus is geen
/// tijd-throttle nodig. De index reist mee zodat het venster een late hover
/// nooit op een andere dia zet.
/// [sequence] maakt een snelle hover A -> B -> weg bestand tegen berichten die
/// door de vensterbrug buiten volgorde aankomen. Top-level, net als
/// [_sendMermaidView].
void _sendChartHover({
  required AudienceWindowHandle? audience,
  required ChartHover? hover,
  required int index,
  required int sequence,
}) {
  if (audience?.controller == null) return;
  AudienceMethod.chartHover
      .send({'seq': sequence, 'index': index, 'hover': hover?.toJson()})
      .catchError((Object e) {
        logWarning('FullscreenPresenter: chart hover sync failed', e);
        return null;
      });
}

/// Stuurt het lopende sessietotaal naar het publieksvenster (#2437), elke
/// overlay-tik en na een reset. Alleen in expliciete modus actief — daar is
/// het bedrag publiek opzet; het samengetelde tarief is dat trouwens ook,
/// dus de beamer mag het zien. Top-level, net als [_sendChartHover].
void _sendCostTick(
  AudienceWindowHandle? audience,
  PresentationCostSession? session,
  int run,
) {
  if (session == null || audience?.controller == null) return;
  AudienceMethod.costTick
      .send({
        'minor': session.currentCostMinor,
        'currency': session.currency.code,
        'eur': session.eurMinorOf(session.currentCostMinor),
        'run': run,
      })
      .catchError((Object e) {
        logWarning('FullscreenPresenter: cost tick sync failed', e);
        return null;
      });
}

/// Slide-index → geëncodeerde annotaties voor het beamervenster-argument.
/// Hoorde bij [FullscreenPresenter]; staat nu bij de enige aanroeper.
Map<String, dynamic> _annotationsBySlideIndex(
  List<Slide> slides,
  Map<String, List<InkStroke>> annotations,
) {
  final inkByIndex = <String, dynamic>{};
  for (var i = 0; i < slides.length; i++) {
    final strokes = annotations[slides[i].id];
    if (strokes != null && strokes.isNotEmpty) {
      inkByIndex['$i'] = encodeStrokes(strokes);
    }
  }
  return inkByIndex;
}

String _dualWindowArguments({
  required List<Slide> slides,
  required String? projectPath,
  required String? remoteAssetBase,
  required int initialIndex,
  required TlpLevel tlp,
  required String organization,
  required String reportLanguage,
  required ImprovementY01Metric improvementY01,
  required Map<String, List<InkStroke>> annotations,
  required bool showClassificationWatermark,
  required bool allowRemoteMedia,
  required ThemeProfile themeProfile,
  Map<String, ThemeProfile> slideStyles = const {},
  required MarpStyle marpStyle,
  required CockpitColorScheme cockpitColorScheme,
  PageSizeSpec? slideSize,
}) => _audienceWindowArguments(
  markdown: buildBeamerMarkdown(
    slides: slides,
    projectPath: projectPath,
    themeProfile: themeProfile,
    tlp: tlp,
    organization: organization,
    reportLanguage: reportLanguage,
    improvementY01: improvementY01,
    slideSize: slideSize,
  ),
  projectPath: projectPath,
  remoteAssetBase: remoteAssetBase,
  initialIndex: initialIndex,
  inkByIndex: _annotationsBySlideIndex(slides, annotations),
  showClassificationWatermark: showClassificationWatermark,
  allowRemoteMedia: allowRemoteMedia,
  themeProfile: themeProfile,
  slideStyles: slideStyles,
  marpStyle: marpStyle,
  cockpitColorScheme: cockpitColorScheme,
);

Future<String?> _runDualPresenter(
  BuildContext context, {
  required AudienceWindowHandle audienceHandle,
  required List<Slide> slides,
  required String? projectPath,
  required String? remoteAssetBase,
  required ThemeProfile themeProfile,
  Map<String, ThemeProfile> slideStyles = const {},
  required MarpStyle marpStyle,
  required CockpitColorScheme cockpitColorScheme,
  required int initialIndex,
  required TlpLevel tlp,
  required String organization,
  required String reportLanguage,
  required bool showClassificationWatermark,
  required bool allowRemoteMedia,
  required Duration? targetDuration,
  required bool showRehearsalSummary,
  required bool playOnly,
  required PresentationTimingConfig presentationTiming,
  required bool rehearsalMode,
  required Map<String, List<InkStroke>> annotations,
  required void Function(Map<String, List<InkStroke>>)? onAnnotationsChanged,
  required ValueChanged<Slide>? onSlideChanged,
  required ValueChanged<String>? onSlideSplit,
  required ValueChanged<Slide>? onSessionEdit,
  required Future<void> Function(PlaybackReport report)? onPlaybackFinished,
  required Map<String, String> initialUserNotes,
  required void Function(Map<String, String>)? onUserNotesChanged,
  required ImprovementY01Metric improvementY01,
  PageSizeSpec? slideSize,
  PresentationCostConfig costConfig = PresentationCostConfig.off,
  CostSessionSeed? costSeed,
}) async {
  final hadWakeLock = await _wakeLockEnabled();
  await _enableWakeLock();
  try {
    // Ook in dubbelschermmodus gaat het presentatorvenster volledig scherm:
    // het hoort het laptopscherm te vullen zoals het beamervenster de beamer
    // vult (#2289). Best-effort, net als in `show()` — een platform dat het
    // niet kan blokkeert het presenteren niet.
    await setPresenterFullscreen(true);
    if (!context.mounted) return null;
    return await Navigator.push<String>(
      context,
      PageRouteBuilder<String>(
        opaque: true,
        pageBuilder: (context, anim, anim2) => DeckAssetScope(
          deckUrl: remoteAssetBase,
          child: FullscreenPresenter(
            slides: slides,
            projectPath: projectPath,
            themeProfile: themeProfile,
            slideStyles: slideStyles,
            marpStyle: marpStyle,
            cockpitColorScheme: cockpitColorScheme,
            initialIndex: initialIndex,
            tlp: tlp,
            organization: organization,
            reportLanguage: reportLanguage,
            showClassificationWatermark: showClassificationWatermark,
            allowRemoteMedia: allowRemoteMedia,
            targetDuration: targetDuration,
            showRehearsalSummary: showRehearsalSummary,
            playOnly: playOnly,
            presentationTiming: presentationTiming,
            rehearsalMode: rehearsalMode,
            audience: audienceHandle,
            initialAnnotations: annotations,
            onAnnotationsChanged: onAnnotationsChanged,
            onSlideChanged: onSlideChanged,
            onSlideSplit: onSlideSplit,
            onSessionEdit: onSessionEdit,
            onPlaybackFinished: onPlaybackFinished,
            initialUserNotes: initialUserNotes,
            onUserNotesChanged: onUserNotesChanged,
            improvementY01: improvementY01,
            slideAspect: slideAspectRatio(slideSize),
            costConfig: costConfig,
            costSeed: costSeed,
          ),
        ),
        transitionsBuilder: (context, animation, secondary, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 200),
      ),
    );
  } finally {
    await _restoreWakeLock(hadWakeLock);
    await audienceHandle.close();
  }
}
