import 'dart:async';

import 'presentation_key_scope.dart';
import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';

import '../../platform/platform_features.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import '../../theme/presenter_palette.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'display_info.dart';
import '../../platform/audience_window_controller.dart';
import '../../platform/beamer_link_io.dart';
import '../../platform/presenter_fullscreen.dart';
import '../../models/annotation.dart';
import '../../models/deck.dart';
import '../../models/improvement_y01.dart';
import '../../models/marp_style.dart';
import '../../models/question.dart';
import '../../models/rehearsal.dart';
import '../../models/settings.dart';
import '../../models/presentation_step_plan.dart';
import '../../models/presentation_cost.dart';
import '../../models/presentation_timing.dart';
import '../../models/playback.dart';
import '../../models/slide.dart';
import '../../models/slide_format.dart';
import '../../models/slide_style.dart';
import '../../models/page_size.dart';
import '../../models/video_source.dart';
import '../../services/markdown_service.dart';
import '../../services/mic_monitor.dart';
import '../../services/transcription/mic_session_gate.dart';
import '../../services/mic_monitor_webrtc.dart';
import '../../services/privacy/privacy_projection.dart';
import '../../services/quality_autofix.dart';
import '../../services/question_round_builder.dart';
import '../mermaid_render_host.dart';
import '../../services/rehearsal_controller.dart';
import '../../services/presentation_cost_session.dart';
import '../../services/timed_presentation_controller.dart';
import '../../services/rich_text_layout.dart';
import '../../services/finding_context_score.dart';
import '../../services/slide_layout_metrics.dart';
import '../../services/web_asset_store.dart';
import '../../utils/bundled_asset.dart';
import '../../utils/image_limits.dart';
import '../../utils/jaro_winkler.dart';
import '../../utils/log.dart';
import '../../utils/page_scoped_notes.dart';
import '../../utils/project_path.dart';
import '../../utils/shortcut_label.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../utils/url_launcher_util.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/deck_search_localization.dart';
import '../../utils/inline_markdown.dart';
import '../../utils/deck_text_search.dart';
import '../../utils/text_search.dart';
import '../slides/mermaid_diagram.dart';
import '../slides/chart_hover.dart';
import '../slides/previews/slide_preview_support.dart';
import '../slides/slide_preview.dart';
import '../safe_svg_image.dart';
import '../dialogs/settings_dialog.dart';
import '../markdown_editor/markdown_editor.dart';
import 'annotation_overlay.dart';
import 'audience_controls_bar.dart';
import 'audience_protocol.dart';
import 'audience_window.dart' hide audienceChannel, presenterChannel;
import 'cost_overlay.dart';
import 'cost_session_start.dart';
import 'rehearsal_summary.dart';
import '../../theme/app_theme.dart';
import '../editors/editor_text_controller.dart';
import '../reader/table_edit_controller.dart';
import '../reader/document_markdown_view.dart';
import '../../services/markdown_table_codec.dart';
import '../../utils/document_pagination.dart';

part 'parts/presenter_beamer_payload.dart';
part 'parts/presenter_questions.dart';
part 'parts/presenter_table.dart';
part 'parts/presenter_ink.dart';
part 'parts/presenter_playback.dart';
part 'parts/presenter_displays.dart';
part 'parts/presenter_navigation.dart';
part 'parts/presenter_keys.dart';
part 'parts/presenter_search.dart';
part 'parts/presenter_notes.dart';
part 'parts/presenter_overlays.dart';
part 'parts/presenter_document.dart';
part 'parts/presenter_content.dart';
part 'parts/presenter_views.dart';
part 'parts/presenter_support.dart';
part 'parts/presenter_timed_mode.dart';
part 'parts/presenter_mic.dart';

/// Blanco-schermstand tijdens het presenteren (zoals B/W in PowerPoint).
enum _Blank { none, black, white }

enum _TimedSessionPhase { ready, countdown, running, paused, finished }

/// Tick-interval (ms) voor de vraag-timer. Top-level zodat de presenter-
/// onderdelen die over `part`-bestanden zijn verdeeld erbij kunnen.
const _questionTickMs = 100;

/// Het tweede tekstniveau van de presentatiemodus, kort genoeg om in een
/// `TextStyle` op één regel te passen.
///
/// De naam is geen verkorting om het verkorten: de plekken die hem gebruiken
/// stonden er tot #780 als `Colors.white24`, `white30` en `white38` — drie
/// dekkingen die niemand naast elkaar had gelegd, van 2,15 tot 3,60:1. Eén
/// naam voor één niveau is precies waar dat aan ontbrak, en hij wordt gemeten
/// in `test/standalone_palette_contrast_test.dart`.
const _muted = PresenterPalette.textMuted;

/// Zendt de mermaid-kijkstand van [controller] naar het publieksvenster (#930),
/// zodat een groot schema daar dezelfde zoom en scrollpositie toont. Best-effort
/// en alleen bij een merkbare wijziging (≥ 0,5%), om het kanaal niet vol te
/// sturen. Geeft de nieuw verzonden stand terug, of [lastSent] als er niets
/// veranderde — de aanroeper onthoudt die voor de throttle.
///
/// Top-level zodat het gedrag buiten [_FullscreenPresenterState] leeft; de dia
/// op het presentatiescherm en op de beamer verschillen van afmeting, dus worden
/// bewust maat-onafhankelijke fracties verstuurd en geen pixelwaarden.
({double scale, double fx, double fy})? _sendMermaidView({
  required AudienceWindowHandle? audience,
  required MermaidViewController controller,
  required int index,
  required ({double scale, double fx, double fy})? lastSent,
}) {
  if (audience?.controller == null) return lastSent;
  final view = (scale: controller.scale, fx: controller.fx, fy: controller.fy);
  if (lastSent != null &&
      (view.scale - lastSent.scale).abs() < 0.005 &&
      (view.fx - lastSent.fx).abs() < 0.005 &&
      (view.fy - lastSent.fy).abs() < 0.005) {
    return lastSent;
  }
  AudienceMethod.mermaidView
      .send({'index': index, 'scale': view.scale, 'fx': view.fx, 'fy': view.fy})
      .catchError((Object e) {
        logWarning('FullscreenPresenter: mermaid view sync failed', e);
        return null;
      });
  return view;
}

class FullscreenPresenter extends StatefulWidget {
  final List<Slide> slides;
  final String? projectPath;
  final ThemeProfile themeProfile;

  /// De opgeloste profielen van de stijlwissels (#2996), op naam uit
  /// [Deck.slideStyles] — de beamer kan zelf niets opzoeken, dus ze reizen mee.
  final Map<String, ThemeProfile> slideStyles;
  final MarpStyle marpStyle;
  final CockpitColorScheme cockpitColorScheme;
  final int initialIndex;
  final TlpLevel tlp;
  final String organization;

  /// De taal van het rapport ([Deck.language]); een bevinding toont haar
  /// sectiekoppen daarin (PENTEST_MIAUW §12.3). Leeg = niet vastgelegd.
  final String reportLanguage;
  final bool showClassificationWatermark;

  /// Of online media (URL-video's/-afbeeldingen en YouTube/Vimeo-embeds) live
  /// geladen mag worden tijdens presenteren. Komt uit de instelling
  /// `allowRemoteMedia` (fail-closed: standaard uit).
  final bool allowRemoteMedia;

  /// Optionele doeltijd voor de aftelling/oefenklok. Null = geen aftelling.
  /// Sessie-only; live aanpasbaar in de presenter (toets K).
  final Duration? targetDuration;

  /// Effectieve, generieke tijdpreset. PechaKucha is hier slechts één
  /// configuratie van; de runtime bevat geen formaat-specifieke timer.
  final PresentationTimingConfig presentationTiming;

  /// Opent rechtstreeks in de privécockpit om de exacte timing te oefenen.
  final bool rehearsalMode;

  /// Of het oefenoverzicht (bestede tijd per slide) na afloop verschijnt. De
  /// tijd wordt altijd gemeten; dit schakelt enkel het eindscherm. Komt uit de
  /// instelling `showRehearsalSummary` (standaard aan).
  final bool showRehearsalSummary;

  /// Of het open deck vergrendeld is op 'alleen afspelen' ([Deck.playOnly]).
  /// Dan verschijnt het tijdenoverzicht nooit: een vergrendeld deck is bedoeld
  /// om áf te spelen, en de meetgegevens van wie het afspeelt gaan de maker van
  /// het deck niets aan.
  final bool playOnly;
  final bool useNativeFullscreen;

  /// When set, this presenter drives a separate audience (beamer) window: the
  /// laptop shows the presenter view, the slide goes to [audience]. Null
  /// for the classic single-screen mode.
  final AudienceWindowHandle? audience;

  /// Annotation layer keyed by [Slide.id], and a callback to persist changes
  /// made while presenting back to the deck.
  final Map<String, List<InkStroke>> initialAnnotations;
  final void Function(Map<String, List<InkStroke>>)? onAnnotationsChanged;
  final ValueChanged<Slide>? onSlideChanged;

  /// Splits de dia met dit id in het bewaarde deck. De live-fix tijdens
  /// presenteren (#914) knipt een te volle dia lokaal al op; deze schrijft die
  /// knip door naar de bron, zodat hij ná afloop blijft staan en met één stap
  /// ongedaan te maken is. Anders dan [onSlideChanged] verandert dit het aantal
  /// dia's, dus het is een eigen terugkoppeling.
  final ValueChanged<String>? onSlideSplit;

  /// Session-data-edit tijdens presenteren (#1235): een ingevulde checklist of
  /// een bewerkte tabelcel. Dit is géén deck-bewerking maar sessiedata — de
  /// uitkomst van deze presentatie — en wordt daarom apart van [onSlideChanged]
  /// (de live-fix #914) teruggemeld, zodat de afloop-flow kan aanbieden de
  /// wijzigingen als losse `.md` te bewaren en het deck schoon te houden.
  final ValueChanged<Slide>? onSessionEdit;

  /// Algemeen afspeelrapport dat eenmaal bij het sluiten wordt aangeboden.
  ///
  /// De presentator kent OciServe bewust niet. Een cursus kan dit rapport in
  /// een wachtrij bewaren; een gewone presentatie laat de callback leeg.
  final Future<void> Function(PlaybackReport report)? onPlaybackFinished;

  /// Recipient/course notes keyed by [Slide.id]; never shown on the audience
  /// display unless the presenter toggles the local notes panel (Ctrl+N).
  final Map<String, String> initialUserNotes;
  final void Function(Map<String, String>)? onUserNotesChanged;

  /// Deck-level Y-01 metric for resolve-at-draw on improvement charts.
  final ImprovementY01Metric improvementY01;

  /// De diaverhouding van het deck (scherm 16:9 wanneer het deck geen
  /// papierformaat vastlegt) — zie [slideAspectRatio] (#2433).
  final double slideAspect;

  /// De kostenmodus van deze presentatie (#2435). Sessie-only in uitvoering:
  /// de config komt uit het deck, de sessie zelf ([_costSession]) leeft hier
  /// en gaat nooit richting schijf of export.
  final PresentationCostConfig costConfig;

  /// Wat de startschermen (#2436, #2438) leverden: het samengetelde
  /// uurtarief, de sessie-vaste EUR-koers en hoeveel regels niet omgerekend
  /// konden worden. Null bij het vaste groepstarief of wanneer de
  /// kostenmodus uit staat; salarissen en aannames blijven bij het scherm.
  final CostSessionSeed? costSeed;

  /// Test-seam voor de microfoon-doorvoer (#2158): productie laat dit leeg en
  /// krijgt bij de eerste aan-zet een [WebrtcMicMonitor]; een widget-test
  /// steekt een fake in, want de echte binding kan niet headless draaien.
  final MicMonitor? micMonitor;

  const FullscreenPresenter({
    super.key,
    required this.slides,
    required this.projectPath,
    required this.themeProfile,
    this.slideStyles = const {},
    this.marpStyle = const MarpStyle(),
    this.cockpitColorScheme = CockpitColorScheme.standard,
    required this.initialIndex,
    this.tlp = TlpLevel.none,
    this.organization = '',
    this.reportLanguage = '',
    this.showClassificationWatermark = false,
    this.allowRemoteMedia = false,
    this.targetDuration,
    this.presentationTiming = PresentationTimingConfig.disabled,
    this.rehearsalMode = false,
    this.showRehearsalSummary = true,
    this.playOnly = false,
    this.useNativeFullscreen = true,
    this.audience,
    this.initialAnnotations = const {},
    this.onAnnotationsChanged,
    this.onSlideChanged,
    this.onSlideSplit,
    this.onSessionEdit,
    this.onPlaybackFinished,
    this.initialUserNotes = const {},
    this.onUserNotesChanged,
    this.improvementY01 = ImprovementY01Metric.empty,
    this.micMonitor,
    this.slideAspect = kScreenSlideAspect,
    this.costConfig = PresentationCostConfig.off,
    this.costSeed,
  });

  /// Entry point used by the app: pick dual-screen mode when a second display is
  /// available on desktop, otherwise the single-window presenter. Any failure
  /// to open the second window falls back to single-window mode.
  /// Het instappunt dat de app gebruikt. Neemt bewust een [AudienceDeck]:
  /// presenteren is het ontvangende oppervlak bij uitstek — wat hier op het
  /// scherm komt, ziet de zaal. De projectiegrens hoort dus in het typesysteem
  /// te staan en niet in een afspraak. Zie `PrivacyProjection`.
  static Future<String?> present(
    BuildContext context, {
    required AudienceDeck audienceDeck,
    CockpitColorScheme cockpitColorScheme = CockpitColorScheme.standard,
    required int initialIndex,
    bool showClassificationWatermark = false,
    bool allowRemoteMedia = false,
    Duration? targetDuration,
    bool showRehearsalSummary = true,
    bool playOnly = false,
    bool rehearsalMode = false,
    Map<String, List<InkStroke>> annotations = const {},
    void Function(Map<String, List<InkStroke>>)? onAnnotationsChanged,
    ValueChanged<Slide>? onSlideChanged,
    ValueChanged<String>? onSlideSplit,
    ValueChanged<Slide>? onSessionEdit,
    Future<void> Function(PlaybackReport report)? onPlaybackFinished,
    Future<void> Function()? onHtmlExport,
    Map<String, String> initialUserNotes = const {},
    void Function(Map<String, String>)? onUserNotesChanged,
  }) async {
    // Alles wat de render nodig heeft, komt uit het geprojecteerde deck.
    final slides = audienceDeck.slides;
    final deck = audienceDeck.deck;
    final projectPath = deck.projectPath;
    final remoteAssetBase = deck.remoteAssetBase;
    final themeProfile = deck.themeProfile;
    final tlp = deck.tlp;
    final organization = deck.organization;
    final reportLanguage = deck.language;
    final presentationTiming = deck.presentationTiming;
    final slideSize = deck.slideSize;
    final costConfig = deck.presentationCosts;

    final snapshot = supportsDualScreenPresenter
        ? await captureDisplaySnapshot()
        : null;
    final displayCount = snapshot?.canPresentAudience == true
        ? snapshot!.displays.length
        : 0;
    final dual = shouldUseDualScreen(
      isDesktopNative: supportsDualScreenPresenter,
      displayCount: displayCount,
    );
    if (!context.mounted) return null;
    final screens = dual && !rehearsalMode
        ? await _choosePresentationScreens(context, onHtmlExport: onHtmlExport)
        : _PresentationScreens.single;
    if (screens == null || !context.mounted) return null;
    // Het kostenstartscherm (#2436, #2438) hoort bij live presenteren. Wie
    // op Wayland voor HTML koos, heeft die keuze hierboven al afgehandeld.
    final costStart = await runCostStart(
      context,
      costConfig,
      rehearsalMode: rehearsalMode,
    );
    if (costStart.cancelled || !context.mounted) return null;
    final costSeed = costStart.seed;
    if (screens == _PresentationScreens.dual) {
      return await showDualScreen(
        context,
        slides: slides,
        projectPath: projectPath,
        remoteAssetBase: remoteAssetBase,
        themeProfile: themeProfile,
        slideStyles: deck.slideStyles,
        marpStyle: deck.marpStyle,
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
        annotations: annotations,
        onAnnotationsChanged: onAnnotationsChanged,
        onSlideChanged: onSlideChanged,
        onSlideSplit: onSlideSplit,
        onSessionEdit: onSessionEdit,
        onPlaybackFinished: onPlaybackFinished,
        initialUserNotes: initialUserNotes,
        onUserNotesChanged: onUserNotesChanged,
        improvementY01: deck.improvementY01Metric,
        slideSize: slideSize,
        costConfig: costConfig,
        costSeed: costSeed,
      );
    } else {
      return await show(
        context,
        useNativeFullscreen: screens != _PresentationScreens.waylandFallback,
        slides: slides,
        projectPath: projectPath,
        remoteAssetBase: remoteAssetBase,
        themeProfile: themeProfile,
        slideStyles: deck.slideStyles,
        marpStyle: deck.marpStyle,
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
        annotations: annotations,
        onAnnotationsChanged: onAnnotationsChanged,
        onSlideChanged: onSlideChanged,
        onSlideSplit: onSlideSplit,
        onSessionEdit: onSessionEdit,
        onPlaybackFinished: onPlaybackFinished,
        initialUserNotes: initialUserNotes,
        onUserNotesChanged: onUserNotesChanged,
        improvementY01: deck.improvementY01Metric,
        slideSize: slideSize,
        costConfig: costConfig,
        costSeed: costSeed,
      );
    }
  }

  static Future<String?> show(
    BuildContext context, {
    required List<Slide> slides,
    required String? projectPath,
    bool useNativeFullscreen = true,
    String? remoteAssetBase,
    required ThemeProfile themeProfile,
    Map<String, ThemeProfile> slideStyles = const {},
    MarpStyle marpStyle = const MarpStyle(),
    CockpitColorScheme cockpitColorScheme = CockpitColorScheme.standard,
    required int initialIndex,
    TlpLevel tlp = TlpLevel.none,
    String organization = '',
    String reportLanguage = '',
    bool showClassificationWatermark = false,
    bool allowRemoteMedia = false,
    Duration? targetDuration,
    bool showRehearsalSummary = true,
    bool playOnly = false,
    PresentationTimingConfig presentationTiming =
        PresentationTimingConfig.disabled,
    bool rehearsalMode = false,
    Map<String, List<InkStroke>> annotations = const {},
    void Function(Map<String, List<InkStroke>>)? onAnnotationsChanged,
    ValueChanged<Slide>? onSlideChanged,
    ValueChanged<String>? onSlideSplit,
    ValueChanged<Slide>? onSessionEdit,
    Future<void> Function(PlaybackReport report)? onPlaybackFinished,
    Map<String, String> initialUserNotes = const {},
    void Function(Map<String, String>)? onUserNotesChanged,
    ImprovementY01Metric improvementY01 = ImprovementY01Metric.empty,
    PageSizeSpec? slideSize,
    PresentationCostConfig costConfig = PresentationCostConfig.off,
    CostSessionSeed? costSeed,
  }) async {
    final hadWakeLock = await _wakeLockEnabled();
    await _enableWakeLock();
    try {
      // Volledig scherm is best-effort: op web kan de browser weigeren en op
      // een onbekend platform ontbreekt het venster. Nooit blokkerend — de
      // presenter-route wordt hoe dan ook geopend.
      // De Wayland-terugval behoudt het bestaande venster en zijn afmetingen.
      if (useNativeFullscreen) await setPresenterFullscreen(true);
      if (context.mounted) {
        return await Navigator.push<String>(
          context,
          PageRouteBuilder<String>(
            opaque: true,
            // De route bouwt een eigen sub-boom — de ambient scope uit de
            // werkruimte reikt er niet in, dus de deck-URL voor relatieve
            // media (#2282) gaat mee in de route zelf.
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
                useNativeFullscreen: useNativeFullscreen,
                presentationTiming: presentationTiming,
                rehearsalMode: rehearsalMode,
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
            transitionDuration: useNativeFullscreen
                ? const Duration(milliseconds: 200)
                : Duration.zero,
            reverseTransitionDuration: useNativeFullscreen
                ? const Duration(milliseconds: 300)
                : Duration.zero,
          ),
        );
      }
      return null;
    } finally {
      await _restoreWakeLock(hadWakeLock);
    }
  }

  /// Dual-screen mode: open a borderless audience window on the beamer showing
  /// the slide, and run the presenter view (current/next/notes/timer) in the
  /// main window on the laptop. The two windows stay in sync over method
  /// channels. Falls back to [show] if the second window can't be created.
  static Future<String?> showDualScreen(
    BuildContext context, {
    required List<Slide> slides,
    required String? projectPath,
    String? remoteAssetBase,
    required ThemeProfile themeProfile,
    Map<String, ThemeProfile> slideStyles = const {},
    MarpStyle marpStyle = const MarpStyle(),
    CockpitColorScheme cockpitColorScheme = CockpitColorScheme.standard,
    required int initialIndex,
    TlpLevel tlp = TlpLevel.none,
    String organization = '',
    String reportLanguage = '',
    bool showClassificationWatermark = false,
    bool allowRemoteMedia = false,
    Duration? targetDuration,
    bool showRehearsalSummary = true,
    bool playOnly = false,
    PresentationTimingConfig presentationTiming =
        PresentationTimingConfig.disabled,
    bool rehearsalMode = false,
    Map<String, List<InkStroke>> annotations = const {},
    void Function(Map<String, List<InkStroke>>)? onAnnotationsChanged,
    ValueChanged<Slide>? onSlideChanged,
    ValueChanged<String>? onSlideSplit,
    ValueChanged<Slide>? onSessionEdit,
    Future<void> Function(PlaybackReport report)? onPlaybackFinished,
    Map<String, String> initialUserNotes = const {},
    void Function(Map<String, String>)? onUserNotesChanged,
    ImprovementY01Metric improvementY01 = ImprovementY01Metric.empty,
    PageSizeSpec? slideSize,
    PresentationCostConfig costConfig = PresentationCostConfig.off,
    CostSessionSeed? costSeed,
  }) async {
    final argument = _dualWindowArguments(
      slides: slides,
      projectPath: projectPath,
      remoteAssetBase: remoteAssetBase,
      initialIndex: initialIndex,
      tlp: tlp,
      organization: organization,
      reportLanguage: reportLanguage,
      improvementY01: improvementY01,
      annotations: annotations,
      showClassificationWatermark: showClassificationWatermark,
      allowRemoteMedia: allowRemoteMedia,
      themeProfile: themeProfile,
      slideStyles: slideStyles,
      marpStyle: marpStyle,
      cockpitColorScheme: cockpitColorScheme,
      slideSize: slideSize,
    );
    AudienceWindowHandle? audienceHandle;
    try {
      audienceHandle = await AudienceWindowHandle.open(argument);
      // `coverScreen` also reveals the window. Showing it first could make the
      // fresh macOS window join the fullscreen Space before becoming borderless.
      await audienceHandle.cover(await captureDisplaySnapshot());
    } catch (e) {
      logError(
        'FullscreenPresenter.showDualScreen: audience window setup failed',
        e,
      );
      if (audienceHandle != null) {
        await audienceHandle.close();
      }
      audienceHandle = null;
    }

    if (audienceHandle == null) {
      if (context.mounted) {
        // #2741: geen stille terugval — zeg dat de zaal dit scherm deelt.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.d(
                "Het andere scherm doet niet mee. De dia's staan op dit scherm.",
              ),
            ),
          ),
        );
        return await show(
          context,
          slides: slides,
          projectPath: projectPath,
          remoteAssetBase: remoteAssetBase,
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
          annotations: annotations,
          onAnnotationsChanged: onAnnotationsChanged,
          onSlideChanged: onSlideChanged,
          onSlideSplit: onSlideSplit,
          onSessionEdit: onSessionEdit,
          onPlaybackFinished: onPlaybackFinished,
          initialUserNotes: initialUserNotes,
          onUserNotesChanged: onUserNotesChanged,
          improvementY01: improvementY01,
          slideSize: slideSize,
          costConfig: costConfig,
          costSeed: costSeed,
        );
      }
      return null;
    }

    if (!context.mounted) {
      await audienceHandle.close();
      return null;
    }
    return _runDualPresenter(
      context,
      audienceHandle: audienceHandle,
      slides: slides,
      projectPath: projectPath,
      remoteAssetBase: remoteAssetBase,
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
      annotations: annotations,
      onAnnotationsChanged: onAnnotationsChanged,
      onSlideChanged: onSlideChanged,
      onSlideSplit: onSlideSplit,
      onSessionEdit: onSessionEdit,
      onPlaybackFinished: onPlaybackFinished,
      initialUserNotes: initialUserNotes,
      onUserNotesChanged: onUserNotesChanged,
      improvementY01: improvementY01,
      slideSize: slideSize,
      costConfig: costConfig,
      costSeed: costSeed,
    );
  }

  @override
  State<FullscreenPresenter> createState() => _FullscreenPresenterState();
}

class _FullscreenPresenterState extends State<FullscreenPresenter> {
  late int _index;
  late final _TimedPresentationSession _timedSession;

  /// Werkelijk gelopen route (#1162): voorwaarts duwt, "terug" popt. Zie `_prev`.
  final List<int> _jumpHistory = [];
  late FocusNode _focusNode;
  Timer? _advanceTimer;
  Timer? _fullscreenGuard;

  /// Voortgang 0..1 voor de balk onder de huidige dia. Een tik verandert
  /// alleen de balk — niet de dia — dus de waarde leeft in een notifier in
  /// plaats van in de widgetstaat (#2633).
  final _progress = ValueNotifier<double>(0);

  /// Of het venster in volledig scherm stond toen de presentatie begon. Op
  /// macOS en in de browser onderschept het platform Escape om het volledig
  /// scherm te verlaten — de toets bereikt Flutter niet. De [_fullscreenGuard]
  /// pollt [isPresenterFullscreen] en verlaat de presentatie zodra het volledig
  /// scherm onverwacht verdwijnt, zodat Escape de presentatie sluit (#1862).
  bool _wasFullscreen = false;
  final _displayGuard = _DisplayTransitionGuard();

  /// Presenter view (notities, klok, volgende slide) vs. publieksweergave.
  bool _presenterView = false;
  final _searchSession = _PresenterSearchSession();

  /// Blanco scherm (zwart/wit) tijdens het presenteren.
  _Blank _blank = _Blank.none;

  /// Rasteroverzicht van alle slides om snel te springen.
  bool _gridOpen = false;

  /// Gemarkeerde positie in het raster (los van de getoonde slide) plus de
  /// huidige kolom-/rijmaat, nodig om met de pijltjes te navigeren en mee te
  /// scrollen.
  int _gridCursor = 0;
  int _gridCols = 3;
  double _gridRowExtent = 220;
  final ScrollController _gridScroll = ScrollController();

  /// Gedeelde kijkstand (zoom + scrollpositie) voor een te groot mermaid-diagram
  /// op de presentatie-dia (#930, opvolger van #872). De presentator zoomt/
  /// scrolt; via [_broadcastMermaidView] volgt het publieksvenster. Throttle:
  /// alleen zenden bij een merkbare wijziging.
  final MermaidViewController _mermaidView = MermaidViewController();
  ({double scale, double fx, double fy})? _lastSentMermaidView;

  late final _TimelineViewSync _timelineSync;

  /// Gedeelde grafiek-hover voor de huidige dia (#930-stijl, net als
  /// [_mermaidView]): de presentator zweeft over een grafiek, en via
  /// [_broadcastChartHover] licht dezelfde reeks/taartpunt op de beamer op — en
  /// andersom. Alleen relevant in dual-screen; los daarvan een no-op.
  final ChartHoverController _chartHover = ChartHoverController();
  final WindowMessageStream<ChartHover> _chartHoverStream =
      WindowMessageStream<ChartHover>();

  /// Oefenklok: verstreken tijd, aftelling en per-slide-tijd. Sessie-only,
  /// puur meten (geen pacing). Resetbaar met R.
  late RehearsalController _rehearsal;

  /// Kostenteller (#2435): loopt op een monotone klok vanaf de start van de
  /// sessie. Null wanneer de kostenmodus uit staat — dan bestaat er niets om
  /// per ongeluk te tonen of te bewaren. Reset mee met R.
  PresentationCostSession? _costSession;

  /// Getypte cijfers om naar een slidenummer te springen (leeg = niet actief).
  /// #2733: blijft staan tot Enter, Backspace of Escape hem wist — geen
  /// reset-timer die halverwege typen stil weggooit.
  String _typed = '';

  /// Doeltijd-invoermodus (toets K): cijfers worden als MMSS gelezen i.p.v. als
  /// slidenummer. [_targetTyped] houdt de invoer tot Enter/Esc.
  bool _targetInput = false;
  String _targetTyped = '';

  /// Sneltoets-overzicht (cheatsheet) zichtbaar.
  bool _helpOpen = false;

  /// Vluchtige melding na de live-fix (#914) — alléén wanneer er niets op te
  /// lossen viel of de dia geredigeerd is. Een geslaagde fix hoeft geen melding:
  /// die spreekt voor zich doordat de dia zichtbaar korter wordt. Verdwijnt
  /// vanzelf via [_fixFlashTimer].
  String? _fixFlash;
  Timer? _fixFlashTimer;

  /// Gebruikersnotities-paneel (ontvanger/cursist); standaard uit.
  bool _userNotesMode = false;
  NotesEditorMode _userNotesEditorMode = NotesEditorMode.markdown;
  late Map<String, String> _userNotes;
  EditorTextController? _userNoteCtrl;
  late final FocusNode _userNotesFocusNode;

  /// Live tabelbewerking op een tabeldia (toets E).
  bool _tableEditMode = false;
  TableEditController? _tableEditor;

  /// Automatische modus: slides wisselen vanzelf (op tijd of na audio). Staat
  /// standaard aan zodat ingestelde tijdwissels meteen werken; met A te pauzeren.
  bool _autoPlay = true;

  /// Herhaling: na de laatste slide terug naar de eerste (anders blijft de
  /// laatste slide staan). Met L te wisselen.
  bool _loop = false;

  /// Wissel ná het afspelen van autoplay-media i.p.v. op de tijdwissel.
  /// Met M te wisselen.
  bool _advanceOnMediaEnd = true;

  /// Microfoon-doorvoer (#2158): mic-invoer rechtstreeks naar de audio-uitvoer,
  /// als kleine versterker tijdens het presenteren. Luie aanmaak in
  /// `_toggleMicMonitor` — de OS-machtigingsprompt hoort op het moment dat de
  /// presentator hem aanzet, niet bij het openen van de presentatie.
  /// [_micBusy] dekt de opbouwtijd (de prompt kan seconden open staan).
  MicMonitor? _micMonitor;
  bool _micBusy = false;

  /// Known displays for moving the fullscreen presentation window. This is not
  /// a second presenter window; it keeps the current output movable between
  /// screens with S or the presenter-view button.
  List<DisplayInfo> _displays = const [];

  /// True when this presenter drives a separate audience (beamer) window.
  bool get _dual => widget.audience != null;

  final _audienceSync = _AudienceSyncTracker();

  /// Toegang tot de annotatielaag om een streek-in-uitvoering te committen
  /// vóór een slide-/paginawissel.
  final _annotationLayerKey = GlobalKey<AnnotationLayerState>();

  /// Welke categorie open staat op een keuze-menudia met categorieën (#1162).
  /// Sessie-only, net als [_richTextPage], en het reist naar de beamer zodat
  /// publiek en presentator dezelfde knoppen zien.
  int _menuCategory = 0;

  /// Pagina binnen een rich-text slide (0-gebaseerd).
  int _richTextPage = 0;

  /// Sessie-only stap-index voor de headless [PresentationStepPlan]
  /// (IMAGE_CALLOUTS.md §7). Vervangt het oude tijdlijn-only `_timelineStep`:
  /// zowel tijdlijn-stappen als callout-reveal-stappen rijden hierop. Net als
  /// [_richTextPage] is dit sessie-only en wordt het naar de beamer gepusht.
  int _stepIndex = 0;

  // ── Vraag-slides (sessie-only, niet naar .md) ─────────────────────────────
  /// Live toestand per vraag-slide, gekeyd op [Slide.id]. De presenter is de
  /// bron van waarheid; het wordt naar het publieksvenster gepusht.
  final Map<String, QuestionView> _questionViews = {};

  /// Countdown-timer van de actieve vraag (null = geen).
  Timer? _questionTimer;

  /// Welke slide-index als "getoond" is verwerkt (voorkomt dubbel rollen).
  int _shownIndex = -1;

  // ── Annotatielaag ─────────────────────────────────────────────────────────
  /// Strokes per slide, keyed by [Slide.id] (stable within the session).
  late Map<String, List<InkStroke>> _ink;

  /// Active annotation tool, or null when annotation is off.
  InkTool? _tool;
  int _inkColor = 0xFFEF4444; // rood
  static const _penWidth = 0.004;
  static const _highlighterWidth = 0.022;
  DateTime _lastLaserSent = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastInkLiveSent = DateTime.fromMillisecondsSinceEpoch(0);

  double get _toolWidth =>
      _tool == InkTool.highlighter ? _highlighterWidth : _penWidth;

  /// The [_ink] key for the slide on screen, scoped to its rich-text page so
  /// marks drawn on one page of a paginated text slide don't bleed onto the
  /// next. Page 0 (and every non-paginated slide) keeps the bare slide id.
  String _currentInkKey() {
    final slide = widget.slides[_index.clamp(0, widget.slides.length - 1)];
    final page = slideUsesRichText(slide) ? _richTextPage : 0;
    return annotationKey(slide.id, page);
  }

  List<InkStroke> get _currentStrokes => _ink[_currentInkKey()] ?? const [];

  /// Rebuild helper for the presenter's `part` extensions. Extension methods
  /// cannot call the protected [State.setState] directly, so they route through
  /// this; behaviour is identical to calling `setState` inside the class.
  void _rebuild(VoidCallback fn) => setState(fn);

  @override
  void initState() {
    super.initState();
    // #2741: met twee schermen hoort de zaal de dia te zien — zeg in één
    // regel waar hij staat in plaats van het stil te laten.
    if (widget.audience != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.d('De zaal ziet deze dia op het andere scherm.'),
            ),
          ),
        );
      });
    }
    _index = widget.presentationTiming.enabled ? 0 : widget.initialIndex;
    _timedSession = _TimedPresentationSession(
      config: widget.presentationTiming,
      slideCount: widget.slides.length,
      onChanged: (snapshot) => _applyTimedSnapshot(this, snapshot),
    );
    _timelineSync = _TimelineViewSync(widget.audience, () => _index);
    _mermaidView.addListener(_broadcastMermaidView);
    _chartHover.addListener(_broadcastChartHover);
    _rehearsal = RehearsalController(target: widget.targetDuration);
    if (widget.costConfig.isEnabled) {
      // Bij 'per aanwezige' vult het startscherm (#2436) het tarief; tot dan
      // rekent de sessie met 0 — het startscherm is verplicht, dus die nul
      // is nooit zichtbaar als bedrag.
      _costSession = PresentationCostSession(
        currency: widget.costConfig.currency,
        hourlyRateMinor: widget.costConfig.rateInput == CostRateInput.group
            ? widget.costConfig.groupHourlyRateMinor
            : widget.costSeed?.hourlyRateMinor ?? 0,
        eurRate: widget.costSeed?.eurRate,
        unconvertedAttendees: widget.costSeed?.unconvertedAttendees ?? 0,
      );
    }
    _focusNode = FocusNode();
    _userNotesFocusNode = FocusNode();
    _ink = {
      for (final e in widget.initialAnnotations.entries)
        e.key: List<InkStroke>.from(e.value),
    };
    _userNotes = Map<String, String>.from(widget.initialUserNotes);
    if (_dual || widget.rehearsalMode) _presenterView = true;
    if (_dual) {
      // The laptop shows the presenter view; the slide lives on the beamer.
      // Navigation triggered on the beamer (clicks) and its audio-end events
      // come back over this channel.
      presenterChannel.setMethodCallHandler((call) async {
        final message = PresenterMethod.decode(call);
        if (message == null) return null;
        final (:method, arguments: args) = message;
        switch (method) {
          case PresenterMethod.ready:
            // Het gereedsignaal wint van een mislukte, al onthouden beginupdate.
            _syncAudience(force: true);
            return true;
          case PresenterMethod.next:
            _next();
          case PresenterMethod.prev:
            _prev();
          case PresenterMethod.exit:
            await _exit();
          case PresenterMethod.key:
            // Een toets die op het beamervenster is ingetikt: afhandelen alsof
            // hij hier binnenkwam, zodat de presentatie bestuurbaar blijft
            // welk van de twee vensters ook de focus heeft.
            _handleLogicalKey(
              LogicalKeyboardKey((args['keyId'] as num).toInt()),
              meta: args['meta'] == true,
              control: args['control'] == true,
              shift: args['shift'] == true,
            );
          case PresenterMethod.audioComplete:
            _onMediaCompleted(kind: 'audio');
          case PresenterMethod.mediaComplete:
            _onMediaCompleted(
              index: (args['index'] as num).toInt(),
              kind: args['kind'] as String,
            );
          case PresenterMethod.checklistToggle:
            _toggleChecklistItem(
              slideIndex: (args['slideIndex'] as num).toInt(),
              column: (args['column'] as num).toInt(),
              itemIndex: (args['itemIndex'] as num).toInt(),
            );
          case PresenterMethod.answerSelected:
            _onAnswerSelected(
              (args['optionIndex'] as num).toInt(),
              slideIndex: (args['slideIndex'] as num).toInt(),
            );
          case PresenterMethod.answerSubmit:
            _onAnswerSubmit(slideIndex: (args['slideIndex'] as num).toInt());
          case PresenterMethod.chartHover:
            _applyBeamerChartHover(args);
        }
        return null;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      _loadDisplays();
      if (widget.presentationTiming.enabled) {
        _timedSession.prepare();
        // `Presenteren` is de startactie. Een tweede klik op een startkaart
        // voelt alsof automatisch afspelen stuk is; de korte 3-2-1 geeft al
        // voldoende waarschuwing voordat de eerste dia haar tijd gaat tellen.
        _timedSession.startCountdown();
      } else {
        _scheduleAdvance();
      }
      // `show()` en `_runDualPresenter` zetten het venster in volledig scherm.
      // macOS en de browser onderscheppen Escape op platformniveau om het te
      // verlaten — de toets bereikt Flutter niet. Poll het venster en verlaat
      // de presentatie zodra het volledig scherm onverwacht verdwijnt.
      if (!widget.useNativeFullscreen) return;
      _fullscreenGuard = Timer.periodic(const Duration(milliseconds: 300), (_) {
        if (!mounted || _exiting) return;
        final fs = isPresenterFullscreen();
        if (_displayGuard.ignoresFullscreenLoss(fs)) return;
        if (fs) {
          _wasFullscreen = true;
        } else if (_wasFullscreen) {
          _exit();
        }
      });
    });
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _progress.dispose();
    _timedSession.dispose();
    _fullscreenGuard?.cancel();
    _fixFlashTimer?.cancel();
    _questionTimer?.cancel();
    _audienceSync.dispose();
    _gridScroll.dispose();
    _mermaidView.dispose();
    _chartHover.removeListener(_broadcastChartHover);
    _timelineSync.dispose();
    _chartHover.dispose();
    _focusNode.dispose();
    _userNotesFocusNode.dispose();
    _userNoteCtrl?.dispose();
    _tableEditor?.dispose();
    _stopMicMonitor(this);
    if (_dual) presenterChannel.setMethodCallHandler(null);
    super.dispose();
  }

  int get _blankCode =>
      _blank == _Blank.white ? 2 : (_blank == _Blank.black ? 1 : 0);

  /// Mirror the current index/blank state to the audience window when it changed.
  void _syncAudience({bool force = false}) =>
      _syncPresenterAudience(this, force: force);

  // ── Vraag-slides ───────────────────────────────────────────────────────────

  /// Wordt aangeroepen als de getoonde slide wijzigt. Start een verse
  /// vraagronde of toont de reeds-beantwoorde toestand. Idempotent: meerdere
  /// keren aanroepen voor dezelfde index doet niets.
  void _onSlideShown() => _handleSlideShown(this);

  // ── Annotatielaag ─────────────────────────────────────────────────────────

  /// Of het afsluiten al loopt. Zonder deze vlag kon `_exit` twee keer starten:
  /// hij wacht op de oefensamenvatting én op het herstellen van het venster (op
  /// macOS een animatie van een halve seconde), en al die tijd blijft de route
  /// gemonteerd — dus `mounted` is nog waar. Twee keer `Navigator.pop` haalt ook
  /// het scherm eronder weg. Bereikbaar vanaf zes plekken, waarvan de
  /// makkelijkste gewoon doorklikken voorbij de laatste dia is.
  bool _exiting = false;

  // ── Formatters ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final total = widget.slides.length;
    if (total == 0) {
      _exit();
      return const SizedBox.shrink();
    }

    // Keep the beamer window in step with whatever index/blank we now show.
    _syncAudience();

    // Per-slide-timing: registreer de huidige slide. Idempotent en goedkoop,
    // dus veilig om elke build aan te roepen — vangt álle navigatiepaden.
    final clampedIndex = _index.clamp(0, total - 1);
    final shown = widget.slides[clampedIndex];
    _rehearsal.observe(
      shown.anchor.isNotEmpty ? shown.anchor : shown.id,
      clampedIndex,
    );

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            _presenterView
                ? _buildPresenterView(context)
                : _buildAudienceView(context),
            if (_gridOpen) Positioned.fill(child: _buildGridOverlay()),
            if (_tool != null && !_gridOpen && !_helpOpen)
              Positioned(
                left: 0,
                right: 0,
                bottom: 16,
                child: Center(child: _buildAnnotationToolbar()),
              ),
            if (_typed.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 60,
                child: Center(child: _buildTypedBadge(context, _typed, total)),
              ),
            if (_targetInput)
              Positioned(
                left: 0,
                right: 0,
                bottom: 60,
                child: Center(child: _buildTargetBadge(context, _targetTyped)),
              ),
            if (widget.presentationTiming.enabled &&
                _timedSession.phase != _TimedSessionPhase.running &&
                _timedSession.phase != _TimedSessionPhase.paused)
              Positioned.fill(child: _TimedPresentationOverlay(state: this)),
            if (_fixFlash != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 60,
                child: Center(child: _buildFixBadge(context, _fixFlash!)),
              ),
            if (_helpOpen) Positioned.fill(child: _buildHelpOverlay()),
            if (_tableEditMode)
              Positioned(
                left: 0,
                right: 0,
                top: 20,
                child: Center(child: _buildTableEditBanner()),
              ),
            // Subtiel potlood-icoon op tabeldia's: gedimd wanneer bewerken uit
            // staat, opgelicht wanneer het aan staat. Klikken schakelt het net
            // als de E-toets, zodat je ook met muis/clicker kunt bewerken.
            if (_currentSlideTableEditable &&
                !_helpOpen &&
                !_gridOpen &&
                !_userNotesMode &&
                !_targetInput &&
                _blank == _Blank.none)
              Positioned(top: 20, right: 20, child: _buildTableEditToggle()),
            if (_userNotesMode) ...[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _userNotesFocusNode.requestFocus(),
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.45),
                  ),
                ),
              ),
              _buildUserNotesOverlay(),
            ],
            const MermaidRenderHostLayer(),
          ],
        ),
      ),
    );
  }
}
