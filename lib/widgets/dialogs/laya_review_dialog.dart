import 'dart:async';

import 'package:ai_client/ai_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/laya_settings.dart';
import '../../platform/platform_features.dart';
import '../../state/laya_settings_provider.dart';

/// Requests a local assessment of a single statement.
typedef LayaReview =
    Future<OllayaDecision> Function({
      required String baseUrl,
      required String model,
      required String state,
      required String question,
    });

/// Probes the configured server with metadata-only requests.
final layaDiscoveryProvider = Provider<Future<OllayaCatalog> Function(String)>(
  (_) =>
      (baseUrl) => OllayaClient(baseUrl: baseUrl).discover(),
);

/// Opens the local Laya review for the supplied editor text.
Future<void> showLayaReviewDialog(
  BuildContext context, {
  required String text,
  LayaReview? review,
}) async {
  if (!isDesktopNative) return;
  final container = ProviderScope.containerOf(context, listen: false);
  final settings = container.read(layaSettingsProvider.future);
  final save = container.read(layaSettingsProvider.notifier).save;
  final discover = container.read(layaDiscoveryProvider);
  await showDialog<void>(
    context: context,
    builder: (_) => FutureBuilder<LayaSettings?>(
      future: settings,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          final l10n = context.l10n;
          return AlertDialog(
            title: Text(l10n.d('Beoordelen met Laya')),
            content: const LinearProgressIndicator(),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.t('close')),
              ),
            ],
          );
        }
        return _LayaReviewDialog(
          text: text,
          review: review ?? _review,
          settings: snapshot.data,
          save: save,
          discover: discover,
        );
      },
    ),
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
  const _LayaReviewDialog({
    required this.text,
    required this.review,
    required this.settings,
    required this.save,
    required this.discover,
  });

  final String text;
  final LayaReview review;
  final LayaSettings? settings;
  final Future<void> Function(LayaSettings) save;
  final Future<OllayaCatalog> Function(String) discover;

  @override
  State<_LayaReviewDialog> createState() => _LayaReviewDialogState();
}

class _LayaReviewDialogState extends State<_LayaReviewDialog> {
  late final _needsExcerpt = widget.text.length > OllayaClient.maxStateChars;
  late final _text = TextEditingController(
    text: _needsExcerpt ? '' : widget.text,
  );
  final _statement = TextEditingController(
    text: _statementExamples(AppLocalizations.active).first,
  );
  late final _server = TextEditingController(
    text: widget.settings?.baseUrl ?? OllayaClient.defaultBaseUrl,
  );
  late final _model = TextEditingController(
    text: widget.settings?.model ?? OllayaClient.defaultModel,
  );
  bool _busy = false;
  int _probeId = 0;
  bool _checking = false;
  OllayaCatalog? _catalog;
  OllayaDecisionFailure? _probeError;
  bool _saving = false;
  bool _saved = false;
  LayaSettingsFailure? _saveError;
  OllayaDecision? _result;
  OllayaDecisionFailure? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_detect());
  }

  @override
  void dispose() {
    _text.dispose();
    _statement.dispose();
    _server.dispose();
    _model.dispose();
    super.dispose();
  }

  bool get _canEditSettings => !_busy && !_saving;
  bool get _validAddress => OllayaClient.isValidBaseUrl(_server.text);
  bool get _validModel => OllayaClient.isValidModel(_model.text);
  bool get _canSave => _canEditSettings && _validAddress && _validModel;
  bool get _canDetect => _canEditSettings && _validAddress && !_checking;

  bool get _canStart =>
      _canSave &&
      _text.text.trim().isNotEmpty &&
      _statement.text.trim().isNotEmpty;

  void _clearReview() {
    _result = null;
    _error = null;
  }

  void _clearSaveStatus() {
    _saved = false;
    _saveError = null;
  }

  void _edit(String _) => setState(_clearReview);

  static List<String> _statementExamples(AppLocalizations l10n) => [
    l10n.d('De hoofdboodschap is duidelijk.'),
    l10n.d('Vakjargon wordt uitgelegd.'),
    l10n.d('De volgende stap is concreet.'),
  ];

  void _chooseStatement(String statement) {
    if (_busy) return;
    setState(() {
      _statement.value = TextEditingValue(
        text: statement,
        selection: TextSelection.collapsed(offset: statement.length),
      );
      _clearReview();
    });
  }

  void _changeAddress(String _) => setState(() {
    _probeId++;
    _checking = false;
    _catalog = null;
    _probeError = null;
    _clearReview();
    _clearSaveStatus();
  });

  void _changeModel(String _) => setState(() {
    _clearReview();
    _clearSaveStatus();
  });

  Future<void> _detect() async {
    if (!_canDetect) return;
    final request = ++_probeId;
    final baseUrl = _server.text.trim();
    setState(() {
      _checking = true;
      _catalog = null;
      _probeError = null;
    });
    OllayaCatalog? catalog;
    OllayaDecisionFailure? error;
    try {
      catalog = await widget.discover(baseUrl);
    } on OllayaDecisionException catch (failure) {
      error = failure.reason;
    }
    if (!mounted || request != _probeId) return;
    setState(() {
      _checking = false;
      _catalog = catalog;
      _probeError = error;
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final settings = LayaSettings(
      baseUrl: _server.text.trim(),
      model: _model.text.trim(),
    );
    setState(() {
      _saving = true;
      _clearSaveStatus();
    });
    try {
      await widget.save(settings);
      if (mounted) setState(() => _saved = true);
    } on LayaSettingsException catch (error) {
      if (mounted) setState(() => _saveError = error.failure);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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

  String _discoveryErrorText(
    AppLocalizations l10n,
    OllayaDecisionFailure error,
  ) => switch (error) {
    OllayaDecisionFailure.unavailable => l10n.d('Ollaya is onbereikbaar.'),
    OllayaDecisionFailure.invalidDestination => l10n.d('Ongeldige server-URL'),
    _ => l10n.d('Onverwacht antwoord bij Ollaya-detectie.'),
  };

  String? _saveStatusText(AppLocalizations l10n) {
    if (_saved) return l10n.d('Ollaya-instellingen opgeslagen.');
    return switch (_saveError) {
      LayaSettingsFailure.invalidAddress => l10n.d('Ongeldige server-URL'),
      LayaSettingsFailure.invalidModel => l10n.d('Ongeldige modelnaam'),
      LayaSettingsFailure.persistence => l10n.d(
        'Instelling opslaan is mislukt.',
      ),
      null => null,
    };
  }

  Widget _serverCatalog(AppLocalizations l10n) {
    final models = _catalog?.models ?? const <String>[];
    final selectedModel = _model.text.trim();
    final available = models.contains(selectedModel);
    final version = _catalog?.version;
    final error = _probeError;
    final status = switch ((version, error)) {
      (_, final failure?) => _discoveryErrorText(l10n, failure),
      (null, null) => null,
      (_, null) when models.isEmpty => l10n.d(
        'Ollaya meldt een lege modellijst.',
      ),
      (_, null) when selectedModel.isNotEmpty && !available => l10n.d(
        'Het gekozen model ontbreekt in de modellijst.',
      ),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('laya-review-discover'),
            onPressed: _canDetect ? _detect : null,
            icon: const Icon(Icons.refresh),
            label: Text(
              version == null && error == null
                  ? l10n.d('Verbinding testen')
                  : l10n.d('Opnieuw proberen'),
            ),
          ),
        ),
        if (_checking)
          LinearProgressIndicator(
            semanticsLabel: l10n.d('Ollaya wordt gezocht…'),
          ),
        if (version != null)
          Semantics(
            liveRegion: true,
            child: Text('${l10n.d('Versie')} $version'),
          ),
        if (status != null)
          Semantics(
            liveRegion: true,
            child: Text(status, key: const Key('laya-review-discovery-status')),
          ),
        if (models.isNotEmpty)
          DropdownButton<String>(
            key: const Key('laya-review-model-picker'),
            isExpanded: true,
            value: available ? selectedModel : null,
            hint: Text(l10n.d('Kies een gevonden model')),
            items: [
              for (final model in models)
                DropdownMenuItem(
                  value: model,
                  child: Text(
                    model,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _canEditSettings
                ? (model) {
                    if (model == null) return;
                    _model.text = model;
                    _changeModel(model);
                  }
                : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final result = _result;
    final error = _error;
    final saveStatus = _saveStatusText(l10n);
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
            Semantics(
              header: true,
              child: Text(
                l10n.d('Voorbeeldstellingen'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final statement in _statementExamples(l10n))
                  ActionChip(
                    label: Text(statement),
                    onPressed: _busy ? null : () => _chooseStatement(statement),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('laya-review-server'),
              controller: _server,
              enabled: _canEditSettings,
              onChanged: _changeAddress,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.d('Server-URL'),
                helperText: l10n.d('Ollaya op dit apparaat'),
                helperMaxLines: 2,
                errorText: _validAddress
                    ? null
                    : l10n.d('Ongeldige server-URL'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('laya-review-model'),
              controller: _model,
              enabled: _canEditSettings,
              onChanged: _changeModel,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l10n.d('Modelnaam'),
                errorText: _validModel ? null : l10n.d('Ongeldige modelnaam'),
              ),
            ),
            _serverCatalog(l10n),
            if (saveStatus != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  saveStatus,
                  key: const Key('laya-review-save-status'),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('laya-review-close'),
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.t('close')),
        ),
        TextButton(
          key: const Key('laya-review-save'),
          onPressed: _canSave ? _save : null,
          child: Text(l10n.t('save')),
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
