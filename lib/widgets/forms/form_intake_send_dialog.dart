// De verzendweg van de respondent (FORM_INTAKE.md §6.4): mailbox verifiëren
// als dat nog nodig is → bevestigen → pakket en instemming naar OciServe.
// Alles blijft een expliciete keuze: er wordt nooit automatisch verstuurd, en
// "opslaan als bestand" blijft ernaast gewoon bestaan — bij elke fout staat
// die uitweg er weer.
//
// De verificatie blijft in sessiegeheugen. Alleen de bijgewerkte intake-context
// met locator, revisie en toestand kan na het versturen worden opgeslagen.
library;

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../utils/error_snackbar.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ociserve_intake.dart';
import '../../services/form/form_intake_context.dart';
import '../../services/ociserve/ociserve_http.dart';
import '../../services/ociserve/ociserve_intake_respondent.dart';
import 'form_intake_challenge.dart';
import 'form_intake_error.dart';

enum _Step {
  loading,
  intro,
  challenge,
  confirm,
  confirmWithdraw,
  working,
  done,
}

/// Opent de verzendweg voor [package] naar de intake-context [intakeContext].
/// Geeft de bijgewerkte context terug (locator, revisie, laatste toestand) als
/// er iets verstuurd of opgehaald is, anders `null`.
///
/// [clientFor] is de naad voor de test: hij maakt de transportclient bij de
/// basis-URL uit de context — nooit bij de OciServe-instelling van dit
/// apparaat.
/// [onSubmitted] laat de openbare invulpagina na het sluiten van dit venster
/// het gecontroleerde ontvangstbewijs tonen.
Future<FormIntakeContext?> showFormIntakeSendDialog(
  BuildContext context, {
  required FormIntakeContext intakeContext,
  required List<int> package,
  IntakeGrant? verifiedGrant,
  ValueChanged<IntakeSubmitReceipt>? onSubmitted,
  IntakeRespondentClient Function(String baseUrl)? clientFor,
}) => showDialog<FormIntakeContext>(
  context: context,
  barrierDismissible: onSubmitted == null,
  builder: (_) => FormIntakeSendDialog(
    intakeContext: intakeContext,
    package: package,
    verifiedGrant: verifiedGrant,
    onSubmitted: onSubmitted,
    clientFor:
        clientFor ?? (baseUrl) => IntakeRespondentClient(baseUrl: baseUrl),
  ),
);

class FormIntakeSendDialog extends StatefulWidget {
  const FormIntakeSendDialog({
    super.key,
    required this.intakeContext,
    required this.package,
    this.verifiedGrant,
    this.onSubmitted,
    required this.clientFor,
  });

  final FormIntakeContext intakeContext;
  final IntakeGrant? verifiedGrant;
  final ValueChanged<IntakeSubmitReceipt>? onSubmitted;

  /// Het gebouwde inzendpakket — dezelfde bytes als "opslaan als zip".
  final List<int> package;

  final IntakeRespondentClient Function(String baseUrl) clientFor;

  @override
  State<FormIntakeSendDialog> createState() => _FormIntakeSendDialogState();
}

class _FormIntakeSendDialogState extends State<FormIntakeSendDialog> {
  _Step _step = _Step.loading;
  IntakePublicForm? _form;
  IntakeGrant? _grant;
  IntakeRespondentSubmission? _submission;
  IntakeSubmitReceipt? _receipt;
  String? _stagedLocator;
  late final String _submitKey = const Uuid().v4();
  late final String _packageSha256 = sha256.convert(widget.package).toString();
  String? _error;
  String? _notice;

  /// Of de lopende challenge voor intrekken is; bepaalt waar [onGrant]
  /// naartoe gaat.
  bool _withdrawing = false;
  late final IntakeRespondentClient _client = widget.clientFor(
    widget.intakeContext.baseUrl,
  );

  FormIntakeContext get _context => widget.intakeContext;
  bool get _standalone => widget.onSubmitted != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final form = await _client.publicForm(_context.formRef);
      if (!mounted) return;
      final grant = widget.verifiedGrant;
      if (form.accepting && grant?.purpose == IntakePurpose.start) {
        _form = form;
        await _onGrant(grant!);
        return;
      }
      setState(() {
        _form = form;
        _step = _Step.intro;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _errorFor(error);
        _step = _Step.intro;
      });
    }
  }

  /// Welke challenge-purpose de verzendweg vraagt (§6.4): een nieuwe
  /// inzending start, een open correctieronde corrigeert, al het andere is
  /// hervatten.
  IntakePurpose get _purpose =>
      switch ((_context.locator, _context.lastState)) {
        (null, _) => IntakePurpose.start,
        (_, IntakeSubmissionState.correctionOpen) => IntakePurpose.correct,
        _ => IntakePurpose.resume,
      };

  void _startChallenge({required bool withdraw, String? error}) => setState(() {
    _withdrawing = withdraw;
    _step = _Step.challenge;
    _notice = null;
    _error = error;
  });

  bool _needsDraftVerification(Object error, IntakeGrant grant) =>
      _context.locator == grant.locator &&
      _context.lastState == IntakeSubmissionState.draft &&
      error is OciServeException &&
      error.code == 'unauthorized';

  void _verifyDraftAgain() => _startChallenge(
    withdraw: false,
    error: context.l10n.d(
      'Je verificatie is verlopen. Vraag een nieuwe code aan om je ingevulde formulier te versturen.',
    ),
  );

  Future<void> _onGrant(IntakeGrant grant) async {
    if (_withdrawing) {
      setState(() {
        _grant = grant;
        _step = _Step.confirmWithdraw;
      });
      return;
    }
    setState(() {
      _grant = grant;
      _step = _Step.working;
      _notice = null;
      _error = null;
    });
    try {
      final fetched = await _client.submission(grant: grant);
      final submission = fetched?.value;
      if (!mounted) return;
      if (submission == null ||
          submission.state == IntakeSubmissionState.withdrawn ||
          !submission.allowedActions.contains(IntakeAllowedAction.submit)) {
        setState(() {
          _submission = submission;
          _error = _standalone
              ? context.l10n.d('Deze inzending kan nu niet worden verstuurd.')
              : context.l10n.d(
                  'Deze inzending kan nu niet worden verstuurd — hij is gesloten, ingetrokken of er loopt geen correctieronde. Je werk staat veilig in dit bestand; sla het op als zip om het mee te sturen.',
                );
          _step = _Step.intro;
        });
        return;
      }
      setState(() {
        _submission = submission;
        _step = _Step.confirm;
      });
    } on Object catch (error) {
      if (!mounted) return;
      if (_needsDraftVerification(error, grant)) {
        _verifyDraftAgain();
        return;
      }
      setState(() {
        _error = _errorFor(error);
        _step = _Step.intro;
      });
    }
  }

  Future<void> _submit() async {
    final grant = _grant;
    if (grant == null || _step == _Step.working) return;
    setState(() {
      _step = _Step.working;
      _notice = _standalone
          ? context.l10n.d('De inzending wordt vastgelegd…')
          : context.l10n.d('Het pakket wordt verstuurd…');
      _error = null;
    });
    final IntakeSubmitReceipt receipt;
    try {
      if (_stagedLocator != grant.locator) {
        await _client.putDraft(grant: grant, bytes: widget.package);
        _stagedLocator = grant.locator;
      }
      if (!mounted) return;
      if (!_standalone) {
        setState(
          () => _notice = context.l10n.d('De inzending wordt vastgelegd…'),
        );
      }
      receipt = await _client.submit(
        grant: grant,
        idempotencyKey: _submitKey,
        expectedSha256: _packageSha256,
        expectedSize: widget.package.length,
        expectedFormSha256: _context.formSha256,
      );
    } on Object catch (error) {
      if (!mounted) return;
      if (_needsDraftVerification(error, grant)) {
        _verifyDraftAgain();
        return;
      }
      // The submit may already have committed. Reuse the same request for
      // this locator and package, without writing over the staged draft.
      final canReplay =
          _stagedLocator == grant.locator &&
          error is OciServeException &&
          ((error.statusCode ?? 0) >= 500 ||
              const {
                'network',
                'network_error',
                'timeout',
                'unavailable',
                'invalid_response',
                'intake_digest_mismatch',
              }.contains(error.code));
      setState(() {
        _notice = null;
        _error = canReplay
            ? context.l10n.d(
                'Netwerkfout — controleer je verbinding en probeer het opnieuw.',
              )
            : _errorFor(error);
        _step = canReplay ? _Step.confirm : _Step.intro;
      });
      return;
    }
    if (!mounted) return;
    final onSubmitted = widget.onSubmitted;
    if (onSubmitted != null) {
      _receipt = receipt;
      _close();
      onSubmitted(receipt);
      return;
    }
    setState(() {
      _receipt = receipt;
      _notice = null;
      _step = _Step.done;
    });
  }

  Future<void> _withdraw() async {
    final grant = _grant;
    if (grant == null || _step == _Step.working) return;
    setState(() {
      _step = _Step.working;
      _notice = context.l10n.d('De inzending wordt ingetrokken…');
      _error = null;
    });
    try {
      await _client.withdraw(grant: grant, idempotencyKey: const Uuid().v4());
      if (!mounted) return;
      setState(() {
        _notice = null;
        _step = _Step.done;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _notice = null;
        _error = _errorFor(error);
        _step = _Step.intro;
      });
    }
  }

  /// De zin bij een mislukte netwerkstap — herstelbaar benoemd, nooit HTTP.
  String _errorFor(Object error) {
    final l10n = context.l10n;
    final fallback = _standalone
        ? l10n.d('Dat lukte niet. Er is niets verstuurd — probeer het opnieuw.')
        : l10n.d(
            'Versturen lukte niet. Er is niets vastgelegd — je werk staat veilig in dit bestand; sla het op als zip om het mee te sturen.',
          );
    if (error is OciServeException) {
      return switch (error.code) {
        'unauthorized' =>
          _standalone
              ? l10n.d(
                  'Je verificatie is verlopen. Vraag een nieuwe code aan om je ingevulde formulier te versturen.',
                )
              : l10n.d(
                  'De toegang is verlopen. Vraag via de terugkeerlink een nieuwe code aan; je werk staat veilig in dit bestand.',
                ),
        'package_too_large' =>
          _standalone
              ? l10n.d(
                  'De inzending is te groot. Verklein of verwijder een foto en probeer het opnieuw.',
                )
              : l10n.d(
                  'Het pakket is te groot om te versturen. Haal een foto weg en probeer het opnieuw — of sla het op als zip en stuur dat mee.',
                ),
        'intake_digest_mismatch' => l10n.d(
          'De server ontving niet precies wat er verstuurd is. Er is niets vastgelegd; probeer het opnieuw.',
        ),
        'invalid_response' => l10n.d(
          'De server antwoordde iets onverwachts. Er is niets vastgelegd; probeer het later opnieuw.',
        ),
        'unavailable' || 'network_error' =>
          _standalone
              ? l10n.d(
                  'De server is nu niet bereikbaar. Probeer het later opnieuw; er is niets verstuurd.',
                )
              : l10n.d(
                  'De server is nu niet bereikbaar. Er is niets verstuurd — je werk staat veilig in dit bestand.',
                ),
        'rate_limited' => l10n.d(
          'Te veel pogingen achter elkaar. Wacht even en probeer het opnieuw.',
        ),
        _ => fallback,
      };
    }
    return fallback;
  }

  /// De context zoals die na dit venster geldt: de uitstaande
  /// challenge/grant blijft binnen; locator, revisie en toestand gaan mee.
  FormIntakeContext get _result => switch ((_receipt, _step)) {
    (final receipt?, _) => _context.copyWith(
      locator: _grant?.locator,
      revision: receipt.revision,
      lastState: IntakeSubmissionState.submitted,
    ),
    (null, _Step.done) => _context.copyWith(
      locator: _grant?.locator,
      lastState: IntakeSubmissionState.withdrawn,
    ),
    _ when _submission != null => _context.copyWith(
      locator: _grant?.locator ?? _context.locator,
      lastState: _submission!.state,
    ),
    _ => _context.copyWith(locator: _grant?.locator ?? _context.locator),
  };

  void _close() => Navigator.of(context).pop(_result);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final dialog = Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    _standalone
                        ? l10n.d('Bevestigen')
                        : l10n.d('Verzenden via OciServe'),
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 16),
                ..._body(l10n, theme),
                if (_notice != null) ...[
                  const SizedBox(height: 12),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  Semantics(liveRegion: true, child: Text(_notice!)),
                ],
                if (_error case final error?) ...[
                  const SizedBox(height: 12),
                  CopyableIntakeError(message: error),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Spacer(),
                    TextButton(
                      onPressed: _step == _Step.working ? null : _close,
                      child: Text(l10n.d('Sluiten')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return _standalone
        ? PopScope<FormIntakeContext>(
            canPop: _step != _Step.working,
            child: dialog,
          )
        : dialog;
  }

  List<Widget> _body(AppLocalizations l10n, ThemeData theme) {
    final form = _form;
    return switch (_step) {
      _Step.loading => [const LinearProgressIndicator()],
      _Step.intro => [
        if (!_standalone) ...[
          Text(
            l10n
                .d('Bestemming: {server}')
                .replaceAll('{server}', _context.baseUrl),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
        ],
        if (form != null) ...[
          Text(form.snapshot.title, style: theme.textTheme.titleSmall),
          if (form.snapshot.purposes.isNotEmpty)
            Text(
              l10n
                  .d('Doel: {doelen}')
                  .replaceAll('{doelen}', form.snapshot.purposes.join(' · ')),
            ),
          Text(
            l10n
                .d('Bewaren: {dagen} dagen na indienen.')
                .replaceAll(
                  '{dagen}',
                  '${form.snapshot.retentionSubmittedDays}',
                ),
          ),
          if (!form.accepting)
            CopyableMessage(
              l10n.d('Dit formulier neemt nu geen nieuwe inzendingen aan.'),
              style: TextStyle(color: theme.colorScheme.error),
            ),
          const SizedBox(height: 8),
        ],
        if (!_standalone && form == null && _error != null)
          CopyableMessage(
            l10n.d(
              'Het formulier kon niet worden opgehaald. Je kunt je werk alsnog opslaan als zip.',
            ),
          ),
        if (!_standalone) ...[
          const SizedBox(height: 8),
          Text(
            l10n.d(
              'Er wordt pas iets verstuurd als je hieronder bevestigt. Opslaan als zipbestand blijft altijd mogelijk.',
            ),
            style: theme.textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if ((form != null && form.accepting) ||
                widget.verifiedGrant != null)
              FilledButton(
                onPressed: () {
                  final grant = widget.verifiedGrant;
                  if (grant != null) {
                    _onGrant(grant);
                  } else {
                    _startChallenge(withdraw: false);
                  }
                },
                child: Text(
                  _context.locator == null ||
                          _context.lastState == IntakeSubmissionState.draft
                      ? l10n.d('Insturen…')
                      : _context.lastState ==
                            IntakeSubmissionState.correctionOpen
                      ? l10n.d('Correctie insturen…')
                      : l10n.d('Inzending bijwerken…'),
                ),
              ),
            if (_context.locator != null)
              OutlinedButton(
                onPressed: () => _startChallenge(withdraw: true),
                child: Text(l10n.d('Inzending intrekken…')),
              ),
          ],
        ),
      ],
      _Step.challenge => [
        IntakeChallengeFlow(
          client: _client,
          purpose: _withdrawing ? IntakePurpose.withdraw : _purpose,
          formRef: !_withdrawing && _purpose == IntakePurpose.start
              ? _context.formRef
              : null,
          locator: _context.locator ?? _grant?.locator,
          onGrant: _onGrant,
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() => _step = _Step.intro),
          child: Text(l10n.d('Terug')),
        ),
      ],
      _Step.confirm => [
        if (!_standalone) ...[
          Text(
            (form?.editorial == true
                    ? l10n.d(
                        'Dit wordt revisie {n} van je inzending op {server}. Tot publicatie kun je via Mijn inzendingen een wijziging indienen.',
                      )
                    : l10n.d(
                        'Dit wordt revisie {n} van je inzending op {server}. Na het insturen kun je hem niet meer aanpassen — een fout herstel je met een nieuwe correctieronde.',
                      ))
                .replaceAll('{n}', '${(_submission?.revision ?? 0) + 1}')
                .replaceAll('{server}', _context.baseUrl),
          ),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: _submit,
          child: Text(l10n.d('Definitief insturen')),
        ),
      ],
      _Step.confirmWithdraw => [
        Text(
          l10n.d(
            'Intrekken haalt je inzending weg bij de organisator en kan niet ongedaan worden gemaakt. Wil je doorgaan?',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: _withdraw,
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
          ),
          child: Text(l10n.d('Inzending intrekken')),
        ),
      ],
      _Step.working => [const SizedBox.shrink()],
      _Step.done => _doneBody(l10n, theme),
    };
  }

  List<Widget> _doneBody(AppLocalizations l10n, ThemeData theme) => [
    if (_receipt != null) ...[
      Text(
        l10n
            .d('Verstuurd als revisie {n}.')
            .replaceAll('{n}', '${_receipt!.revision}'),
      ),
      const SizedBox(height: 8),
      Text(
        l10n.d(
          'Je krijgt een terugkeerlink per mail. Die link opent je inzending alleen samen met een nieuwe code — de link alleen is geen sleutel.',
        ),
        style: theme.textTheme.bodyMedium,
      ),
    ] else ...[
      Text(l10n.d('Je inzending is ingetrokken.')),
    ],
  ];
}
