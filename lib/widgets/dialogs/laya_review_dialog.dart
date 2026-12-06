import 'package:ai_client/ai_client.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/platform_features.dart';

/// Requests a local assessment of a single statement.
typedef LayaReview =
    Future<OllayaDecision> Function({
      required String baseUrl,
      required String model,
      required String state,
      required String question,
    });

/// Opens the local Laya review without changing the source document.
Future<void> showLayaReviewDialog(
  BuildContext context, {
  required String text,
  LayaReview? review,
}) async {
  if (!isDesktopNative) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _LayaReviewDialog(text: text, review: review ?? _review),
  );
}

Future<OllayaDecision> _review({
  required String baseUrl,
  required String model,
  required String state,
  required String question,
}) => OllayaClient(
  baseUrl: baseUrl,
  model: model,
).decide(state: state, question: question);

class _LayaReviewDialog extends StatefulWidget {
  const _LayaReviewDialog({required this.text, required this.review});

  final String text;
  final LayaReview review;

  @override
  State<_LayaReviewDialog> createState() => _LayaReviewDialogState();
}

class _LayaReviewDialogState extends State<_LayaReviewDialog> {
  late final _needsExcerpt = widget.text.length > OllayaClient.maxStateChars;
  late final _text = TextEditingController(
    text: _needsExcerpt ? '' : widget.text,
  );
  final _statement = TextEditingController(
    text: AppLocalizations.active.d('De hoofdboodschap is duidelijk.'),
  );
  final _server = TextEditingController(text: OllayaClient.defaultBaseUrl);
  final _model = TextEditingController(text: OllayaClient.defaultModel);
  bool _busy = false;
  OllayaDecision? _result;
  OllayaDecisionFailure? _error;

  @override
  void dispose() {
    _text.dispose();
    _statement.dispose();
    _server.dispose();
    _model.dispose();
    super.dispose();
  }

  bool get _canStart =>
      !_busy &&
      _text.text.trim().isNotEmpty &&
      _statement.text.trim().isNotEmpty &&
      _server.text.trim().isNotEmpty &&
      _model.text.trim().isNotEmpty;

  void _edit(String _) => setState(() {
    _result = null;
    _error = null;
  });

  Future<void> _start() async {
    if (!_canStart) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _result = null;
      _error = null;
    });
    try {
      final result = await widget.review(
        baseUrl: _server.text.trim(),
        model: _model.text.trim(),
        state: _text.text,
        question: _statement.text.trim(),
      );
      if (mounted) setState(() => _result = result);
    } on OllayaDecisionException catch (error) {
      if (mounted) setState(() => _error = error.reason);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _errorText(AppLocalizations l10n, OllayaDecisionFailure error) =>
      switch (error) {
        OllayaDecisionFailure.unsupportedPlatform => l10n.d(
          'AI-assistentie is alleen beschikbaar in de desktopversie.',
        ),
        OllayaDecisionFailure.invalidDestination => l10n.d(
          'Ongeldige server-URL',
        ),
        OllayaDecisionFailure.unavailable => l10n.d(
          'Controleer of Ollaya draait en het gekozen model beschikbaar is.',
        ),
        OllayaDecisionFailure.truncated => l10n.d(
          'Plak een kort tekstfragment om te beoordelen.',
        ),
        OllayaDecisionFailure.invalidInput ||
        OllayaDecisionFailure.invalidResponse => l10n.d(
          'Laya kon de stelling niet beoordelen.',
        ),
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final result = _result;
    final error = _error;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.d('Beoordelen met Laya')),
      content: SizedBox(
        width: 540,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (result != null)
              _DecisionResult(decision: result)
            else if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _errorText(l10n, error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              )
            else if (_busy)
              LinearProgressIndicator(
                semanticsLabel: l10n.d('Bezig met AI-analyse…'),
              ),
            if (result != null || error != null || _busy)
              const SizedBox(height: 12),
            TextField(
              key: const Key('laya-review-text'),
              controller: _text,
              enabled: !_busy,
              onChanged: _edit,
              minLines: 3,
              maxLines: 5,
              maxLength: OllayaClient.maxStateChars,
              decoration: InputDecoration(
                labelText: l10n.d('Tekst'),
                hintText: _needsExcerpt
                    ? l10n.d('Plak een kort tekstfragment om te beoordelen.')
                    : null,
                hintMaxLines: 3,
              ),
            ),
            TextField(
              key: const Key('laya-review-statement'),
              controller: _statement,
              enabled: !_busy,
              onChanged: _edit,
              maxLength: OllayaClient.maxQuestionChars,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: l10n.d('Stelling')),
            ),
            TextField(
              key: const Key('laya-review-server'),
              controller: _server,
              enabled: !_busy,
              onChanged: _edit,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.d('Server-URL'),
                helperText: l10n.d('Ollaya op dit apparaat'),
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('laya-review-model'),
              controller: _model,
              enabled: !_busy,
              onChanged: _edit,
              autocorrect: false,
              decoration: InputDecoration(labelText: l10n.d('Modelnaam')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.t('close')),
        ),
        FilledButton(
          key: const Key('laya-review-start'),
          onPressed: _canStart ? _start : null,
          child: Text(l10n.d('Starten')),
        ),
      ],
    );
  }
}

class _DecisionResult extends StatelessWidget {
  const _DecisionResult({required this.decision});

  final OllayaDecision decision;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final probability = decision.probability;
    final answer = switch (probability) {
      > 0.5 => l10n.d('Juist'),
      < 0.5 => l10n.d('Onjuist'),
      _ => l10n.d('Onbeslist'),
    };
    final locale = Intl.verifiedLocale(
      Localizations.localeOf(context).toLanguageTag(),
      NumberFormat.localeExists,
      onFailure: (_) => 'en',
    );
    final percent = NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: 1,
    ).format(probability);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(answer, style: Theme.of(context).textTheme.titleLarge),
              Wrap(
                spacing: 8,
                children: [
                  Text(l10n.d('Kans dat de stelling klopt')),
                  Text(percent),
                ],
              ),
              const SizedBox(height: 4),
              Text(l10n.d('Controleer de uitkomst aan de hand van de tekst.')),
            ],
          ),
        ),
      ),
    );
  }
}
