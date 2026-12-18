// De instap van de respondent (FORM_INTAKE.md §6.4): een uitnodigings- of
// terugkeerlink plakken, het formulier van de server halen — met de host in
// beeld vóórdat er iets heengaat — en het als gewoon document openen om in
// te vullen.
//
// De link zelf is nooit een sleutel: bij een terugkeerlink eist dit venster
// eerst een verse mailboxcode voordat de inzendingstoestand zichtbaar wordt.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';
import 'package:uuid/uuid.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/error_snackbar.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ociserve_intake.dart';
import '../../services/file_service.dart' show pickDocumentExportDestination;
import '../../services/form/form_intake_context.dart';
import '../../services/form/form_intake_snapshot.dart';
import '../../services/form/form_image_service.dart';
import '../../services/ociserve/ociserve_http.dart';
import '../../services/ociserve/ociserve_intake_respondent.dart';
import '../../utils/atomic_file.dart';
import '../../utils/image_limits.dart';
import 'form_intake_challenge.dart';
import 'form_intake_error.dart';
import 'form_text_helpers.dart' show formFieldTitle;

enum _Step {
  link,
  loading,
  landing,
  challenge,
  history,
  article,
  working,
  confirmWithdraw,
  done,
}

/// Opent de respondentreis. [onOpenPath] opent een opgeslagen bestand in een
/// tabblad, [onOpenText] een onopgeslagen document (het web); [pickDestination]
/// is het opslagvenster, in een test een nepkiezer.
Future<void> showFormIntakeInvitationDialog(
  BuildContext context, {
  required Future<void> Function(String path) onOpenPath,
  required void Function(String text, FormIntakeSession session) onOpenText,
  Future<String?> Function(String title, String fileName)? pickDestination,
  IntakeRespondentClient Function(String baseUrl)? clientFor,
  String? initialLink,
}) => showDialog<void>(
  context: context,
  builder: (_) => FormIntakeInvitationDialog(
    onOpenPath: onOpenPath,
    onOpenText: onOpenText,
    initialLink: initialLink,
    pickDestination: pickDestination,
    clientFor: clientFor ?? (base) => IntakeRespondentClient(baseUrl: base),
  ),
);

class FormIntakeInvitationDialog extends StatefulWidget {
  const FormIntakeInvitationDialog({
    super.key,
    required this.onOpenPath,
    required this.onOpenText,
    this.pickDestination,
    this.initialLink,
    this.standalone = false,
    this.onSnapshotChanged,
    required this.clientFor,
  });

  final Future<void> Function(String path) onOpenPath;
  final void Function(String text, FormIntakeSession session) onOpenText;
  final Future<String?> Function(String title, String fileName)?
  pickDestination;
  final String? initialLink;
  final bool standalone;
  final ValueChanged<IntakeFormSnapshot?>? onSnapshotChanged;
  final IntakeRespondentClient Function(String baseUrl) clientFor;

  @override
  State<FormIntakeInvitationDialog> createState() =>
      _FormIntakeInvitationDialogState();
}

class _FormIntakeInvitationDialogState
    extends State<FormIntakeInvitationDialog> {
  final _link = TextEditingController();
  final _creditName = TextEditingController();
  bool _lookingUpHistory = false;
  IntakeGrant? _historyGrant;
  Timer? _historyExpiry;
  List<IntakeOwnItem> _ownItems = [];
  String? _ownCursor;
  ({String title, String text, Map<FormImageRef, ImageProvider> photos})?
  _openedArticle;

  _Step _step = _Step.link;
  FormIntakeLink? _parsed;
  IntakePublicForm? _form;
  IntakeRespondentSubmission? _submission;
  IntakeGrant? _grant;
  String? _error;
  bool _withdrawing = false;
  bool _withdrawn = false;
  IntakeRespondentClient? _client;

  @override
  void initState() {
    super.initState();
    final initialLink = widget.initialLink;
    if (initialLink == null) return;
    _link.text = initialLink;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openLink();
    });
  }

  @override
  void dispose() {
    _historyExpiry?.cancel();
    _clearArticle();
    _link.dispose();
    _creditName.dispose();
    super.dispose();
  }

  void _clearArticle() {
    for (final photo
        in _openedArticle?.photos.values ?? const <ImageProvider>[]) {
      unawaited(photo.evict());
    }
    _openedArticle = null;
  }

  void _leaveHistory({String? error}) {
    _historyExpiry?.cancel();
    _clearArticle();
    setState(() {
      _historyGrant = null;
      _lookingUpHistory = false;
      _ownItems = [];
      _ownCursor = null;
      _grant = null;
      _submission = null;
      _parsed = FormIntakeLink(
        baseUrl: _parsed!.baseUrl,
        formRef: _parsed!.formRef,
      );
      _error = error;
      _step = _Step.landing;
    });
  }

  String _errorFor(Object error) {
    final l10n = context.l10n;
    if (error is OciServeException) {
      return switch (error.code) {
        'unavailable' || 'network_error' => l10n.d(
          'De server is nu niet bereikbaar. Controleer de link en probeer het later opnieuw.',
        ),
        _ => l10n.d(
          'De link werkte niet. Controleer hem en probeer het opnieuw.',
        ),
      };
    }
    return l10n.d(
      'De link werkte niet. Controleer hem en probeer het opnieuw.',
    );
  }

  Future<void> _openLink() async {
    final parsed = parseIntakeLink(_link.text);
    if (parsed == null || (parsed.formRef == null && parsed.locator == null)) {
      setState(
        () => _error = context.l10n.d(
          'Dat is geen uitnodigings- of terugkeerlink die OciDeck kent. Een link begint met https://.',
        ),
      );
      return;
    }
    setState(() {
      _parsed = parsed;
      _error = null;
      _step = _Step.loading;
    });
    try {
      _client = widget.clientFor(parsed.baseUrl);
      if (parsed.formRef != null) {
        final form = await _client!.publicForm(parsed.formRef!);
        if (!mounted) return;
        setState(() {
          _form = form;
          _step = _Step.landing;
        });
        widget.onSnapshotChanged?.call(form.snapshot);
      } else {
        // Terugkeerlink: eerst een verse code, dan pas de toestand.
        setState(() => _step = _Step.challenge);
      }
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _errorFor(error);
        _step = _Step.link;
      });
    }
  }

  Future<void> _loadHistory(IntakeGrant grant, {String? cursor}) async {
    if (!_lookingUpHistory) return;
    if (cursor == null) {
      _historyExpiry?.cancel();
      _historyGrant = grant;
      _historyExpiry = Timer(grant.expiresIn, _leaveHistory);
    }
    setState(() {
      _step = _Step.working;
      _error = null;
    });
    try {
      final page = await _client!.ownItems(grant, cursor: cursor);
      if (!mounted || !identical(_historyGrant, grant)) return;
      setState(() {
        _ownItems = [if (cursor != null) ..._ownItems, ...page.items];
        _ownCursor = page.next?.isEmpty == true ? null : page.next;
        _step = _Step.history;
      });
    } on Object catch (error) {
      if (!mounted || !identical(_historyGrant, grant)) return;
      _historyFailure(error, returnToList: cursor != null);
    }
  }

  void _historyFailure(Object error, {required bool returnToList}) {
    final message = _errorFor(error);
    if (error is OciServeException && error.statusCode == 401) {
      _leaveHistory(error: message);
      return;
    }
    setState(() {
      _error = message;
      _step = returnToList ? _Step.history : _Step.landing;
    });
  }

  Future<void> _openOwn(IntakeOwnItem item, {required bool change}) async {
    final languageCode = context.l10n.languageCode;
    final history = _historyGrant;
    if (history == null) return;
    setState(() {
      _step = _Step.working;
      _error = null;
    });
    try {
      final previous = await _client!.ownContent(
        history,
        item.id,
        item.revision,
      );
      final read = readFormPackage(previous.package);
      if (read is! FormPackageOpened) {
        throw const FormatException('invalid submission package');
      }
      final source = intakeFormMarkdown(previous.snapshot);
      if (source == null ||
          templateTextIssues(source, read.submission).isNotEmpty) {
        throw const FormatException('invalid submission source');
      }
      if (!mounted || !identical(_historyGrant, history)) return;
      if (change) {
        final grant = await _client!.ownRevisionGrant(
          history,
          item.id,
          item.revision,
        );
        final session = FormIntakeSession(
          context: FormIntakeContext(
            baseUrl: _parsed!.baseUrl,
            formRef: history.formRef!,
            formSha256: previous.formSha,
            locator: grant.locator,
            revision: item.revision,
            lastState: grant.state,
          ),
          publishedMarkdown: source,
          translation: IntakeFormTranslation.of(
            previous.snapshot,
            languageCode,
          ),
          verifiedGrant: grant,
        );
        await session.images.restore(read.images);
        if (!mounted || !identical(_historyGrant, history)) return;
        _historyExpiry?.cancel();
        _openText(read.submission, session);
      } else {
        final photos = await _readPhotos(read);
        if (!mounted || !identical(_historyGrant, history)) return;
        setState(() {
          _openedArticle = (
            title: item.title,
            text: read.submission,
            photos: photos,
          );
          _step = _Step.article;
        });
      }
    } on Object catch (error) {
      if (!mounted || !identical(_historyGrant, history)) return;
      _historyFailure(error, returnToList: true);
    }
  }

  Future<Map<FormImageRef, ImageProvider>> _readPhotos(
    FormPackageOpened article,
  ) async {
    if (article.images.isEmpty) return {};
    final form = FormFill.open(article.submission);
    if (form is! FormFillReady) return {};
    final images = FormSessionImages();
    await images.restore(article.images);
    return {
      for (final field in form.fill.spec.fields)
        for (final image in form.fill.answerOf(field.id).value.images)
          if (images.read(image.path) case final bytes?)
            image: cappedMemoryImage(bytes, maxEdge: 1024),
    };
  }

  List<Widget> _article(AppLocalizations l10n) {
    final article = _openedArticle!;
    return [
      Text(article.title),
      SelectionArea(child: Text(article.text)),
      for (final photo in article.photos.entries) ...[
        Image(image: photo.value, semanticLabel: photo.key.alt, height: 200),
        if (photo.key.credit case final credit?) Text(credit),
      ],
      TextButton(
        onPressed: () => setState(() {
          _clearArticle();
          _step = _Step.history;
        }),
        child: Text(l10n.d('Mijn inzendingen')),
      ),
      TextButton(onPressed: _leaveHistory, child: Text(l10n.d('Uitloggen'))),
    ];
  }

  List<Widget> _history(AppLocalizations l10n) => [
    Semantics(header: true, child: Text(l10n.d('Mijn inzendingen'))),
    if (!widget.standalone && _form != null) Text(_form!.snapshot.title),
    if (_parsed case final parsed?)
      Text(
        l10n.d('Bestemming: {server}').replaceAll('{server}', parsed.baseUrl),
      ),
    if (_ownItems.isEmpty) Text(l10n.d('Je hebt nog geen inzendingen.')),
    for (final item in _ownItems)
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title),
              Text(
                l10n
                    .d('Ontvangen {datum}')
                    .replaceAll(
                      '{datum}',
                      MaterialLocalizations.of(
                        context,
                      ).formatShortDate(item.submittedAt.toLocal()),
                    ),
              ),
              Text(switch (item.status) {
                IntakeEditorialStatus.submitted => l10n.d('Ingediend'),
                IntakeEditorialStatus.approved => l10n.d('Goedgekeurd'),
                IntakeEditorialStatus.published => l10n.d('Gepubliceerd'),
                IntakeEditorialStatus.rejected => l10n.d('Geweigerd'),
              }),
              if (item.reason case final reason?) SelectableText(reason),
              if (Uri.tryParse(item.publicUrl ?? '') case final Uri uri
                  when uri.scheme == 'https' &&
                      uri.host.isNotEmpty &&
                      uri.userInfo.isEmpty)
                TextButton(
                  onPressed: () async {
                    if (!await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        ) &&
                        mounted) {
                      setState(
                        () => _error = l10n.d(
                          'De artikellink kon niet worden geopend.',
                        ),
                      );
                    }
                  },
                  child: Text(uri.toString()),
                ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: () => _openOwn(item, change: false),
                    child: Text(l10n.d('Bekijken')),
                  ),
                  if (item.status != IntakeEditorialStatus.published)
                    TextButton(
                      onPressed: () => _openOwn(item, change: true),
                      child: Text(l10n.d('Wijziging indienen')),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    if (_ownCursor case final cursor?)
      TextButton(
        onPressed: () => _loadHistory(_historyGrant!, cursor: cursor),
        child: Text(l10n.d('Meer laden')),
      ),
    if (_form?.accepting == true)
      FilledButton(
        onPressed: _leaveHistory,
        child: Text(l10n.d('Nieuwe inzending')),
      ),
    TextButton(onPressed: _leaveHistory, child: Text(l10n.d('Uitloggen'))),
  ];

  Future<void> _onGrant(IntakeGrant grant) async {
    if (_withdrawing) {
      // De verse code is geen bevestiging van onomkeerbaarheid: eerst
      // expliciet waarschuwen, pas daarna intrekken (§6.6).
      setState(() {
        _grant = grant;
        _step = _Step.confirmWithdraw;
      });
      return;
    }
    setState(() {
      _grant = grant;
      _step = _Step.working;
    });
    try {
      final fetched = await _client!.submission(grant: grant);
      final formRef = grant.formRef;
      IntakePublicForm? form;
      if (formRef != null) form = await _client!.publicForm(formRef);
      if (!mounted) return;
      setState(() {
        _submission = fetched?.value;
        _form = form;
        _parsed = FormIntakeLink(
          baseUrl: _parsed!.baseUrl,
          formRef: formRef,
          locator: _parsed!.locator,
        );
        _step = _Step.landing;
      });
      widget.onSnapshotChanged?.call(form?.snapshot);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _errorFor(error);
        _step = _Step.link;
      });
    }
  }

  Future<void> _withdraw() async {
    try {
      await _client!.withdraw(
        grant: _grant!,
        idempotencyKey: const Uuid().v4(),
      );
      if (!mounted) return;
      setState(() {
        _withdrawn = true;
        _step = _Step.done;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _errorFor(error);
        _step = _Step.landing;
      });
    }
  }

  /// Het formulier als invulbaar document openen: de template-markdown uit
  /// de snapshot wordt een gewoon `.md`, met de intake-context ernaast.
  Future<void> _fill({IntakeGrant? startGrant}) async {
    final form = _form;
    if (form == null) return;
    // A return link supplies status, not the snapshot bound to its revision.
    final isInvitation = _parsed!.locator == null;
    final formSha = isInvitation ? form.snapshotSha256 : null;
    final template = _fillableForm(
      form,
      requiresHash: (kIsWeb || widget.standalone) && isInvitation,
    );
    if (template == null) {
      setState(() => _error = _invalidForm(context.l10n));
      return;
    }
    final markdown = template.markdown;
    final intake = FormIntakeContext(
      baseUrl: _parsed!.baseUrl,
      formRef: _parsed!.formRef ?? _grant?.formRef ?? '',
      formSha256: formSha,
      locator: startGrant?.locator ?? _parsed!.locator ?? _grant?.locator,
      revision: _submission?.revision,
      lastState: startGrant == null
          ? _submission?.state
          : IntakeSubmissionState.draft,
    );

    // Desktop: het bestand eerst opslaan, dan openen — de sidecar staat er
    // meteen naast. Het web kent geen paden: het sessiegeheugen draagt de
    // context tot de eerste bewuste opslag.
    final pick = widget.pickDestination;
    if (!kIsWeb && !widget.standalone) {
      final destination =
          pick ??
          (title, fileName) => pickDocumentExportDestination(
            dialogTitle: title,
            fileName: fileName,
          );
      final path = await destination(
        context.l10n.d('Bewaar het formulier om in te vullen'),
        'inzending.md',
      );
      if (path == null || !mounted) return;
      await writeStringAtomic(File(path), markdown);
      await writeIntakeContext(path, intake);
      if (!mounted) return;
      Navigator.of(context).pop();
      await widget.onOpenPath(path);
      return;
    }
    var answer = _submission == null ? intakeAnswerCopy(markdown) : markdown;
    final creditField = template.creditField;
    if (startGrant != null && creditField != null) {
      final named = _withCreditName(answer, creditField, _creditName.text);
      if (named == null) {
        setState(() => _error = _invalidForm(context.l10n));
        return;
      }
      answer = named;
    }
    _openText(
      answer,
      FormIntakeSession(
        context: intake,
        publishedMarkdown: markdown,
        translation: IntakeFormTranslation.of(
          form.snapshot,
          context.l10n.languageCode,
        ),
        verifiedGrant: startGrant,
      ),
    );
  }

  void _openText(String text, FormIntakeSession session) {
    if (!widget.standalone) Navigator.of(context).pop();
    widget.onOpenText(text, session);
  }

  ({String markdown, FormSpec spec, FormFieldSpec? creditField})? _fillableForm(
    IntakePublicForm form, {
    required bool requiresHash,
  }) {
    if (requiresHash && form.snapshotSha256 == null) return null;
    final markdown = intakeFormMarkdown(form.snapshot);
    if (markdown == null) return null;
    final parsed = parseForm(markdown);
    if (parsed is! ParsedForm || !parsed.canFill) return null;
    final credit = parsed.spec.fieldById('auteur');
    return (
      markdown: markdown,
      spec: parsed.spec,
      creditField:
          form.editorial && credit?.type == 'text' && credit?.required == true
          ? credit
          : null,
    );
  }

  String? _withCreditName(String markdown, FormFieldSpec field, String value) {
    final opened = FormFill.open(markdown);
    if (opened is! FormFillReady) return null;
    final edit = opened.fill.setAnswer(
      field.id,
      FormAnswerValue(text: value.trim()),
    );
    if (edit is! FormFillChanged ||
        formIssuesBlock(edit.fill.problemsOf(field.id))) {
      return null;
    }
    return edit.fill.text;
  }

  String _invalidForm(AppLocalizations l10n) =>
      l10n.d('Deze publicatie bevat geen formulier dat OciDeck kan invullen.');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final snapshot = _form?.snapshot;
    final title = widget.standalone
        ? IntakeFormTranslation.displayTitle(snapshot, l10n.languageCode) ??
              l10n.d('Formulier')
        : l10n.d('Formulieruitnodiging');
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: widget.standalone
                ? theme.textTheme.headlineSmall
                : theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 16),
        ..._body(l10n, theme),
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          CopyableIntakeError(message: error),
        ],
        if (!widget.standalone) ...[
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.d('Sluiten')),
            ),
          ),
        ],
      ],
    );
    if (widget.standalone) {
      return Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: content,
          ),
        ),
      );
    }
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(child: content),
        ),
      ),
    );
  }

  List<Widget> _body(AppLocalizations l10n, ThemeData theme) => switch (_step) {
    _Step.link when widget.standalone => [
      FilledButton(
        onPressed: _openLink,
        child: Text(l10n.d('Opnieuw proberen')),
      ),
    ],
    _Step.link => [
      Text(
        l10n.d(
          'Plak de uitnodigings- of terugkeerlink die je kreeg. De link zelf is geen sleutel — voor je inzending is altijd een nieuwe code nodig.',
        ),
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _link,
        autocorrect: false,
        enableSuggestions: false,
        autofillHints: const [],
        onSubmitted: (_) => _openLink(),
        decoration: InputDecoration(
          labelText: l10n.d('Uitnodigings- of terugkeerlink'),
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(onPressed: _openLink, child: Text(l10n.d('Link openen'))),
    ],
    _Step.loading || _Step.working => [const LinearProgressIndicator()],
    _Step.challenge => [
      if (_lookingUpHistory)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            l10n.d(
              'Bevestig je e-mailadres om je eerdere inzendingen te bekijken.',
            ),
          ),
        )
      else if (_parsed?.locator != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            l10n
                .d(
                  'Deze link wijst naar jouw inzending op {server}. Om hem te openen is een nieuwe code nodig — de link alleen is nooit genoeg.',
                )
                .replaceAll('{server}', _parsed!.baseUrl),
          ),
        ),
      IntakeChallengeFlow(
        client: _client!,
        purpose: _lookingUpHistory
            ? IntakePurpose.history
            : _withdrawing
            ? IntakePurpose.withdraw
            : IntakePurpose.resume,
        formRef: _lookingUpHistory ? _parsed!.formRef : null,
        locator: _lookingUpHistory ? null : _parsed!.locator,
        onGrant: _lookingUpHistory ? _loadHistory : _onGrant,
      ),
      if (_lookingUpHistory)
        TextButton(
          onPressed: () => setState(() {
            _lookingUpHistory = false;
            _error = null;
            _step = _Step.landing;
          }),
          child: Text(l10n.d('Terug')),
        ),
    ],
    _Step.landing => _landing(l10n, theme),
    _Step.history => _history(l10n),
    _Step.article => _article(l10n),
    _Step.confirmWithdraw => [
      Text(
        l10n.d(
          'Intrekken haalt je inzending weg bij de organisator en kan niet ongedaan worden gemaakt. Wil je doorgaan?',
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () {
          setState(() => _step = _Step.working);
          _withdraw();
        },
        style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error),
        child: Text(l10n.d('Inzending intrekken')),
      ),
    ],
    _Step.done => [
      Text(
        _withdrawn ? l10n.d('Je inzending is ingetrokken.') : l10n.d('Klaar.'),
      ),
    ],
  };

  List<Widget> _formInformation(
    IntakePublicForm form,
    IntakeFormTranslation? translation,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final snapshot = form.snapshot;
    final purposes = translation?.purposes ?? snapshot.purposes;
    final privacyText = translation?.privacyText ?? snapshot.privacyText;
    return [
      if (!widget.standalone)
        Text(
          translation?.title ?? snapshot.title,
          style: theme.textTheme.titleSmall,
        ),
      if (purposes.isNotEmpty)
        Text(
          l10n.d('Doel: {doelen}').replaceAll('{doelen}', purposes.join(' · ')),
        ),
      if (privacyText.isNotEmpty)
        Text(privacyText, style: theme.textTheme.bodySmall),
      Text(
        l10n
            .d('Bewaren: {dagen} dagen na indienen.')
            .replaceAll('{dagen}', '${snapshot.retentionSubmittedDays}'),
        style: theme.textTheme.bodySmall,
      ),
      if (!form.accepting)
        CopyableMessage(
          l10n.d('Dit formulier neemt nu geen nieuwe inzendingen aan.'),
          style: TextStyle(color: theme.colorScheme.error),
        ),
    ];
  }

  List<Widget> _landing(AppLocalizations l10n, ThemeData theme) {
    final form = _form;
    final submission = _submission;
    final verifyBeforeFilling =
        (widget.standalone || (kIsWeb && form?.editorial == true)) &&
        _parsed?.locator == null;
    final template = verifyBeforeFilling && form != null
        ? _fillableForm(form, requiresHash: true)
        : null;
    final translation = form == null
        ? null
        : IntakeFormTranslation.of(form.snapshot, l10n.languageCode);
    final editorialReturn =
        kIsWeb &&
        form?.editorial == true &&
        submission != null &&
        submission.state != IntakeSubmissionState.draft;
    return [
      Text(
        l10n
            .d('Deze link wijst naar {server}.')
            .replaceAll('{server}', _parsed!.baseUrl),
        style: theme.textTheme.bodyMedium,
      ),
      const SizedBox(height: 8),
      if (form != null)
        ..._formInformation(form, translation, l10n, theme)
      else if (submission != null)
        // Het contract laat `form_ref` in een grant optioneel: zonder hem is
        // er niets om in te vullen — intrekken kan dan nog wel.
        CopyableMessage(
          l10n.d(
            'De server gaf niet aan welk formulier bij deze inzending hoort — invullen is hier niet mogelijk.',
          ),
          style: TextStyle(color: theme.colorScheme.error),
        ),
      if (submission != null) ...[
        const SizedBox(height: 8),
        Text(switch (submission.state) {
          IntakeSubmissionState.draft =>
            l10n
                .d('Je hebt hier een ontwerp staan (revisie {n}).')
                .replaceAll('{n}', '${submission.revision}'),
          IntakeSubmissionState.submitted =>
            l10n
                .d('Je inzending is binnen (revisie {n}).')
                .replaceAll('{n}', '${submission.revision}'),
          IntakeSubmissionState.correctionOpen =>
            l10n
                .d(
                  'De organisator vroeg een correctie: jouw wijziging wordt revisie {n}.',
                )
                .replaceAll('{n}', '${submission.revision + 1}'),
          IntakeSubmissionState.withdrawn => l10n.d(
            'Deze inzending is ingetrokken.',
          ),
        }),
      ],
      const SizedBox(height: 16),
      if (verifyBeforeFilling && form != null && form.accepting) ...[
        if (template != null)
          IntakeChallengeFlow(
            client: _client!,
            purpose: IntakePurpose.start,
            formRef: form.formRef,
            creditName: switch (template.creditField) {
              final field? => (
                controller: _creditName,
                maxChars: field.intRule('max-chars'),
                valid: (value) =>
                    _withCreditName(template.markdown, field, value) != null,
              ),
              null => null,
            },
            onGrant: (grant) => _fill(startGrant: grant),
          )
        else
          CopyableIntakeError(message: _invalidForm(l10n)),
        const SizedBox(height: 12),
      ],
      if (widget.standalone &&
          template != null &&
          template.spec.fields.isNotEmpty)
        ExpansionTile(
          title: Text(l10n.d('Bekijk wat je kunt insturen')),
          children: [
            for (final field in template.spec.fields)
              ListTile(
                dense: true,
                title: Text(
                  formFieldTitle(
                    translation?.fieldLabel(field.id) ??
                        template.markdown.substring(
                          field.label.start,
                          field.label.end,
                        ),
                    field.id,
                  ),
                ),
              ),
          ],
        ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (form != null &&
              !verifyBeforeFilling &&
              !editorialReturn &&
              (form.accepting ||
                  submission?.state == IntakeSubmissionState.correctionOpen) &&
              (submission == null ||
                  submission.state != IntakeSubmissionState.withdrawn))
            FilledButton(
              onPressed: _fill,
              child: Text(l10n.d('Formulier invullen')),
            ),
          if (kIsWeb && form?.editorial == true && _parsed?.formRef != null)
            OutlinedButton(
              onPressed: () => setState(() {
                _lookingUpHistory = true;
                _error = null;
                _step = _Step.challenge;
              }),
              child: Text(l10n.d('Eerder iets ingestuurd?')),
            ),
          if (submission != null &&
              submission.allowedActions.contains(IntakeAllowedAction.withdraw))
            OutlinedButton(
              onPressed: () => setState(() {
                _withdrawing = true;
                _step = _Step.challenge;
              }),
              child: Text(l10n.d('Inzending intrekken…')),
            ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        l10n.d(
          'Je vult in op je eigen apparaat; er wordt pas iets verstuurd als je dat zelf bevestigt.',
        ),
        style: theme.textTheme.bodySmall,
      ),
    ];
  }
}
