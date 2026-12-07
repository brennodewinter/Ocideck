import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import '../../models/marp_style.dart';
import '../../models/settings.dart';
import '../../models/slide.dart';
import '../../models/slide_format.dart';
import '../../services/file_service.dart';
import '../../services/slide_dedup_service.dart';
import '../../services/slide_image_refs.dart';
import '../../theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../slides/slide_preview.dart';
import 'dialog_shell.dart';
import 'slide_diff_dialog.dart';
import '../../platform/platform_features.dart';
import '../duplicate_badges.dart' show formatModifiedDate;

part 'import_slides_panes.dart';

typedef _PresentationResult = ({
  ScannedPresentation presentation,
  List<_Occ> slides,
});

/// One place a slide was found while scanning: the deck plus the slide. Used to
/// de-duplicate identical slides across decks and to label where they live.
class _Occ {
  final ScannedPresentation pres;
  final Slide slide;
  final int index;
  final String signature;
  const _Occ(this.pres, this.slide, this.index, this.signature);

  String get sourceName =>
      pres.deck.title.isEmpty ? pres.fileName : pres.deck.title;

  /// 1-based position of the slide in its deck, for labels/tooltips.
  int get slideNumber => index + 1;

  /// De vindplaats plus de wijzigingsdatum van dat bestand — bij kopieën en
  /// look-alikes is juist "welke is de nieuwste" de vraag die het label moet
  /// beantwoorden.
  String label(AppLocalizations l10n) {
    final date = formatModifiedDate(pres.modified);
    final where = '$sourceName · ${l10n.d('slide')} $slideNumber';
    return date.isEmpty ? where : '$where · $date';
  }
}

/// Volgorde van de presentatielijst en van de import. De scan sorteert op naam.
enum _SortMode { name, dateDesc, dateAsc }

/// Dialog that scans a directory for other Marp presentations, lets the user
/// search across them and pick individual slides to import. Returns the
/// selected slides (with image paths resolved to absolute paths) or null when
/// the dialog was cancelled.
class ImportSlidesDialog extends StatefulWidget {
  final FileService fileService;
  final String? initialDirectory;
  final String? excludePath;

  const ImportSlidesDialog({
    super.key,
    required this.fileService,
    required this.initialDirectory,
    this.excludePath,
  });

  static Future<List<Slide>?> show(
    BuildContext context, {
    required FileService fileService,
    required String? initialDirectory,
    String? excludePath,
  }) {
    return showDialog<List<Slide>>(
      context: context,
      builder: (_) => ImportSlidesDialog(
        fileService: fileService,
        initialDirectory: initialDirectory,
        excludePath: excludePath,
      ),
    );
  }

  @override
  State<ImportSlidesDialog> createState() => _ImportSlidesDialogState();
}

class _ImportSlidesDialogState extends State<ImportSlidesDialog> {
  SlideDedupService _dedup = SlideDedupService();
  String? _directory;
  bool _loading = false;
  int _scanRequest = 0;
  List<_PresentationResult> _presentations = const [];
  List<_PresentationResult> _visible = const [];
  Map<String, List<_Occ>> _occurrences = const {};
  Map<String, List<_Occ>> _similar = const {};
  final Map<String, _Occ> _selected = {};
  String? _activePath;
  String _query = '';
  _SortMode _sortMode = _SortMode.name;
  double _thumbnailScale = 100;

  @override
  void initState() {
    super.initState();
    _directory = widget.initialDirectory;
    if (_directory != null) _scan();
  }

  Future<void> _scan() async {
    final dir = _directory;
    if (dir == null) return;
    final request = ++_scanRequest;
    setState(() => _loading = true);
    final results = await widget.fileService.scanPresentations(
      dir,
      excludePath: widget.excludePath,
    );
    if (!mounted || request != _scanRequest) return;
    setState(() {
      _indexPresentations(results);
      _restoreSelection();
      _updateVisible();
      _loading = false;
    });
  }

  void _indexPresentations(List<ScannedPresentation> results) {
    _dedup = SlideDedupService();
    _presentations = [
      for (final presentation in results)
        (
          presentation: presentation,
          slides: [
            for (final (index, slide) in presentation.deck.slides.indexed)
              _Occ(presentation, slide, index, _dedup.signatureOf(slide)),
          ],
        ),
    ];
    _occurrences = {};
    for (final result in _presentations) {
      for (final occurrence in result.slides) {
        (_occurrences[occurrence.signature] ??= []).add(occurrence);
      }
    }
  }

  void _restoreSelection() {
    // Na herladen zijn de Slide-instanties nieuw. De gekozen vindplaats
    // blijft geldig zolang dezelfde dia in het bronbestand voorkomt.
    for (final previous in _selected.values.toList()) {
      final current = _occurrences[previous.signature]
          ?.where((occurrence) => occurrence.pres.path == previous.pres.path)
          .firstOrNull;
      if (current == null) {
        _selected.remove(previous.signature);
      } else {
        _selected[previous.signature] = current;
      }
    }
  }

  Future<void> _pickDirectory() async {
    // Ook hier, niet alleen bij de aanroeper in slide_list_panel.dart: op web
    // bestaat `getDirectoryPath` niet en geeft het stil null terug, en dan
    // doet de knop niets zonder één woord uitleg (#150). De poort bij de
    // aanroeper is vandaag correct, maar dit bestand kon dat niet zelf
    // bewijzen — en een garantie die elders staat, verdwijnt bij de
    // eerstvolgende nieuwe aanroeper.
    if (!supportsLocalProjectFolders) return;
    final result = localDirectoryPath(
      await FilePicker.pickDirectory(
        dialogTitle: context.l10n.d('Map met presentaties kiezen'),
        initialDirectory: _directory,
      ),
    );
    if (!mounted) return;
    if (result != null) {
      setState(() {
        _directory = result;
        _activePath = null;
        _selected.clear();
      });
      await _scan();
    }
  }

  String _searchText(Slide slide) {
    return [
      slide.title,
      slide.subtitle,
      ...slide.bullets,
      slide.quote,
      slide.quoteAuthor,
      slide.customMarkdown,
      slide.type.label,
    ].join(' ').toLowerCase();
  }

  /// The scanned decks in the order the toolbar's sort choice dictates. The
  /// scan already delivers title order, so only the date modes re-shuffle;
  /// decks without a file mtime (remote sources, failed stat) sink to the
  /// bottom in both directions.
  List<_PresentationResult> _ordered() {
    if (_sortMode == _SortMode.name) return _presentations;
    return List.of(_presentations)..sort((a, b) {
      final am = a.presentation.modified;
      final bm = b.presentation.modified;
      if (am == null) return bm == null ? 0 : 1;
      if (bm == null) return -1;
      return _sortMode == _SortMode.dateDesc
          ? bm.compareTo(am)
          : am.compareTo(bm);
    });
  }

  /// Zoek in alle presentaties en bewaar per bron één kaart per inhoudssignatuur.
  void _updateVisible() {
    final q = _query.trim().toLowerCase();
    final results = <_PresentationResult>[];
    final matches = <String, _Occ>{};
    for (final (:presentation, :slides) in _ordered()) {
      final nameMatch =
          q.isEmpty ||
          presentation.deck.title.toLowerCase().contains(q) ||
          presentation.fileName.toLowerCase().contains(q);
      final matching = <String, _Occ>{};
      for (final occurrence in slides) {
        if (nameMatch || _searchText(occurrence.slide).contains(q)) {
          matching.putIfAbsent(occurrence.signature, () => occurrence);
          matches.putIfAbsent(occurrence.signature, () => occurrence);
        }
      }
      if (nameMatch || matching.isNotEmpty) {
        results.add((
          presentation: presentation,
          slides: matching.values.toList(),
        ));
      }
    }
    _indexSimilarSlides(matches.values.toList());
    _visible = results;
    if (!results.any((result) => result.presentation.path == _activePath)) {
      _activePath = results.firstOrNull?.presentation.path;
    }
  }

  void _indexSimilarSlides(List<_Occ> matches) {
    // Vergelijk de huidige treffers: bij een gerichte zoekopdracht blijft de
    // vergelijking beschikbaar als de ongerichte lijst daarvoor te groot is.
    final result = _dedup.dedupe(matches, (occurrence) => occurrence.slide);
    _similar = {
      for (final (index, group) in result.groups.indexed)
        if (result.similar[index].isNotEmpty)
          group.signature: [
            for (final other in result.similar[index])
              result.groups[other].primary,
          ],
    };
  }

  List<Slide> _collectSelected() {
    final result = <Slide>[];
    // In de getoonde volgorde, niet de scanvolgorde: wie op datum sorteerde en
    // kaarten van boven naar onder aanvinkte, verwacht ze ook in die volgorde
    // terug in zijn deck.
    for (final (:presentation, :slides) in _ordered()) {
      for (final occurrence in slides) {
        if (_selected[occurrence.signature] != occurrence) continue;
        // Élke verwijzing wordt absoluut gemaakt tegen het bron-deck, ook een
        // `![…](…)` in de vrije tekst. Een relatief pad betekent hier iets
        // anders dan in de presentatie waar de dia naartoe gaat, dus zonder
        // deze stap wijst het na de import naar de verkeerde map.
        result.add(
          rewriteSlideImagePaths(
            occurrence.slide,
            (path) => _resolveImage(path, presentation.deck.projectPath),
          ),
        );
      }
    }
    return result;
  }

  String _resolveImage(String imagePath, String? projectPath) {
    if (imagePath.isEmpty) return imagePath;
    if (p.isAbsolute(imagePath)) return imagePath;
    if (projectPath != null) return p.join(projectPath, imagePath);
    return imagePath;
  }

  /// Open the side-by-side comparison for a shown slide and its look-alikes.
  void _compare(AppLocalizations l10n, _Occ primary, List<_Occ> similar) {
    SlideDiffRef refOf(_Occ o) => SlideDiffRef(
      label: o.label(l10n),
      slide: o.slide,
      projectPath: o.pres.deck.projectPath,
      themeProfile: o.pres.deck.slideProfileAt(o.index),
      deckMarpStyle: o.pres.deck.marpStyle,
      slideAspect: slideAspectRatio(o.pres.deck.slideSize),
    );

    SlideDiffDialog.show(
      context,
      primary: refOf(primary),
      others: similar.map(refOf).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selectedCount = _selected.length;

    return OciDialogShell(
      width: double.infinity,
      height: double.infinity,
      maxWidth: 1600,
      maxHeight: 1080,
      child: OciDialogScaffold(
        title: l10n.d('Slides importeren'),
        leading: const Icon(Icons.library_add_outlined),
        headerTrailing: selectedCount == 0
            ? null
            : Text(
                '$selectedCount ${l10n.d('geselecteerd')}',
                style: TextStyle(
                  color: AppPalette.of(Theme.of(context)).accentInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _toolbar(),
            if (_visible.isNotEmpty && !_loading) _thumbnailSizeControl(),
            const SizedBox(height: 12),
            Expanded(child: _body()),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.t('cancel')),
          ),
          ElevatedButton.icon(
            onPressed: _loading || selectedCount == 0
                ? null
                : () => Navigator.pop(context, _collectSelected()),
            icon: const Icon(Icons.download_done, size: 16),
            label: Text(
              selectedCount == 0
                  ? l10n.d('Importeren')
                  : '${l10n.d('Importeren')} ($selectedCount)',
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar() {
    final l10n = context.l10n;
    final search = TextField(
      autofocus: true,
      decoration: InputDecoration(
        isDense: true,
        prefixIcon: const Icon(Icons.search, size: 18),
        hintText: l10n.d('Zoek op presentatie, titel of tekst…'),
      ),
      onChanged: (value) => setState(() {
        _query = value;
        _updateVisible();
      }),
    );
    final folder = Tooltip(
      message: _directory ?? l10n.d('Geen map gekozen'),
      child: OutlinedButton.icon(
        onPressed: _pickDirectory,
        icon: const Icon(Icons.folder_open_outlined, size: 16),
        label: Text(
          _directory == null ? l10n.d('Map kiezen') : p.basename(_directory!),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
    // De sorteerkeuze is één compacte menubutton achteraan de rij — zichtbaar
    // voor wie hem zoekt, geen extra regel hoogte voor wie hem niet nodig
    // heeft. In de gestapelde variant deelt hij de regel met de mapknop.
    final sort = _sortButton(l10n);
    final refresh = IconButton(
      tooltip: l10n.d('Vernieuwen'),
      onPressed: _directory == null || _loading ? null : _scan,
      icon: const Icon(Icons.refresh),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 620 ||
            MediaQuery.textScalerOf(context).scale(1) >= 1.5;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              search,
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: folder),
                  refresh,
                  sort,
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: search),
            const SizedBox(width: 8),
            folder,
            refresh,
            sort,
          ],
        );
      },
    );
  }

  /// De sortering van de lijst: de naam-volgorde die de scan oplevert, of op
  /// wijzigingsdatum van het bronbestand in beide richtingen. Hetzelfde
  /// menupatroon als de breedte-keuze in de documenteditor: check-mark op de
  /// actieve keuze, eigen icoon per optie.
  Widget _sortButton(AppLocalizations l10n) {
    PopupMenuItem<_SortMode> item(_SortMode mode, IconData icon, String label) {
      return PopupMenuItem<_SortMode>(
        value: mode,
        child: Row(
          children: [
            Icon(_sortMode == mode ? Icons.check : icon, size: 17),
            const SizedBox(width: 10),
            Expanded(child: Text(label)),
          ],
        ),
      );
    }

    return PopupMenuButton<_SortMode>(
      tooltip: l10n.d('Sorteren'),
      position: PopupMenuPosition.under,
      icon: const Icon(Icons.sort, size: 18),
      onSelected: (mode) => setState(() {
        _sortMode = mode;
        _updateVisible();
      }),
      itemBuilder: (context) => [
        item(_SortMode.name, Icons.sort_by_alpha, l10n.d('Naam')),
        item(
          _SortMode.dateDesc,
          Icons.arrow_downward,
          l10n.d('Nieuwste eerst'),
        ),
        item(_SortMode.dateAsc, Icons.arrow_upward, l10n.d('Oudste eerst')),
      ],
    );
  }

  Widget _thumbnailSizeControl() {
    final l10n = context.l10n;
    final label = l10n.d('Grootte miniaturen');
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 370),
        child: Row(
          children: [
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            Expanded(
              child: Semantics(
                label: label,
                child: Slider(
                  key: const Key('import-thumbnail-size'),
                  value: _thumbnailScale,
                  min: 75,
                  max: 250,
                  divisions: 7,
                  label: '${_thumbnailScale.round()}%',
                  semanticFormatterCallback: (value) => '${value.round()}%',
                  onChanged: (value) => setState(() => _thumbnailScale = value),
                ),
              ),
            ),
            SizedBox(width: 44, child: Text('${_thumbnailScale.round()}%')),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final l10n = context.l10n;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_directory == null) {
      return _empty(
        Icons.folder_off_outlined,
        l10n.d('Kies een map met presentaties om te beginnen.'),
      );
    }
    if (_presentations.isEmpty) {
      return _empty(
        Icons.search_off_outlined,
        l10n.d('Geen andere presentaties (.md) in deze map gevonden.'),
      );
    }
    if (_visible.isEmpty) {
      return _empty(
        Icons.search_off_outlined,
        '${l10n.d('Geen slides gevonden voor')} "$_query".',
      );
    }

    final active = _visible.firstWhere(
      (result) => result.presentation.path == _activePath,
    );
    return _ImportSlidesPanes(
      presentations: _visible,
      active: active,
      onActivate: _activatePresentation,
      thumbnailWidth: 224 * _thumbnailScale / 100,
      cardBuilder: _slideCard,
      allSelected: active.slides.every(
        (occurrence) => _selected.containsKey(occurrence.signature),
      ),
      onToggleAll: (select) => setState(() {
        for (final occurrence in active.slides) {
          if (select) {
            _selected.putIfAbsent(occurrence.signature, () => occurrence);
          } else {
            _selected.remove(occurrence.signature);
          }
        }
      }),
    );
  }

  void _activatePresentation(String path) {
    if (_visible.any((result) => result.presentation.path == path)) {
      setState(() => _activePath = path);
    }
  }

  Widget _slideCard(_Occ occurrence, double width) {
    final deck = occurrence.pres.deck;
    final similar = _similar[occurrence.signature];
    final selected = _selected[occurrence.signature];
    final fromThisPresentation = selected?.pres.path == occurrence.pres.path;
    return _SlideCard(
      slide: occurrence.slide,
      slideNumber: occurrence.slideNumber,
      slideCount: deck.slides.length,
      width: width,
      projectPath: deck.projectPath,
      themeProfile: deck.slideProfileAt(occurrence.index),
      deckMarpStyle: deck.marpStyle,
      slideAspect: slideAspectRatio(deck.slideSize),
      modified: occurrence.pres.modified,
      selected: selected != null,
      otherSource: fromThisPresentation ? null : selected,
      occurrences: _occurrences[occurrence.signature]!,
      onTap: () => setState(() {
        if (fromThisPresentation) {
          _selected.remove(occurrence.signature);
        } else {
          _selected[occurrence.signature] = occurrence;
        }
      }),
      onCompare: similar == null
          ? null
          : () => _compare(context.l10n, occurrence, similar),
    );
  }

  Widget _empty(IconData icon, String message) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppTheme.slate400),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slate500, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// ── Selectable slide thumbnail ───────────────────────────────────────────────

class _SlideCard extends StatelessWidget {
  final Slide slide;
  final int slideNumber;
  final int slideCount;
  final double width;
  final String? projectPath;
  final ThemeProfile themeProfile;
  final MarpStyle deckMarpStyle;
  final double slideAspect;
  final DateTime? modified;
  final bool selected;
  final _Occ? otherSource;

  /// Iedere vindplaats van deze dia, ook in andere presentaties.
  final List<_Occ> occurrences;
  final VoidCallback onTap;
  final VoidCallback? onCompare;

  const _SlideCard({
    required this.slide,
    required this.slideNumber,
    required this.slideCount,
    required this.width,
    required this.projectPath,
    required this.themeProfile,
    required this.deckMarpStyle,
    this.slideAspect = kScreenSlideAspect,
    required this.modified,
    required this.selected,
    required this.otherSource,
    required this.occurrences,
    required this.onTap,
    required this.onCompare,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final source = otherSource;
    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Stack(
              children: [
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: selected ? AppTheme.accentFg : AppTheme.slate300,
                      width: selected ? 2.5 : 1,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: AspectRatio(
                      aspectRatio: slideAspect,
                      child: SlidePreviewWidget(
                        slideAspect: slideAspect,
                        slide: slide,
                        slideNumber: slideNumber,
                        slideCount: slideCount,
                        projectPath: projectPath,
                        themeProfile: themeProfile,
                        deckMarpStyle: deckMarpStyle,
                      ),
                    ),
                  ),
                ),
                if (occurrences.length > 1)
                  Positioned(top: 4, left: 4, child: _copiesBadge(l10n)),
                Positioned(
                  top: 4,
                  right: 4,
                  child: AnimatedOpacity(
                    opacity: selected ? 1 : 0.55,
                    duration: const Duration(milliseconds: 120),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: selected ? AppTheme.accentFg : Colors.black38,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Icon(
                        source != null
                            ? Icons.swap_horiz
                            : (selected ? Icons.check : Icons.add),
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (source != null)
            Tooltip(
              message: source.pres.path,
              child: Text(
                '${l10n.d('Bron')}: ${source.pres.fileName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          // Wijzigingsdatum van het bronbestand — het antwoord op "welke van
          // deze look-alikes is de nieuwste" zonder de diff te openen. Kale
          // datum op de kaart; de volledige zin zit in de tooltip.
          if (modified != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Tooltip(
                message:
                    '${l10n.d('Laatst gewijzigd op')} '
                    '${formatModifiedDate(modified)}',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.schedule, size: 10, color: AppTheme.slate400),
                    const SizedBox(width: 3),
                    Text(
                      formatModifiedDate(modified),
                      style: TextStyle(fontSize: 10, color: AppTheme.slate400),
                    ),
                  ],
                ),
              ),
            ),
          if (onCompare != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onCompare,
                icon: const Icon(Icons.difference_outlined, size: 13),
                label: Text(l10n.d('Verschillen')),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.amber700,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 24),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// "In N presentaties" chip listing every deck this exact slide was found in.
  Widget _copiesBadge(AppLocalizations l10n) {
    return PopupMenuButton<void>(
      tooltip: l10n.d('In meerdere presentaties'),
      itemBuilder: (_) => [
        for (final o in occurrences)
          PopupMenuItem<void>(
            enabled: false,
            height: 32,
            child: Tooltip(
              message: o.pres.path,
              child: Text(
                o.label(l10n),
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: AppTheme.accent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.copy_all_outlined, size: 11, color: Colors.white),
            const SizedBox(width: 3),
            Text(
              '${occurrences.length}',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
