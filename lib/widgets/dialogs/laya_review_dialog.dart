import 'dart:async';

import 'package:ai_client/ai_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/error_snackbar.dart';
import '../../l10n/app_localizations.dart';
import '../../models/laya_review_part.dart';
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

/// Opens the local Laya review for editor text and optional chapter or slide previews.
Future<void> showLayaReviewDialog(
  BuildContext context, {
  required String text,
  List<LayaReviewPart> parts = const [],
  LayaReview? review,
}) async {
  if (!isDesktopNative) return;
  final reviewParts = List<LayaReviewPart>.unmodifiable(parts);
  final container = ProviderScope.containerOf(context, listen: false);
  final preferences = container.read(layaSettingsProvider.notifier);
  int? revision;
  final settings = preferences.current().then((profile) {
    revision = profile?.sharedRevision;
    return profile;
  });
  Future<void> save(LayaSettings draft) async {
    final updated = await preferences.saveFromReview(
      LayaSettings(
        baseUrl: draft.baseUrl,
        model: draft.model,
        sharedProfile: draft.sharedProfile,
        sharedRevision: revision,
      ),
    );
    revision = updated.sharedRevision;
  }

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
          parts: reviewParts,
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
    required this.parts,
    required this.review,
    required this.settings,
    required this.save,
    required this.discover,
  });

  final String text;
  final List<LayaReviewPart> parts;
  final LayaReview review;
  final LayaSettings? settings;
  final Future<void> Function(LayaSettings) save;
  final Future<OllayaCatalog> Function(String) discover;

  @override
  State<_LayaReviewDialog> createState() => _LayaReviewDialogState();
}

typedef _ReviewResult = ({
  LayaReviewPart part,
  OllayaDecision? decision,
  OllayaDecisionFailure? failure,
});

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
  bool _overview = false;
  final _statusAnchor = GlobalKey();
  final _selected = <int>{};
  final _results = <_ReviewResult>[];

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
  bool get _statementTooLong =>
      _statement.text.trim().length > OllayaClient.maxQuestionChars;

  bool get _canStart =>
      _canSave &&
      (_overview ? _selected.isNotEmpty : _isReviewable(_text.text)) &&
      _statement.text.trim().isNotEmpty &&
      !_statementTooLong;

  bool _isReviewable(String text) =>
      text.length <= OllayaClient.maxStateChars && text.trim().isNotEmpty;

  void _clearReview() => _results.clear();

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

  void _changeMode(Set<bool> selection) => setState(() {
    _overview = selection.single;
    _clearReview();
  });

  void _setSelected(int index, bool selected) => setState(() {
    if (selected) {
      _selected.add(index);
    } else {
      _selected.remove(index);
    }
    _clearReview();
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
      sharedProfile: widget.settings?.sharedProfile ?? false,
      sharedRevision: widget.settings?.sharedRevision,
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
    final parts = _overview
        ? [
            for (var index = 0; index < widget.parts.length; index++)
              if (_selected.contains(index)) widget.parts[index],
          ]
        : [LayaReviewPart(label: '', text: _text.text)];
    final baseUrl = _server.text.trim();
    final model = _model.text.trim();
    final question = _statement.text.trim();
    final route = ModalRoute.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _clearReview();
    });
    final statusContext = _statusAnchor.currentContext;
    if (statusContext != null) {
      unawaited(Scrollable.ensureVisible(statusContext));
    }
    try {
      for (final part in parts) {
        if (!mounted || route?.isCurrent == false) return;
        OllayaDecision? decision;
        OllayaDecisionFailure? failure;
        try {
          decision = await widget.review(
            baseUrl: baseUrl,
            model: model,
            state: part.text,
            question: question,
          );
        } on OllayaDecisionException catch (error) {
          failure = error.reason;
        }
        if (!mounted || route?.isCurrent == false) return;
        setState(() {
          _results.add((part: part, decision: decision, failure: failure));
        });
      }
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

  Widget _modePicker(AppLocalizations l10n) => SegmentedButton<bool>(
    segments: [
      ButtonSegment(
        value: false,
        label: Text(
          l10n.d('Tekstfragment'),
          key: const Key('laya-review-mode-short'),
        ),
      ),
      ButtonSegment(
        value: true,
        label: Text(
          l10n.d('Overzicht'),
          key: const Key('laya-review-mode-overview'),
        ),
      ),
    ],
    selected: {_overview},
    onSelectionChanged: _busy ? null : _changeMode,
  );

  Widget _partPicker(AppLocalizations l10n, int index) {
    final part = widget.parts[index];
    final empty = part.text.trim().isEmpty;
    final tooLong = part.text.length > OllayaClient.maxStateChars;
    return Card.outlined(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            key: ValueKey('laya-review-part-$index'),
            title: Text(part.label),
            subtitle: empty
                ? Text(l10n.d('Geen zichtbare tekst.'))
                : tooLong
                ? Text(l10n.d('Te lang. Kies een kort tekstfragment.'))
                : null,
            value: _selected.contains(index),
            onChanged: _busy || empty || tooLong
                ? null
                : (value) => _setSelected(index, value == true),
          ),
          if (!empty)
            _TextExcerpt(
              key: ValueKey('laya-review-preview-$index'),
              textKey: ValueKey('laya-review-preview-text-$index'),
              label: l10n.d('Voorbeeld'),
              text: part.text,
            ),
        ],
      ),
    );
  }

  Widget _resultView(BuildContext context, int index) {
    final l10n = context.l10n;
    final result = _results[index];
    final decision = result.decision;
    return Column(
      key: ValueKey('laya-review-result-$index'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_overview)
          Text(
            result.part.label,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (decision != null)
          _DecisionResult(decision: decision)
        else
          Semantics(
            liveRegion: true,
            child: CopyableMessage(
              _errorText(l10n, result.failure!),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (decision != null || _overview)
          _TextExcerpt(
            key: ValueKey('laya-review-result-excerpt-$index'),
            textKey: ValueKey('laya-review-result-text-$index'),
            label: decision == null
                ? l10n.d('Tekstfragment')
                : l10n.d('Beoordeeld tekstfragment'),
            text: result.part.text,
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
            SizedBox.shrink(key: _statusAnchor),
            for (var index = 0; index < _results.length; index++)
              _resultView(context, index),
            if (_busy) ...[
              LinearProgressIndicator(
                semanticsLabel: l10n.d('Bezig met AI-analyse…'),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.parts.isNotEmpty) ...[
              _modePicker(l10n),
              const SizedBox(height: 12),
            ],
            if (_overview)
              for (var index = 0; index < widget.parts.length; index++)
                _partPicker(l10n, index)
            else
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
              decoration: InputDecoration(
                labelText: l10n.d('Stelling'),
                error: copyableFieldError(
                  _statementTooLong ? l10n.d('Maak de stelling korter.') : null,
                ),
              ),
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
                error: copyableFieldError(
                  _validAddress ? null : l10n.d('Ongeldige server-URL'),
                ),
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
                error: copyableFieldError(
                  _validModel ? null : l10n.d('Ongeldige modelnaam'),
                ),
              ),
            ),
            _serverCatalog(l10n),
            if (saveStatus != null)
              Semantics(
                liveRegion: true,
                child: CopyableMessage(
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

class _TextExcerpt extends StatelessWidget {
  const _TextExcerpt({
    super.key,
    required this.textKey,
    required this.label,
    required this.text,
  });

  final Key textKey;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(label),
    expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
    children: [SelectableText(text, key: textKey)],
  );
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
