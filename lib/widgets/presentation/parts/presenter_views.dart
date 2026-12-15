// Part of the fullscreen_presenter library — see ../fullscreen_presenter.dart.
// Split out for navigability (slide canvas, audience & presenter views); all imports live in the main library
// file. These _FullscreenPresenterState methods relocate verbatim into an
// extension — same library, same members, no behaviour change.
part of '../fullscreen_presenter.dart';

/// Of [slide] een online afbeelding of video bevat die geblokkeerd wordt
/// wanneer `allowRemoteMedia` uit staat.
///
/// Top-level, net als [_helpOverlayRows]: pure lezing van een dia zonder
/// state, en de klasse-plafondratchet telt elk extension-lid mee bij
/// _FullscreenPresenterState.
bool _slideHasRemoteMedia(Slide slide) {
  if (VideoSource.looksLikeUrl(slide.imagePath)) return true;
  if (VideoSource.looksLikeUrl(slide.imagePath2)) return true;
  if (VideoSource.parse(slide.videoPath).isRemote) return true;
  return false;
}

/// De expliciete kosten-overlay (#2437) voor op de diastack, of `null` bij
/// 'gewoon'/'uit' — dan bestaat er niets om per ongeluk te tonen. Sessie-
/// overlay, geen dia-inhoud: hij komt nooit in een export terecht. De overlay
/// tikt zelf; [onTick] duwt het verse bedrag naar het publieksvenster.
/// [cornerReserve] tilt hem boven wat de hoek rechtsonder al bezet — de
/// TLP-badge of het logo (#3356).
Widget? _costOverlayFor(
  PresentationCostSession? session,
  PresentationCostConfig config,
  double slideW,
  double slideH,
  VoidCallback onTick, {
  double cornerReserve = 0,
}) {
  if (session == null || config.mode != PresentationCostMode.explicit) {
    return null;
  }
  return Positioned(
    right: slideW * 0.015,
    bottom: slideH * 0.02 + cornerReserve,
    child: CostOverlay(
      session: session,
      currency: session.currency,
      slideWidth: slideW,
      onTick: onTick,
    ),
  );
}

// De status hoort bij de dia. Een melding onderaan bedekt de bediening.
Widget _currentSlideHeading(
  AppLocalizations l10n,
  _AudienceSyncTracker? sync,
) => Wrap(
  spacing: 12,
  crossAxisAlignment: WrapCrossAlignment.center,
  children: [
    _SectionLabel(l10n.d('HUIDIGE SLIDE')),
    if (sync != null)
      ValueListenableBuilder<bool?>(
        valueListenable: sync.available,
        builder: (context, available, _) => Text(
          switch (available) {
            true => l10n.d('De zaal ziet deze dia op het andere scherm.'),
            false => l10n.d('ander scherm: niet bereikbaar'),
            null => '${l10n.d('het andere scherm')}…',
          },
          style: TextStyle(
            color: available == false ? Colors.amber : Colors.white70,
            fontSize: 12,
          ),
        ),
      ),
  ],
);

Widget _presenterPreviewLayout(
  bool compact,
  double aspect, {
  required Widget child,
}) => compact
    ? AspectRatio(aspectRatio: aspect, child: child)
    : Expanded(child: child);

Widget _presenterPanelLayout(bool compact, Widget current, Widget sidebar) {
  if (compact) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [current, const SizedBox(height: 20), sidebar],
      ),
    );
  }
  return Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(flex: 3, child: current),
      const SizedBox(width: 20),
      SizedBox(width: 400, child: sidebar),
    ],
  );
}

extension _PresenterViews on _FullscreenPresenterState {
  /// Wat de hoek rechtsonder van de huidige dia al bezet — de TLP-badge of
  /// het logo — en waar de kostenteller dus boven uitwijkt (#3356).
  double _costCornerReserve(Slide slide, double slideW) =>
      bottomRightCornerReserve(
        slide,
        _profileAt(_index),
        effectiveTlp(deckTlp: widget.tlp, slideTlp: slide.tlp),
        slideW,
      );

  /// A slide in the deck's aspect sized to fit within the given constraints.
  Widget _slideCanvas(Slide slide) {
    return PresentationKeyScope.layout(
      onKey: _handleLogicalKey,
      builder: (_, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final ratio = widget.slideAspect;
        double slideW, slideH;
        if (w / h > ratio) {
          slideH = h;
          slideW = h * ratio;
        } else {
          slideW = w;
          slideH = w / ratio;
        }
        return Center(
          child: SizedBox(
            width: slideW,
            height: slideH,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // De huidige-dia-preview deelt zijn grafiek-hover met het
                // publieksvenster (en volgt het andersom). De VOLGENDE-dia-preview
                // in de zijbalk krijgt bewust géén scope, zodat die niet meespiegelt.
                ChartHoverScope(
                  controller: _chartHover,
                  child: SlidePreviewWidget(
                    slideAspect: widget.slideAspect,
                    slide: slide,
                    projectPath: widget.projectPath,
                    themeProfile: _profileAt(_index),
                    deckMarpStyle: widget.marpStyle,
                    cockpitColorScheme: widget.cockpitColorScheme,
                    onLinkTap: openExternalUrl,
                    slideNumber: _index + 1,
                    slideCount: widget.slides.length,
                    numberStart: numberedListStartFor(widget.slides, _index),
                    scopeCia: deckScopeCiaIndex(widget.slides),
                    fitScaleOverride: sharedSplitFitScale(
                      widget.slides,
                      _index,
                      _profileAt(_index),
                      _profileAt(_index).fontFamily,
                      slideAspect: widget.slideAspect,
                      deckHeader: widget.marpStyle.header,
                    ),
                    splitRunPosition: splitRunPositionFor(
                      widget.slides,
                      _index,
                    ),
                    richTextPage: _richTextPage,
                    showRichTextPageControls:
                        (_richTextPlanFor(slide)?.pageCount ?? 1) > 1,
                    onRichTextPageChanged:
                        (_richTextPlanFor(slide)?.pageCount ?? 1) > 1
                        ? (page) => _setRichTextPage(page)
                        : null,
                    timelineRevealedCount: _timelineRevealedFor(slide),
                    timelineViewController: _timelineSync.controller,
                    calloutRevealedBulletCount: bulletRevealedCountForSlide(
                      slide,
                      _stepIndex,
                    ),
                    galleryVisibleCount: _galleryVisibleFor(slide),
                    tlp: widget.tlp,
                    organization: widget.organization,
                    showClassificationWatermark:
                        widget.showClassificationWatermark,
                    presentationMode: true,
                    // De presentatie-dia is groot genoeg om een fors diagram te
                    // scrollen; de gedeelde controller spiegelt de positie naar het
                    // publieksvenster (#872).
                    scrollableMermaid: true,
                    mermaidViewController: _mermaidView,
                    onChecklistItemToggle: (column, itemIndex) =>
                        _toggleChecklistItem(
                          slideIndex: _index,
                          column: column,
                          itemIndex: itemIndex,
                        ),
                    // Tik op een keuze-menublok → spring naar zijn doeldia (#1162).
                    onMenuBlockTap: _jumpToAnchor,
                    menuCategory: _menuCategory,
                    onMenuCategoryChanged: _setMenuCategory,
                    questionView: _currentQuestionView,
                    onAnswerSelected: (i) => _onAnswerSelected(i),
                    onAnswerSubmit: () => _onAnswerSubmit(),
                    // Typen gebeurt op het presentatorscherm; het beamervenster
                    // spiegelt alleen mee (zie [SlidePreviewWidget.onAnswerTextChanged]).
                    onAnswerTextChanged: _onAnswerTextChanged,
                    tableEditController:
                        _tableEditMode && slide.type == SlideType.table
                        ? _tableEditor
                        : null,
                    // Bij twee schermen speelt alleen het publieksvenster media.
                    // Het media-einde kan de presentatie laten doorschakelen.
                    enableMedia: !_dual,
                    autoplayMedia: !_dual,
                    passiveVideo: _dual,
                    allowRemoteMedia: widget.allowRemoteMedia,
                    // Single-screen: de knop "Aanzetten in instellingen" mag op
                    // de dia zelf verschijnen — er is geen apart privéscherm (#865).
                    // Dual-screen: de dia staat op de beamer; de knop zit in de
                    // presenter-cockpit (zie _buildPresenterView).
                    onEnableOnlineMedia: !_dual
                        ? () => _openSettingsFromPresenter(context)
                        : null,
                    onAudioComplete: () => _onMediaCompleted(kind: 'audio'),
                    onVideoComplete: () => _onMediaCompleted(kind: 'video'),
                    improvementY01: widget.improvementY01,
                  ),
                ),
                // Annotatielaag bovenop de dia. Laat klikken door wanneer er
                // geen gereedschap actief is (zodat tikken blijft doorbladeren).
                AnnotationLayer(
                  // Navigatiepaden committen een streek-in-uitvoering eerst
                  // op de oude slide (via [_commitActiveInk]); de resetToken
                  // is het vangnet dat halve streken nooit op een andere
                  // slide/pagina laat belanden.
                  key: _annotationLayerKey,
                  resetToken: _currentInkKey(),
                  strokes: _currentStrokes,
                  tool: _tableEditMode ? null : _tool,
                  color: _inkColor,
                  width: _toolWidth,
                  interactive: !_tableEditMode,
                  onStrokesChanged: _onStrokesChanged,
                  onLaserMove: _onLaserMove,
                  onActiveStrokeChanged: _onActiveStroke,
                ),
                // Rechtsonder op de dia, zie [_costOverlayFor].
                ?_costOverlayFor(
                  _costSession,
                  widget.costConfig,
                  slideW,
                  slideH,
                  () => _sendCostTick(
                    widget.audience,
                    _costSession,
                    _costSession?.runId ?? 0,
                  ),
                  cornerReserve: _costCornerReserve(slide, slideW),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Audience view (alleen de slide) ──────────────────────────────────────

  Widget _buildAudienceView(BuildContext context) {
    final total = widget.slides.length;
    final slide = widget.slides[_index.clamp(0, total - 1)];

    // Blanco scherm vult in publieksweergave het hele beeld.
    if (_blank != _Blank.none) return _blankFill();

    return AudienceSurface(
      onPrev:
          !_timedManualAdvanceBlocked(this) && (_index > 0 || _stepIndex > 0)
          ? _prev
          : null,
      onNext:
          !_timedManualAdvanceBlocked(this) &&
              (_index < total - 1 || _planHasMoreSteps)
          ? _next
          : null,
      onExit: _exit,
      // Mic ook in de hover-balk (#2167): op één scherm is de cockpit weg.
      onMicToggle: isDesktopNative ? () => _toggleMicMonitor(this) : null,
      micActive: _micMonitorRunning(this),
      child: GestureDetector(
        onTap: _tableEditMode || _timedManualAdvanceBlocked(this)
            ? null
            : _next,
        onSecondaryTap: _tableEditMode || _timedManualAdvanceBlocked(this)
            ? null
            : _prev,
        child: Stack(
          children: [
            SizedBox.expand(child: _slideCanvas(slide)),
            // Voortgangsbalk onderaan het presentatiescherm (#3146): op één
            // scherm ís dit de projectie, dus dezelfde balk als in de
            // cockpit.
            _progressBar(),
            // Bij een quiz is "we wachten op een antwoord" ook voor de zaal
            // zinvolle informatie; zonder badge lijkt auto-play vastgelopen.
            if (_showQuestionWaitBadge) _buildQuestionWaitBadge(context),
            ..._micBadgeIfRunning(this),
          ],
        ),
      ),
    );
  }

  /// De dunne voortgangsbalk onder de dia — cockpit én publieksweergave
  /// (#3146). Tijdmodus en doorschakelen komen via hun notifiers (20×/s); een
  /// doeltijd tikt 1×/s vanuit de repetitieklok — ook als die pas halverwege
  /// via de cockpit wordt gezet, want elke tik leest `_rehearsal.target`
  /// opnieuw. Alleen deze widget herbouwt mee, niet de dia eronder (#2633);
  /// zonder bron blijft de balk onzichtbaar.
  Widget _progressBar() => _TalkProgressBar(this);

  // ── Presenter view (slide + volgende + notities + tijd) ──────────────────

  Widget _buildPresenterView(BuildContext context) {
    debugPresenterViewBuilds++;
    final l10n = context.l10n;
    final total = widget.slides.length;
    final slide = widget.slides[_index.clamp(0, total - 1)];
    final nextSlide = _index < total - 1 ? widget.slides[_index + 1] : null;

    return Container(
      color: PresenterPalette.bgDeepest,
      padding: const EdgeInsets.all(20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 1000;
          final current = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _currentSlideHeading(l10n, _dual ? _audienceSync : null),
              const SizedBox(height: 8),
              _presenterPreviewLayout(
                compact,
                widget.slideAspect,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: GestureDetector(
                    onTap: _tableEditMode || _timedManualAdvanceBlocked(this)
                        ? null
                        : _next,
                    child: Stack(
                      children: [
                        Positioned.fill(child: _slideCanvas(slide)),
                        // Blanco scherm dekt alleen het slidevlak; jouw
                        // notities en klok blijven zichtbaar.
                        if (_blank != _Blank.none)
                          Positioned.fill(child: _blankFill()),
                        if (_blank == _Blank.none) _progressBar(),
                        if (_showQuestionWaitBadge)
                          _buildQuestionWaitBadge(context),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildPresenterControls(total),
              // Dual-screen: de dia staat op de beamer, dus de knop "Aanzetten
              // in instellingen" mag niet op de dia zelf. In plaats daarvan
              // staat hij hier, in de cockpit op het privéscherm van de
              // presentator (#865). Alleen wanneer de huidige slide een online
              // bron heeft en de instelling uit staat.
              if (_dual &&
                  !widget.allowRemoteMedia &&
                  _slideHasRemoteMedia(slide))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _buildRemoteMediaHint(context),
                ),
            ],
          );
          final sidebar = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildClockBar(),
              const SizedBox(height: 16),
              _SectionLabel(l10n.d('VOLGENDE')),
              const SizedBox(height: 8),
              _nextSlidePreview(nextSlide),
              const SizedBox(height: 16),
              _SectionLabel(l10n.d('NOTITIES')),
              const SizedBox(height: 8),
              if (compact)
                SizedBox(height: 240, child: _buildNotes(slide))
              else
                Expanded(child: _buildNotes(slide)),
            ],
          );
          return _presenterPanelLayout(compact, current, sidebar);
        },
      ),
    );
  }

  Widget _nextSlidePreview(Slide? nextSlide) {
    final l10n = context.l10n;
    return AspectRatio(
      aspectRatio: widget.slideAspect,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: nextSlide != null
            ? Container(
                color: Colors.black,
                child: SlidePreviewWidget(
                  slideAspect: widget.slideAspect,
                  slide: nextSlide,
                  slideNumber: _index + 2,
                  slideCount: widget.slides.length,
                  projectPath: widget.projectPath,
                  themeProfile: _profileAt(_index + 1),
                  deckMarpStyle: widget.marpStyle,
                  cockpitColorScheme: widget.cockpitColorScheme,
                  allowRemoteMedia: widget.allowRemoteMedia,
                  passiveVideo: _dual,
                  tlp: widget.tlp,
                  organization: widget.organization,
                  showClassificationWatermark:
                      widget.showClassificationWatermark,
                  presentationMode: true,
                  scopeCia: deckScopeCiaIndex(widget.slides),
                  fitScaleOverride: sharedSplitFitScale(
                    widget.slides,
                    _index + 1,
                    _profileAt(_index + 1),
                    _profileAt(_index + 1).fontFamily,
                    slideAspect: widget.slideAspect,
                    deckHeader: widget.marpStyle.header,
                  ),
                  splitRunPosition: splitRunPositionFor(
                    widget.slides,
                    _index + 1,
                  ),
                  improvementY01: widget.improvementY01,
                ),
              )
            : Container(
                color: PresenterPalette.bg2,
                alignment: Alignment.center,
                child: Text(
                  l10n.d('Einde van de presentatie'),
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
              ),
      ),
    );
  }

  /// De hint-knop in de presenter-cockpit (dual-screen) die online media
  /// aanzet via Instellingen → Beveiliging (#865).
  Widget _buildRemoteMediaHint(BuildContext context) {
    final l10n = context.l10n;
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => _openSettingsFromPresenter(context),
        icon: const Icon(Icons.cloud_off_outlined, size: 16),
        label: Text(l10n.d('Online media staat uit — aanzetten')),
        style: TextButton.styleFrom(
          foregroundColor: PresenterPalette.textMuted,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

/// De voortgangsbalk zelf (zie `_progressBar`). De doeltijd-bron heeft geen
/// eigen notifier in de presentatiestaat — deze widget tikt zelf 1×/s en
/// houdt daarmee ook zijn eigen timer en dispose bij (#3146).
class _TalkProgressBar extends StatefulWidget {
  const _TalkProgressBar(this._s);

  final _FullscreenPresenterState _s;

  @override
  State<_TalkProgressBar> createState() => _TalkProgressBarState();
}

class _TalkProgressBarState extends State<_TalkProgressBar> {
  Timer? _tick;
  double _talk = 0;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        final target = widget._s._rehearsal.target;
        if (target == null) return;
        _talk =
            (widget._s._rehearsal.elapsed.inMicroseconds /
                    target.inMicroseconds)
                .clamp(0.0, 1.0);
      });
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget._s;
    // Sessieklok wint; met een doeltijd telt [_talk] (eigen tik); anders de
    // doorschakeltimer. Elke tik herbouwt ook deze keuze, dus een doeltijd
    // die halverwege via de cockpit wordt gezet verschijnt vanzelf.
    final listenable = s.widget.presentationTiming.enabled
        ? s._timedSession.progress
        : s._rehearsal.target == null
        ? s._progress
        : null;
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      height: 3,
      child: IgnorePointer(
        child: listenable == null
            ? _bar(_talk)
            : ValueListenableBuilder<double>(
                valueListenable: listenable,
                builder: (_, p, _) => _bar(p),
              ),
      ),
    );
  }

  Widget _bar(double p) => p > 0
      ? LinearProgressIndicator(
          value: p,
          backgroundColor: Colors.white12,
          color: _muted,
          minHeight: 3,
        )
      : const SizedBox.shrink();
}
