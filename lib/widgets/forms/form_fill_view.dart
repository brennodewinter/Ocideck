// De invulpagina van een formulier (FORM_INTAKE.md §8): de titel, wat de auteur
// erbij schreef, de notice, en elk veld met zijn eigen controle — als één
// scrollende pagina, zonder editor-chrome.
//
// De pagina houdt de [FormFill] bij en schrijft elke wijziging als een nieuwe
// brontekst terug via [onChanged]; het document blijft zo de waarheid en de
// ongedaan-maken-geschiedenis van het tabblad werkt gewoon mee. Er wordt *nooit*
// door de rijke-tekstlaag geschreven: die herschrijft de lege regels om een blok
// en zou de sjabloontekst van het formulier veranderen (FILE_FORMAT §14.14). Alleen
// de bytes van een antwoordzone veranderen.

import 'package:material_ui/material_ui.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';

import '../../utils/error_snackbar.dart';
import '../../theme/app_theme.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/form_issue_localization.dart';
import '../../services/form/form_image_service.dart'
    show FormImageBatch, FormImageRefusal;
import '../../services/form/form_intake_snapshot.dart';
import '../../services/form/form_submission_export.dart'
    show FormSubmissionBuilt;
import '../../models/settings.dart' show ThemeProfile;
import '../markdown_editor/markdown_editor_theme.dart' show DocumentStyleScope;
import '../reader/document_markdown_view.dart';
import 'form_export_bar.dart';
import 'form_export_support.dart';
import 'form_field_card.dart';
import 'form_image_support.dart';
import 'form_text_helpers.dart';

class FormFillView extends StatefulWidget {
  const FormFillView({
    super.key,
    required this.body,
    required this.onChanged,
    this.onShowSource,
    this.images,
    this.export,
    this.onSubmitted,
    this.translation,
  });

  /// De tekst van het document (zonder front matter).
  final String body;
  final IntakeFormTranslation? translation;

  /// De nieuwe tekst na een antwoord, met het veld dat veranderde. De aanroeper
  /// schrijft hem in het document.
  final void Function(String body, String fieldId) onChanged;

  /// Naar de bron, voor een formulier dat niet ingevuld kan worden.
  final VoidCallback? onShowSource;

  /// Wat nodig is om met foto's te werken (kiezen, zuiveren, meten); `null` als dat
  /// niet kan, bijvoorbeeld omdat het document nog nergens is opgeslagen.
  final FormImageSupport? images;

  /// Wat nodig is om de inzending als pakket op te slaan; `null` laat de knop weg.
  final FormExportSupport? export;

  /// Als dit is ingesteld, toont de pagina alleen de inzendactie en geeft ze
  /// het verzonden pakket na bevestiging door aan de zelfstandige invulpagina.
  final ValueChanged<FormSubmissionBuilt>? onSubmitted;

  @override
  State<FormFillView> createState() => _FormFillViewState();
}

class _FormFillViewState extends State<FormFillView> {
  FormFill? _fill;
  FormProblem? _unavailable;

  /// De tekst waarvan de huidige [_fill] is gemaakt, om te zien of een nieuwe
  /// `body` van buitenaf komt (ongedaan maken) of de echo is van een eigen antwoord.
  String _loaded = '';

  final Set<String> _touched = {};

  /// De foto's waaruit bij het toevoegen een positie is gehaald; de pagina zegt dat.
  final Set<String> _scrubbed = {};

  /// De paden die al zijn opgevraagd bij het meten, zodat een pad dat niet te
  /// meten valt niet bij elke wijziging opnieuw wordt geprobeerd.
  final Set<String> _probed = {};
  final Map<String, GlobalKey> _keys = {};
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load(widget.body);
    _rememberPublished();
    _probeMissing();
  }

  @override
  void didUpdateWidget(FormFillView old) {
    super.didUpdateWidget(old);
    if (widget.body != _loaded) {
      _load(widget.body);
      _probeMissing();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _load(String body) {
    _loaded = body;
    switch (FormFill.open(body, imageFacts: _fill?.imageFacts ?? const {})) {
      case FormFillReady(:final fill):
        _fill = fill;
        _unavailable = null;
        if (body != fill.text) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || widget.body != body || _fill != fill) return;
            final field = fill.spec.fields.firstWhere(
              (f) => f.type == 'computed',
            );
            widget.onChanged(fill.text, field.id);
          });
        }
      case FormFillUnavailable(:final problem):
        _fill = null;
        _unavailable = problem;
    }
  }

  /// Een formulier waar nog niets in staat is het formulier zoals de organisator het
  /// publiceerde; zodra er een antwoord in staat is dat niet meer te zien. Het pakket
  /// heeft het gepubliceerde formulier nodig, dus dit is het moment om het te
  /// onthouden: het eerste van de sessie waarop de pagina opent.
  void _rememberPublished() {
    final support = widget.export;
    final fill = _fill;
    if (support == null || fill == null) return;
    if (fill.spec.fields.every(
      (f) => f.type == 'computed' || fill.answerOf(f.id).isEmpty,
    )) {
      support.remember(fill.spec, support.frontMatter + widget.body);
    }
  }

  /// Er staat nog iets open als de invuller opslaan kiest: elk open veld toont zijn
  /// fout en de pagina gaat naar de lijst bovenaan.
  void _showOpen() {
    final fill = _fill;
    if (fill == null) return;
    setState(() => _touched.addAll(fill.openFieldIds));
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    }
  }

  /// Meet de foto's in het document waarvan nog niets bekend is. Het meten is
  /// asynchroon (het leest bestanden); het resultaat komt als feiten in de sessie,
  /// waarna alleen de beeldvelden opnieuw worden beoordeeld.
  void _probeMissing() {
    final support = widget.images;
    final fill = _fill;
    if (support == null || fill == null) return;
    final missing = <String>{
      for (final field in fill.spec.fields)
        if (field.type == 'image')
          for (final image in fill.answerOf(field.id).images)
            if (!fill.imageFacts.containsKey(image.path) &&
                _probed.add(image.path))
              image.path,
    };
    if (missing.isEmpty) return;
    () async {
      final facts = await support.probe(missing);
      if (!mounted || _fill == null) return;
      setState(() {
        _fill = _fill!.withImageFacts({..._fill!.imageFacts, ...facts});
      });
    }();
  }

  /// Wat het veld [fieldId] kan toevoegen: de kiezer, losse bytes (klembord,
  /// tekening, stijllogo) en de bronnen die bij het veld horen — of `null`
  /// als het document geen afbeeldingsondersteuning heeft.
  FormImageAdders? _addersFor(String fieldId) {
    final support = widget.images;
    if (support == null) return null;
    final read = support.addReaders;
    return (
      pick: () =>
          _intakeImages(fieldId, () => support.add(fieldId, _taken(fieldId))),
      read: read == null
          ? null
          : (readers) => _intakeImages(
              fieldId,
              () => read(fieldId, _taken(fieldId), readers),
            ),
      presets: support.presets[fieldId] ?? const [],
    );
  }

  Set<String> _taken(String fieldId) => {
    for (final image
        in _fill?.answerOf(fieldId).images ?? const <FormImageRef>[])
      image.path,
  };

  /// Verwerkt één toevoeging: de bron kiezen is van de aanroeper, het zuiveren
  /// en bewaren deelt elke weg. Geeft de antwoordregels van de gelukte foto's
  /// terug; wat de controle niet door kwam wordt gemeld.
  Future<List<FormImageRef>> _intakeImages(
    String fieldId,
    Future<FormImageBatch?> Function() run,
  ) async {
    if (_fill == null || widget.images == null) return const [];
    final batch = await run();
    if (batch == null || !mounted) return const [];
    setState(() {
      _fill = _fill!.withImageFacts({..._fill!.imageFacts, ...batch.facts});
      _scrubbed.addAll(batch.scrubbedPaths);
    });
    if (batch.refused.isNotEmpty) _tellRefused(batch.refused);
    return batch.refs;
  }

  void _tellRefused(List<FormImageRefusal> refused) {
    final l10n = context.l10n;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: CopyableMessage(
          l10n.d(
            'Deze foto kon niet worden toegevoegd. Kies een JPEG-, PNG-, WebP- of HEIC-bestand van een foto.',
          ),
        ),
      ),
    );
  }

  FormFillStep _commit(String fieldId, FormAnswerValue value) {
    final step = _fill!.setAnswer(fieldId, value);
    if (step is FormFillChanged) {
      setState(() {
        _fill = step.fill;
        _loaded = step.fill.text;
        _touched.add(fieldId);
      });
      widget.onChanged(step.fill.text, fieldId);
    } else {
      setState(() => _touched.add(fieldId));
    }
    return step;
  }

  GlobalKey _keyOf(String fieldId) =>
      _keys.putIfAbsent(fieldId, () => GlobalKey());

  void _jumpTo(String fieldId) {
    setState(() => _touched.add(fieldId));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _keys[fieldId]?.currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.1,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    });
  }

  Widget _markdown(BuildContext context, String markdown) =>
      DocumentMarkdownView(
        markdown,
        maxTextWidth: null,
        themeProfile: DocumentStyleScope.maybeOf(context),
        chartTheme: DocumentStyleScope.maybeOf(context),
      );

  @override
  Widget build(BuildContext context) {
    final fill = _fill;
    if (fill == null) {
      return _Unavailable(
        problem: _unavailable!,
        onShowSource: widget.onShowSource,
      );
    }
    final base = Theme.of(context);
    final scheme = _pageScheme(base, DocumentStyleScope.maybeOf(context));
    final theme = base.copyWith(
      colorScheme: scheme,
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
    );
    // De pagina is papier in de kleur van de documentstijl: dezelfde als de
    // weergave van de Markdown erin, anders lag elk label als een lichter
    // vlak op zijn kaart.
    return Theme(
      data: theme,
      child: ColoredBox(
        color: scheme.surface,
        child: _page(context, fill, theme),
      ),
    );
  }

  Widget _page(BuildContext context, FormFill fill, ThemeData theme) {
    return Scrollbar(
      controller: _scroll,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    widget.translation?.formTitle ?? fill.title,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 12),
                _Summary(
                  fill: fill,
                  onJump: _jumpTo,
                  translation: widget.translation,
                ),
                const SizedBox(height: 8),
                for (final item in fill.items) _item(context, fill, item),
                if (widget.export case final support?)
                  FormExportBar(
                    fill: fill,
                    support: support,
                    onBlocked: _showOpen,
                    onSubmitted: widget.onSubmitted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, FormFill fill, FormItem item) {
    switch (item) {
      case FormTextItem(:final markdown):
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _markdown(context, markdown),
        );
      case FormNoticeItem(:final markdown):
        return _NoticeCard(child: _markdown(context, markdown));
      case FormHeadingItem():
        return _SectionHeading(heading: item, open: fill.openIn(item));
      case FormFieldItem(:final fieldId):
        return FormFieldCard(
          key: _keyOf(fieldId),
          fill: fill,
          fieldId: fieldId,
          labelOverride: widget.translation?.fieldLabel(fieldId),
          tableColumns: widget.translation?.tableColumns(fieldId),
          showRequired: _touched.contains(fieldId),
          onCommit: _commit,
          onAddImages: _addersFor(fieldId),
          scrubbed: _scrubbed,
          preview: widget.images?.preview,
        );
    }
  }
}

/// Bovenaan: hoeveel er nog openstaat, elk met een sprong naar het veld.
class _Summary extends StatelessWidget {
  const _Summary({required this.fill, required this.onJump, this.translation});

  final FormFill fill;
  final ValueChanged<String> onJump;
  final IntakeFormTranslation? translation;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    if (fill.openCount == 0) {
      return Row(
        children: [
          Icon(Icons.check_circle_outline, size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.d('Alles is ingevuld.'))),
        ],
      );
    }
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            scheme.onSurface.withValues(alpha: 0.06),
            scheme.surface,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n
                  .d('Nog {n} te doen voordat je kunt versturen:')
                  .replaceAll('{n}', '${fill.openCount}'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Wrap(
              spacing: 4,
              children: [
                for (final id in fill.openFieldIds)
                  TextButton(
                    onPressed: () => onJump(id),
                    child: Text(
                      formFieldTitle(
                        translation?.fieldLabel(id) ??
                            fill.text
                                .substring(
                                  fill.fieldOf(id).label.start,
                                  fill.fieldOf(id).label.end,
                                )
                                .trim(),
                        id,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.heading, required this.open});

  final FormHeadingItem heading;
  final int open;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final style = switch (heading.level) {
      1 => theme.textTheme.headlineSmall,
      2 => theme.textTheme.titleLarge,
      _ => theme.textTheme.titleMedium,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(heading.title, style: style),
            ),
          ),
          if (heading.fieldIds.isNotEmpty)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  open == 0
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  open == 0
                      ? l10n.d('klaar')
                      : l10n.d('{n} open').replaceAll('{n}', '$open'),
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          scheme.onSurface.withValues(alpha: 0.05),
          scheme.surface,
        ),
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Wat er staat als het document geen formulier is dat ingevuld kan worden: een
/// kapot formulier (de auteur moet het herstellen) of een van een nieuwere versie.
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.problem, required this.onShowSource});

  final FormProblem problem;
  final VoidCallback? onShowSource;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.d('Dit formulier kan niet worden ingevuld.'),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              CopyableMessage(formIssueMessage(l10n, problem)),
              if (onShowSource != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onShowSource,
                  child: Text(l10n.d('Naar de bron')),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// De kleuren van de pagina: die van het thema, of — met een documentstijl — het
/// papier en de tekstkleur van die stijl, zoals `DocumentMarkdownView` ze zet.
/// Een lichte stijl in een donkere app moet leesbaar blijven, dus niet alleen het
/// papier maar ook de inkt volgt de stijl.
ColorScheme _pageScheme(ThemeData base, ThemeProfile? profile) {
  final scheme = base.colorScheme;
  if (profile == null) return scheme;
  final paper = AppTheme.parseHexColor(
    profile.slideBackgroundColor,
    fallback: scheme.surface,
  );
  final ink = AppTheme.parseHexColor(
    profile.textColor,
    fallback: scheme.onSurface,
  );
  final accent = AppTheme.parseHexColor(
    profile.accentColor,
    fallback: scheme.primary,
  );
  return scheme.copyWith(
    brightness: ThemeData.estimateBrightnessForColor(paper),
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: ink.withValues(alpha: 0.72),
    outlineVariant: ink.withValues(alpha: 0.22),
    primary: accent,
  );
}
