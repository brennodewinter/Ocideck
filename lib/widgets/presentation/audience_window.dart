import 'dart:async';
import 'dart:ui' show FlutterView;

import 'presentation_key_scope.dart';

import 'package:desktop_multi_window/desktop_multi_window.dart'
    show WindowChannelException;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../models/annotation.dart';
import '../../models/deck.dart';
import '../../models/improvement_y01.dart';
import '../../models/marp_style.dart';
import '../../models/question.dart';
import '../../models/settings.dart';
import '../../models/presentation_step_plan.dart';
import '../../models/slide.dart';
import '../../models/slide_format.dart';
import '../../models/slide_style.dart';
import '../../theme/app_theme.dart';
import '../../theme/presenter_palette.dart';
import '../../services/markdown_service.dart';
import '../mermaid_render_host.dart';
import '../../services/finding_context_score.dart';
import '../../services/slide_layout_metrics.dart';
import '../../utils/log.dart';
import '../../utils/ui_frame.dart';
import '../../utils/url_launcher_util.dart';
import '../slides/mermaid_diagram.dart';
import '../slides/chart_hover.dart';
import '../slides/slide_preview.dart';
import '../slides/previews/slide_preview_support.dart';
import '../reader/document_markdown_view.dart';
import 'annotation_overlay.dart';
import 'cost_overlay.dart';
import '../../models/presentation_cost.dart';

import 'audience_protocol.dart';

export 'audience_protocol.dart' show audienceChannel, presenterChannel;

/// Houd de Flutter-focus binnen het aparte Windows-publieksproces (#3667).
/// De gewone View vertaalt focus van de eerste route naar Win32 SetFocus,
/// zelfs als het venster met SWP_NOACTIVATE verschijnt. Met RawView blijven
/// de sneltoetsen intern werken zonder de presentator te deactiveren.
Widget windowsAudienceView(FlutterView view, Widget child) => RawView(
  view: view,
  child: MediaQuery.fromView(
    view: view,
    child: FocusTraversalGroup(child: FocusScope(child: child)),
  ),
);

/// Het veld waaronder het stijlprofiel in de openings-envelop van het
/// publieksvenster zit. Eén constante, gedeeld door de verzender en de
/// ontvanger: een typefout aan één kant zou het venster stilletjes op het
/// standaardthema zetten, en dat ziet een zaal wél maar een test niet.
///
/// De styling reist naast de markdown mee omdat ze er niet in hoort — zie
/// `buildBeamerMarkdown`.
const String beamerStyleProfileKey = 'styleProfile';

/// De meegestuurde diastijlen van de stijlwissel (#2996): `{naam → profiel}`
/// naast [beamerStyleProfileKey]. De markeringen (`ocideck_style`) zitten in
/// de markdown; hun profielen reizen mee omdat dit venster geen
/// instellingen heeft om ze op te zoeken.
const String beamerStyleProfilesKey = 'styleProfiles';

/// True wanneer een 'update'-bericht met [seq] ouder is dan het laatst
/// verwerkte nummer [lastSeq]. Berichten zonder nummer (oudere presenter)
/// worden altijd verwerkt.
bool isStaleUpdateSeq(int? seq, int lastSeq) => seq != null && seq <= lastSeq;

/// Boekhouding voor één berichtsoort over de vensterbrug: wat er als laatste
/// verstuurd is, en het hoogste nummer dat binnenkwam.
///
/// Aanroepen over de brug komen niet geordend aan. Voor de dia-update was dat
/// al afgedekt met een volgnummer; voor de grafiek-hover niet, en een snelle
/// beweging A → B → weg kon daardoor eindigen met "weg" vóór "B" — één scherm
/// houdt dan een markering die het andere niet heeft. Beide kanten hebben een
/// eigen exemplaar: de teller van de ene richting hoort niet die van de andere
/// te verzetten.
class WindowMessageStream<T> {
  T? _lastSent;
  int _sent = 0;
  int _received = -1;

  /// Het volgnummer voor [value], of null als die niets nieuws is — dan hoeft
  /// er niets over de brug.
  int? nextFor(T? value) {
    if (value == _lastSent) return null;
    _lastSent = value;
    return ++_sent;
  }

  /// False zodra [seq] ouder is dan wat al verwerkt is; anders onthoudt hij
  /// het nummer. Een bericht zonder nummer wordt altijd verwerkt.
  bool accept(int? seq) {
    if (isStaleUpdateSeq(seq, _received)) return false;
    if (seq != null) _received = seq;
    return true;
  }

  /// Terug naar onbespeeld — voor een heropend venster dat weer bij nul
  /// begint (#3540).
  void reset() {
    _lastSent = null;
    _sent = 0;
    _received = -1;
  }
}

bool _permanentChannelFailure(Object error) =>
    error is WindowChannelException &&
    const {
      'CHANNEL_LIMIT_REACHED',
      'CHANNEL_MODE_CONFLICT',
      'INVALID_MODE',
    }.contains(error.code);

/// The app that runs inside the secondary (beamer) window. It only renders the
/// current slide fullscreen; the presenter window drives it via [audienceChannel].
class AudienceWindowApp extends StatefulWidget {
  final Map<String, dynamic> args;

  const AudienceWindowApp({super.key, required this.args});

  @override
  State<AudienceWindowApp> createState() => _AudienceWindowAppState();
}

class _AudienceWindowAppState extends State<AudienceWindowApp> {
  late PresentationKeyboard _keyboard;
  var _presenterReady = Completer<bool>();
  List<Slide> _slides = const [];
  String _reportLanguage = '';
  ThemeProfile _theme = const ThemeProfile();
  Map<String, ThemeProfile> _styleProfiles = const {};
  MarpStyle _marpStyle = const MarpStyle();
  double _slideAspect = kScreenSlideAspect;
  CockpitColorScheme _scheme = CockpitColorScheme.standard;
  TlpLevel _tlp = TlpLevel.none;
  String _organization = '';
  bool _showClassificationWatermark = false;
  bool _allowRemoteMedia = false;
  String? _projectPath;
  String? _remoteAssetBase;
  ImprovementY01Metric _improvementY01 = ImprovementY01Metric.empty;
  int _index = 0;
  int _richTextPage = 0;
  final _videoPlayback = SlideVideoPlayback();

  /// Documentpresentatie (#2487): `kind: 'document'` in de openings-envelop
  /// schakelt dit venster naar de documentmodus — geen dia's maar
  /// pagina-markdowns, gevoed door 'docUpdate'-snapshots. De volgorde wordt
  /// met hetzelfde volgnummer bewaakt als de dia-updates.
  bool _docMode = false;
  List<String> _docPages = const [];
  int _docLastSeq = -1;

  /// De categorie die de presentator open heeft op een keuze-menudia (#1162);
  /// dit venster volgt, het kiest niet zelf.
  int _menuCategory = 0;
  int _stepIndex = 0;
  int _blank = 0; // 0 = none, 1 = black, 2 = white
  int _timedPhase = -1;
  int _countdown = 3;

  /// Het lopende sessietotaal van de expliciete kostenmodus (#2437), gepusht
  /// door de presentator via 'costTick'. `null` = geen overlay — de standaard.
  int? _costMinor;
  String _costCurrency = 'EUR';

  /// Het EUR-equivalent van [_costMinor] bij een sessie in een andere
  /// valuta (#2438); `null` bij EUR of een ontbrekende koers.
  int? _costEurMinor;

  /// De sessierun waar [_costMinor] bij hoort; de presentator verhoogt hem
  /// bij een reset zodat dit venster weet dat een lager bedrag klopt.
  int _costRun = 0;

  /// Volgt de kijkstand (zoom + scrollpositie) van een groot mermaid-diagram op
  /// de presentatie-dia (#930): de presentator zoomt/scrolt, hier zetten we
  /// dezelfde stand.
  final MermaidViewController _mermaidView = MermaidViewController();
  final TimelineViewController _timelineView = TimelineViewController();

  /// Spiegelt de grafiek-hover met het presentatorscherm: een hover hier stuurt
  /// de presentator aan, en een hover daar licht hier dezelfde reeks/taartpunt
  /// op. Dezelfde opzet als [_mermaidView].
  final ChartHoverController _chartHover = ChartHoverController();
  final WindowMessageStream<ChartHover> _chartHoverStream =
      WindowMessageStream<ChartHover>();
  // Hoogst verwerkte 'update'-sequencenummer; oudere berichten worden genegeerd.
  int _lastUpdateSeq = -1;

  /// Hoogste volgnummer per soort momentopname en dia (tabel, checklist). Elk
  /// bericht bevat de hele inhoud, dus een late oudere zou de nieuwere wissen.
  final Map<String, int> _snapshotSeq = {};

  bool _staleSnapshot(String kind, int slide, Object? seq) {
    final n = (seq as num?)?.toInt();
    final key = '$kind:$slide';
    if (isStaleUpdateSeq(n, _snapshotSeq[key] ?? -1)) return true;
    if (n != null) _snapshotSeq[key] = n;
    return false;
  }

  // Annotation layer, keyed by slide index (the beamer has no stable ids).
  final Map<int, List<InkStroke>> _ink = {};
  int? _laserIndex;
  Offset? _laserPoint;
  // The stroke the presenter is drawing right now, mirrored live until it
  // commits (then it arrives as a normal stroke over the 'ink' channel).
  int? _activeIndex;
  InkStroke? _activeStroke;

  // Live question state pushed by the presenter, plus the slide index it
  // belongs to (so it never leaks onto another slide).
  QuestionView? _questionView;
  int _questionIndex = -1;

  @override
  void initState() {
    super.initState();
    _applyEnvelope(widget.args);
    unawaited(_connectChannels());
    _chartHover.addListener(_broadcastChartHover);
  }

  /// Bouwt de hele toestand op uit een openings-envelop — bij de eerste start
  /// uit [AudienceWindowApp.args], bij 'reopen' uit het meegestuurde bericht
  /// (#3540). Een geparkeerd venster wordt hergebruikt omdat het vernietigen
  /// van een tweede FlView op X11 het proces kan eindigen (GLX BadAccess,
  /// flutter/flutter#196709); hergebruik vraagt dus dat géén restant van de
  /// vorige sessie meekomt — geen streep, vraag, hover, kostenregel of
  /// volgnummer.
  void _applyEnvelope(Map<String, dynamic> args) {
    _keyboard = PresentationKeyboard();
    _index = 0;
    _richTextPage = 0;
    _menuCategory = 0;
    _stepIndex = 0;
    _blank = 0;
    _timedPhase = -1;
    _countdown = 3;
    _docMode = false;
    _docPages = const [];
    _docLastSeq = -1;
    _costMinor = null;
    _costCurrency = 'EUR';
    _costEurMinor = null;
    _costRun = 0;
    _lastUpdateSeq = -1;
    _snapshotSeq.clear();
    _ink.clear();
    _laserIndex = null;
    _laserPoint = null;
    _activeIndex = null;
    _activeStroke = null;
    _questionView = null;
    _questionIndex = -1;
    _styleProfiles = const {};
    _scheme = CockpitColorScheme.standard;
    _mermaidView.reset();
    _timelineView.setFraction(0);
    _chartHover.setLocal(null);
    _chartHover.setExternal(null);
    _chartHoverStream.reset();

    final markdown = args['markdown'] as String? ?? '';
    _projectPath = args['projectPath'] as String?;
    _remoteAssetBase = args['remoteAssetBase'] as String?;
    _index = (args['index'] as num?)?.toInt() ?? 0;
    // De styling komt naast de markdown binnen; zie [beamerStyleProfileKey].
    final profileJson = args[beamerStyleProfileKey];
    _theme = profileJson is Map
        ? ThemeProfile.fromJson(Map<String, Object?>.from(profileJson))
        : const ThemeProfile();
    // De diastijlen van de stijlwissel (#2996); een naam die niet meekwam
    // degradeert per dia op de deckstijl, zoals elders.
    final stylesJson = args[beamerStyleProfilesKey];
    if (stylesJson is Map) {
      _styleProfiles = {
        for (final e in stylesJson.entries)
          if (e.value is Map)
            e.key.toString(): ThemeProfile.fromJson(
              Map<String, Object?>.from(e.value as Map),
            ),
      };
    }
    if (args['kind'] == 'document') {
      // Documentmodus (#2487): de pagina's staan als regelbereiken in de
      // envelop; updates leveren telkens de volledige pagina, dus een
      // gemiste of herstartte sessie heelt met de volgende snapshot.
      _docMode = true;
      final lines = markdown.split('\n');
      final ranges = args['pages'];
      _docPages = [
        if (ranges is List)
          for (final r in ranges)
            if (r is List && r.length == 2)
              lines
                  .sublist(
                    (r[0] as num).toInt().clamp(0, lines.length),
                    (r[1] as num).toInt().clamp(0, lines.length),
                  )
                  .join('\n'),
      ];
      if (_docPages.isEmpty) _docPages = [markdown];
    }
    final deck = _docMode ? null : MarkdownService().parseDeck(markdown);
    _slides = deck?.slides ?? const [];
    _slideAspect = slideAspectRatio(deck?.slideSize);
    _reportLanguage = deck?.language ?? '';
    final marpStyleJson = args['marpStyle'];
    _marpStyle = marpStyleJson is Map
        ? MarpStyle.fromJson(Map<String, Object?>.from(marpStyleJson))
        : (deck?.marpStyle ?? const MarpStyle());
    final schemeJson = args['cockpitColorScheme'];
    if (schemeJson is Map) {
      _scheme = CockpitColorScheme.fromJson(
        Map<String, Object?>.from(schemeJson),
      );
    }
    _tlp = deck?.tlp ?? TlpLevel.none;
    _organization = deck?.organization ?? '';
    _improvementY01 = deck?.improvementY01Metric ?? ImprovementY01Metric.empty;
    _showClassificationWatermark =
        args['classificationWatermarkEnabled'] as bool? ?? false;
    _allowRemoteMedia = args['allowRemoteMedia'] as bool? ?? false;
    // Pre-existing strokes passed at creation, keyed by index.
    final ink = args['ink'];
    if (ink is Map) {
      ink.forEach((k, v) {
        final i = int.tryParse('$k');
        if (i != null && v is List) _ink[i] = decodeStrokes(v);
      });
    }
  }

  /// De tweede engine kan starten voordat zijn native vensterkanaal bestaat.
  /// Blijf daarom registreren tot de brug klaar is en laat de presenter daarna
  /// zijn volledige toestand opnieuw sturen. Zonder deze handdruk liet een
  /// mislukte eerste update de beamer blijvend op de openingsdia staan.
  Future<void> _connectChannels() async {
    while (mounted) {
      try {
        await audienceChannel.setMethodCallHandler(_onPresenterCall);
        break;
      } catch (e) {
        if (_permanentChannelFailure(e)) {
          logWarning('AudienceWindowApp: channel registration failed', e);
          if (!_presenterReady.isCompleted) _presenterReady.complete(false);
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
    unawaited(_announceReady());
  }

  /// Meldt dit venster gereed bij de presentator, opnieuw proberend tot de
  /// andere kant zijn handler heeft. Bij 'reopen' (#3540) is dit dezelfde
  /// handdruk als bij een vers venster: de presentator registreert pas ná
  /// `AudienceWindowHandle.open`, dus zonder retry zou het meldingsmoment
  /// verdwenen zijn voordat er een ontvanger was.
  Future<void> _announceReady() async {
    // Documenten ontvangen alleen pagina's. Hun presentator registreert
    // geen terugkanaal, ook niet bij hergebruik van een X11-venster.
    if (_docMode) return;
    final ready = _presenterReady;
    while (mounted && identical(ready, _presenterReady)) {
      try {
        await PresenterMethod.ready.send();
        if (!ready.isCompleted) ready.complete(true);
        return;
      } catch (e) {
        if (_permanentChannelFailure(e)) {
          logWarning('AudienceWindowApp: presenter connection failed', e);
          if (!ready.isCompleted) ready.complete(false);
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  }

  @override
  void dispose() {
    if (!_presenterReady.isCompleted) _presenterReady.complete(false);
    audienceChannel.setMethodCallHandler(null);
    _mermaidView.dispose();
    _timelineView.dispose();
    _chartHover.removeListener(_broadcastChartHover);
    _chartHover.dispose();
    super.dispose();
  }

  /// Deelt een hover op het beamerbeeld met het presentatorscherm. Leest alleen
  /// [ChartHoverController.local]; een van de presentator ontvangen hover (extern)
  /// verandert `local` niet en wordt dus niet teruggekaatst. De index reist mee
  /// zodat een late hover nooit op een andere dia belandt.
  void _broadcastChartHover() {
    final hover = _chartHover.local;
    final seq = _chartHoverStream.nextFor(hover);
    if (seq == null) return;
    _send(PresenterMethod.chartHover, {
      'seq': seq,
      'index': _index,
      'hover': hover?.toJson(),
    });
  }

  void _applyTimedUpdate(Map<String, dynamic> message) {
    _timedPhase = (message['timedPhase'] as num?)?.toInt() ?? -1;
    _countdown = (message['countdown'] as num?)?.toInt() ?? 3;
  }

  /// Documentpresentatie (#2487): elke bevestigde edit én elke paginawissel
  /// duwt de volledige pagina met revisie — een gemiste update heelt met de
  /// volgende snapshot, een oude overschrijft nooit een nieuwere.
  void _applyDocUpdate(Map<String, Object?> m) {
    final seq = (m['seq'] as num?)?.toInt();
    if (isStaleUpdateSeq(seq, _docLastSeq)) return;
    final i = (m['index'] as num).toInt();
    if (i < 0 || i >= _docPages.length) return;
    if (seq != null) _docLastSeq = seq;
    setState(() {
      _index = i;
      _docPages[i] = m['markdown'] as String;
    });
  }

  Future<dynamic> _onPresenterCall(MethodCall call) async {
    if (!mounted) return null;
    final message = AudienceMethod.decode(call);
    if (message == null) return null;
    final (:method, arguments: m) = message;
    switch (method) {
      case AudienceMethod.reopen:
        // Hergebruik van het geparkeerde venster (#3540): de envelop vervangt
        // de hele sessietoestand, en de gereed-melding laat de presentator
        // zijn volledige toestand opnieuw sturen — dezelfde handdruk als bij
        // een vers venster.
        if (!_presenterReady.isCompleted) _presenterReady.complete(false);
        _presenterReady = Completer<bool>();
        setState(() {
          _applyEnvelope(Map<String, dynamic>.from(m['envelope'] as Map));
        });
        unawaited(_announceReady());
      case AudienceMethod.docUpdate:
        _applyDocUpdate(m);
      case AudienceMethod.update:
        // Verwerp verouderde updates: aanroepen komen niet gegarandeerd in
        // volgorde binnen, en bij snel navigeren mag een oudere slide een
        // nieuwere nooit overschrijven.
        final seq = (m['seq'] as num?)?.toInt();
        if (isStaleUpdateSeq(seq, _lastUpdateSeq)) return null;
        if (seq != null) _lastUpdateSeq = seq;
        setState(() {
          _index = (m['index'] as num).toInt();
          _richTextPage = (m['richTextPage'] as num?)?.toInt() ?? 0;
          _menuCategory = (m['menuCategory'] as num?)?.toInt() ?? 0;
          _stepIndex = (m['stepIndex'] as num?)?.toInt() ?? 0;
          _blank = (m['blank'] as num?)?.toInt() ?? 0;
          _applyTimedUpdate(m);
          _laserPoint = null; // laser never carries over to another slide
          _activeStroke = null; // nor does an in-progress stroke
          // Drop a stale question overlay when moving to a different slide. If a
          // 'question' message for this index already arrived (either order),
          // _questionIndex matches and the overlay is kept.
          if (_questionIndex != _index) _questionView = null;
        });
        _timelineView.setFraction((m['timelineView'] as num?)?.toDouble() ?? 0);
        // Een hover hoort bij één dia: wis bij het wisselen wat er nog van de
        // vorige lag (zowel de eigen als de van de presentator ontvangen hover).
        _chartHover.setLocal(null);
        _chartHover.setExternal(null);
      case AudienceMethod.videoPlayback:
        await _setVideoPlaying(m);
      case AudienceMethod.mermaidView:
        // De presentator zoomt/scrolt een groot diagram; volg dezelfde kijkstand
        // (#930). Alleen als dit venster op dezelfde slide staat. De stand is
        // maat-onafhankelijk (zoomfactor + kind-fracties), dus rechtstreeks toe
        // te passen ondanks de andere pixelmaat.
        if ((m['index'] as num).toInt() == _index) {
          _mermaidView.set(
            scale: (m['scale'] as num).toDouble(),
            fx: (m['fx'] as num).toDouble(),
            fy: (m['fy'] as num).toDouble(),
          );
        }
      case AudienceMethod.timelineView:
        // Handmatige of automatische scroll op de presenter wordt als fractie
        // gespiegeld, zodat een anders bemeten beamervenster hetzelfde deel van
        // de rail toont.
        if ((m['index'] as num).toInt() == _index) {
          _timelineView.setFraction((m['fraction'] as num).toDouble());
        }
      case AudienceMethod.costTick:
        _applyCostTick(m);
      case AudienceMethod.chartHover:
        _applyChartHover(m);
      case AudienceMethod.question:
        final i = (m['index'] as num).toInt();
        final raw = m['view'];
        setState(() {
          _questionIndex = i;
          _questionView = raw is Map
              ? QuestionView.fromJson(Map<String, dynamic>.from(raw))
              : null;
        });
      case AudienceMethod.ink:
        final i = (m['index'] as num).toInt();
        setState(() => _ink[i] = decodeStrokes(m['strokes'] as List));
      case AudienceMethod.inkLive:
        final i = (m['index'] as num).toInt();
        final s = m['stroke'];
        setState(() {
          _activeIndex = i;
          _activeStroke = s == null
              ? null
              : InkStroke.fromJson(Map<String, dynamic>.from(s as Map));
        });
      case AudienceMethod.laser:
        final i = (m['index'] as num).toInt();
        final pt = m['point'] as List?;
        setState(() {
          _laserIndex = i;
          _laserPoint = pt == null
              ? null
              : Offset((pt[0] as num).toDouble(), (pt[1] as num).toDouble());
        });
      case AudienceMethod.checklistUpdate:
        final i = (m['slideIndex'] as num).toInt();
        if (i < 0 || i >= _slides.length) return null;
        if (_staleSnapshot('checklist', i, m['seq'])) return null;
        setState(() {
          _slides[i] = _slides[i].copyWith(
            bullets: List<String>.from(m['bullets'] as List),
            bullets2: List<String>.from(m['bullets2'] as List),
          );
          invalidateSplitRunLayout(_slides);
        });
      case AudienceMethod.tableUpdate:
        _applyTableUpdate(m);
      case AudienceMethod.replaceDeck:
        // Een live-fix tijdens presenteren (#914) kan het aantal dia's
        // veranderen (splitsen); de smalle bullet-/tabelkanalen volstaan dan
        // niet. De beamer krijgt de verse markdown en herrendert vanaf de
        // meegestuurde positie.
        final deck = MarkdownService().parseDeck(m['markdown'] as String);
        final next = deck?.slides ?? const <Slide>[];
        final i = (m['index'] as num).toInt();
        final ink = m['ink'];
        setState(() {
          _slides = next;
          if (ink is Map) _replaceInk(ink);
          _index = next.isEmpty ? 0 : i.clamp(0, next.length - 1);
          _improvementY01 =
              deck?.improvementY01Metric ?? ImprovementY01Metric.empty;
        });
    }
    return null;
  }

  Future<void> _setVideoPlaying(Map<String, Object?> arguments) async {
    final playing = arguments['playing'] as bool;
    final index = (arguments['index'] as num).toInt();
    final seq = (arguments['seq'] as num).toInt();

    bool isCurrent() =>
        mounted &&
        !_docMode &&
        index == _index &&
        seq == _lastUpdateSeq &&
        _blank == 0 &&
        _timedPhase != 0 &&
        _timedPhase != 1 &&
        _timedPhase != 4 &&
        index >= 0 &&
        index < _slides.length;

    if (!isCurrent()) return;
    final slide = _slides[index];
    // An index update can arrive before the matching video widget is mounted.
    await waitForUiFrame();
    if (!isCurrent() || !identical(_slides[index], slide)) return;
    await _videoPlayback.setPlaying(
      playing,
      slideId: slide.id,
      isCurrent: () => isCurrent() && identical(_slides[index], slide),
    );
  }

  /// Een live tabelwijziging van de presentator: rijen én uitlijning, want
  /// beide zijn bewerkbaar en verhuizen mee met kolommen.
  void _applyTableUpdate(Map<String, Object?> m) {
    final i = (m['slideIndex'] as num).toInt();
    if (i < 0 || i >= _slides.length || _staleSnapshot('table', i, m['seq'])) {
      return;
    }
    final raw = m['tableRows'] as List;
    final rows = raw
        .map(
          (row) =>
              List<String>.from((row as List).map((cell) => cell.toString())),
        )
        .toList();
    final aligns = m['alignments'];
    setState(() {
      _slides[i] = _slides[i].copyWith(
        tableRows: rows,
        // Een oudere presenter stuurt geen uitlijning: dan blijft die staan.
        tableColumnAlignments: aligns is List
            ? [
                for (final a in aligns)
                  TableAlign.values.firstWhere(
                    (v) => v.name == a,
                    orElse: () => TableAlign.left,
                  ),
              ]
            : null,
      );
      invalidateSplitRunLayout(_slides);
    });
  }

  /// Annotaties hangen aan de index; die is na een nieuwe reeks verschoven,
  /// dus de oude sleutels kloppen niet meer.
  void _replaceInk(Map<dynamic, dynamic> ink) {
    _ink.clear();
    ink.forEach((k, v) {
      final n = int.tryParse('$k');
      if (n != null && v is List) _ink[n] = decodeStrokes(v);
    });
  }

  /// De presentator zweeft over de grafiek; toon dezelfde markering hier.
  /// Alleen als dit venster op dezelfde dia staat (net als 'mermaidView').
  /// Het volgnummer maakt een snelle hover A -> B -> weg bestand tegen
  /// berichten die door de vensterbrug buiten volgorde aankomen.
  /// #2437: het oplopende sessietotaal van de expliciete kostenmodus. De
  /// teller loopt monotoon binnen een run; een vertraagd bericht kan alleen
  /// een oudere (kleinere) waarde dragen en wordt geweigerd — behalve bij een
  /// nieuwe run, want een reset van de presentator moet hier ook tellen.
  void _applyCostTick(Map<String, Object?> m) {
    final minor = (m['minor'] as num).toInt();
    final run = (m['run'] as num?)?.toInt() ?? 0;
    if (run < _costRun) return;
    if (run == _costRun && _costMinor != null && minor < _costMinor!) return;
    setState(() {
      _costRun = run;
      _costMinor = minor;
      _costCurrency = m['currency'] as String;
      _costEurMinor = (m['eur'] as num?)?.toInt();
    });
  }

  void _applyChartHover(Map<String, Object?> m) {
    if (!_chartHoverStream.accept((m['seq'] as num?)?.toInt())) return;
    if ((m['index'] as num).toInt() == _index) {
      _chartHover.setExternal(ChartHover.fromJson(m['hover']));
    }
  }

  void _send(PresenterMethod method, [Map<String, Object?>? arguments]) {
    if (_docMode) return;
    unawaited(_sendWhenReady(method, arguments));
  }

  Future<void> _sendWhenReady(
    PresenterMethod method,
    Map<String, Object?>? arguments,
  ) async {
    if (!await _presenterReady.future || !mounted) return;
    // De presenter kan intussen gesloten zijn; invoer naar een verdwenen
    // venster mag het beamerscherm niet laten vastlopen.
    await method.send(arguments).catchError((_) => null);
  }

  /// Reveal count for a timeline in step mode, mirroring the presenter so the
  /// beamer stays in sync; null when the slide isn't a stepping timeline.
  int? _timelineRevealedFor(Slide slide) {
    final plan = PresentationStepPlan.forSlide(slide);
    if (plan is! TimelineStepPlan) return null;
    return plan.revealedEventCount(_stepIndex);
  }

  /// Callout bullet reveal count, mirroring the presenter; null when the slide
  /// isn't in callout-reveal step mode.
  int? _calloutRevealedBulletCount(Slide slide) {
    return bulletRevealedCountForSlide(slide, _stepIndex);
  }

  /// Galerij-zichtbaar aantal in stapel-stapmodus (#2838), gedeeld met de
  /// presentator zodat het beamerscherm dezelfde stapel toont; null bij
  /// raster-lay-out (dan staat alles er meteen).
  int? _galleryVisibleFor(Slide slide) =>
      galleryVisibleForSlide(slide, _stepIndex);

  /// Cmd+W / Ctrl+W op het beamervenster vraagt de presenter de presentatie af
  /// te sluiten (die ruimt dit venster daarna op).
  ///
  /// Elke andere toets sturen we óók naar de presenter, die hem afhandelt alsof
  /// hij op het laptopvenster was ingetikt. Dat moet, want dit is een eigen
  /// venster: zodra het de toetsenbordfocus heeft — één klik op het beamerbeeld
  /// is genoeg — bleef er van de hele sneltoetsenset niets over. Wie op dat
  /// moment in een tabel stond te typen kwam er met Escape niet meer uit.
  ///
  /// De modifiers reizen mee: dit venster draait op een eigen engine, dus de
  /// [HardwareKeyboard] aan de presenterkant weet niets van wat hier ingedrukt
  /// staat.
  KeyEventResult _handleKey(FocusNode _, KeyEvent event) {
    if (!_keyboard.accepts(event)) return KeyEventResult.ignored;
    final keys = HardwareKeyboard.instance;
    return _handleLogicalKey(
      event.logicalKey,
      meta: keys.isMetaPressed,
      control: keys.isControlPressed,
      shift: keys.isShiftPressed,
    );
  }

  KeyEventResult _handleLogicalKey(
    LogicalKeyboardKey key, {
    bool meta = false,
    bool control = false,
    bool shift = false,
  }) {
    if (!mounted) return KeyEventResult.ignored;
    if ((meta || control) && key == LogicalKeyboardKey.keyW) {
      _send(PresenterMethod.exit);
      return KeyEventResult.handled;
    }
    _send(PresenterMethod.key, {
      'keyId': key.keyId,
      'meta': meta,
      'control': control,
      'shift': shift,
    });
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          autofocus: true,
          onKeyEvent: _handleKey,
          child: DeckAssetScope(
            deckUrl: _remoteAssetBase,
            child: Stack(children: [_body(), const MermaidRenderHostLayer()]),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_docMode) return _docBody();
    if (_slides.isEmpty) return const SizedBox.shrink();
    if (_timedPhase == 0) return _timedWaitingSurface();
    if (_timedPhase == 1) return _timedCountdownSurface();
    if (_timedPhase == 4) return const ColoredBox(color: Colors.black);
    if (_blank != 0) {
      return Container(color: _blank == 2 ? Colors.white : Colors.black);
    }
    final slide = _slides[_index.clamp(0, _slides.length - 1)];
    return GestureDetector(
      onTap: () => _send(PresenterMethod.next),
      onSecondaryTap: () => _send(PresenterMethod.prev),
      child: SizedBox.expand(child: _canvas(slide)),
    );
  }

  /// De documentmodus (#2487): de huidige pagina als leesweergave — de
  /// beamer bewerkt nooit; wat hier staat is de laatste bevestigde revisie.
  Widget _docBody() {
    if (_docPages.isEmpty) return const SizedBox.shrink();
    final page = _docPages[_index.clamp(0, _docPages.length - 1)];
    return ColoredBox(
      color: AppTheme.parseHexColor(_theme.slideBackgroundColor),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 40),
        child: DocumentMarkdownView(
          page,
          maxTextWidth: null,
          themeProfile: _theme,
          chartTheme: _theme,
        ),
      ),
    );
  }

  Widget _timedWaitingSurface() => const ColoredBox(
    color: Colors.black,
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.fromBorderSide(
            BorderSide(color: PresenterPalette.laserGreen, width: 3),
          ),
        ),
        child: SizedBox(
          width: 92,
          height: 92,
          child: Icon(
            Icons.auto_awesome_motion,
            color: PresenterPalette.laserGreen,
            size: 38,
          ),
        ),
      ),
    ),
  );

  Widget _timedCountdownSurface() => ColoredBox(
    color: Colors.black,
    child: Center(
      child: Text(
        '$_countdown',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 112,
          fontWeight: FontWeight.w300,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    ),
  );

  /// Het profiel dat op dia [index] wordt getoond — deckstijl of de actieve
  /// stijlwissel (#2996), over dezelfde cascade als de presentator.
  ThemeProfile _profileAt(int index) =>
      resolveSlideStyle(_theme, _styleProfiles.values.toList(), _slides, index);

  /// A slide in the deck's aspect letterboxed to fit the screen, mirroring the presenter's view.
  Widget _canvas(Slide slide) {
    return PresentationKeyScope.layout(
      onKey: _handleLogicalKey,
      builder: (_, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final ratio = _slideAspect;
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
                // Spiegelt de grafiek-hover met het presentatorscherm (net als de
                // mermaid-kijkstand hierboven).
                ChartHoverScope(
                  controller: _chartHover,
                  child: SlidePreviewWidget(
                    slideAspect: _slideAspect,
                    slide: slide,
                    projectPath: _projectPath,
                    themeProfile: _profileAt(_index),
                    deckMarpStyle: _marpStyle,
                    cockpitColorScheme: _scheme,
                    onLinkTap: openExternalUrl,
                    slideNumber: _index + 1,
                    slideCount: _slides.length,
                    numberStart: numberedListStartFor(_slides, _index),
                    scopeCia: deckScopeCiaIndex(_slides),
                    reportLanguage: _reportLanguage,
                    fitScaleOverride: sharedSplitFitScale(
                      _slides,
                      _index,
                      _profileAt(_index),
                      _profileAt(_index).fontFamily,
                      slideAspect: _slideAspect,
                      deckHeader: _marpStyle.header,
                    ),
                    splitRunPosition: splitRunPositionFor(_slides, _index),
                    richTextPage: _richTextPage,
                    menuCategory: _menuCategory,
                    showRichTextPageControls: false,
                    timelineRevealedCount: _timelineRevealedFor(slide),
                    timelineViewController: _timelineView,
                    timelineInteractive: false,
                    calloutRevealedBulletCount: _calloutRevealedBulletCount(
                      slide,
                    ),
                    galleryVisibleCount: _galleryVisibleFor(slide),
                    tlp: _tlp,
                    organization: _organization,
                    showClassificationWatermark: _showClassificationWatermark,
                    presentationMode: true,
                    // Volgt de kijkstand van de presentator voor een groot diagram
                    // (#930); die komt via 'mermaidView' binnen. Het publieksvenster
                    // toont alleen mee — geen eigen gebaren of zoomknoppen.
                    scrollableMermaid: true,
                    mermaidViewController: _mermaidView,
                    mermaidInteractive: false,
                    onChecklistItemToggle: (column, itemIndex) =>
                        _send(PresenterMethod.checklistToggle, {
                          'slideIndex': _index,
                          'column': column,
                          'itemIndex': itemIndex,
                        }),
                    questionView: _questionIndex == _index
                        ? _questionView
                        : null,
                    onAnswerSelected: (i) => _send(
                      PresenterMethod.answerSelected,
                      {'slideIndex': _index, 'optionIndex': i},
                    ),
                    onAnswerSubmit: () => _send(PresenterMethod.answerSubmit, {
                      'slideIndex': _index,
                    }),
                    enableMedia: true,
                    autoplayMedia: true,
                    videoPlayback: _videoPlayback,
                    allowRemoteMedia: _allowRemoteMedia,
                    // Media finishing on the beamer drives auto-advance.
                    onAudioComplete: () => _send(
                      PresenterMethod.mediaComplete,
                      {'index': _index, 'kind': 'audio'},
                    ),
                    onVideoComplete: () => _send(
                      PresenterMethod.mediaComplete,
                      {'index': _index, 'kind': 'video'},
                    ),
                    improvementY01: _improvementY01,
                  ),
                ),
                AnnotationLayer(
                  strokes: [
                    ...?_ink[_index],
                    // The live in-progress stroke renders just like a committed
                    // one, so the audience sees the line grow as it's drawn.
                    if (_activeStroke != null && _activeIndex == _index)
                      _activeStroke!,
                  ],
                  interactive: false,
                  laserPoint: _laserIndex == _index ? _laserPoint : null,
                ),
                // Expliciete kostenmodus (#2437): het lopende sessietotaal
                // rechtsonder op de beamerdia. Leest `_costMinor` uit de
                // 'costTick'-berichten — nooit een dia-onderdeel. Wijkt uit
                // voor de TLP-badge of het logo als die de hoek bezet (#3356).
                if (_costMinor != null)
                  Positioned(
                    right: slideW * 0.015,
                    bottom:
                        slideH * 0.02 +
                        bottomRightCornerReserve(
                          slide,
                          _profileAt(_index),
                          effectiveTlp(deckTlp: _tlp, slideTlp: slide.tlp),
                          slideW,
                        ),
                    child: CostOverlay(
                      minor: _costMinor!,
                      eurMinor: _costEurMinor,
                      currency:
                          costCurrencyByCode(_costCurrency) ??
                          kCostCurrencies.first,
                      slideWidth: slideW,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
