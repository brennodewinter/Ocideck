import 'package:ai_client/ai_client.dart';
import 'package:ai_client/local_ai_runtime.dart';
import 'package:app_appearance/app_appearance.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../utils/error_snackbar.dart';
import '../../../l10n/app_localizations.dart';

final localAiRuntimeProvider = Provider<LocalAiRuntimes>(
  (ref) => LocalAiRuntimes(
    probe: const LocalAiProbe(),
    control: LocalAiRuntimeControl(
      runner: const SystemRuntimeProcessRunner(openWorkspace: _openWorkspace),
    ),
  ),
);

Future<bool> _openWorkspace(String path) =>
    launchUrl(Uri.file(path), mode: LaunchMode.externalApplication);

class AiLocalBackendPanel extends ConsumerStatefulWidget {
  const AiLocalBackendPanel({
    super.key,
    required this.active,
    required this.currentModel,
    required this.onUse,
    required this.onStopUsingDecision,
  });

  final bool active;
  final String? Function(LocalAiServer server) currentModel;
  final void Function(LocalAiServer server, String model) onUse;
  final VoidCallback onStopUsingDecision;

  @override
  ConsumerState<AiLocalBackendPanel> createState() =>
      _AiLocalBackendPanelState();
}

class _AiLocalBackendPanelState extends ConsumerState<AiLocalBackendPanel> {
  LocalAiSurvey? _survey;
  final _models = <String, String>{};
  final _busy = <LocalAiRuntime, RuntimeBusy>{};
  final _messages = <LocalAiRuntime, String>{};
  bool _scanning = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _scanWhenActive();
  }

  @override
  void didUpdateWidget(AiLocalBackendPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active) _scanWhenActive();
  }

  void _scanWhenActive() {
    if (!widget.active || _survey != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active) _scan();
    });
  }

  Future<void> _scan() async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _failed = false;
    });
    try {
      final survey = await ref.read(localAiRuntimeProvider).survey();
      if (mounted) setState(() => _survey = survey);
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _control(LocalAiRuntime runtime, RuntimeBusy action) async {
    if (_busy.containsKey(runtime)) return;
    final l10n = context.l10n;
    setState(() {
      _busy[runtime] = action;
      _messages.remove(runtime);
    });
    RuntimeOutcome outcome;
    try {
      final runtimes = ref.read(localAiRuntimeProvider);
      outcome = action == RuntimeBusy.starting
          ? await runtimes.start(runtime)
          : await runtimes.stop(runtime);
    } on Exception {
      outcome = RuntimeOutcome.failed;
    }
    if (!mounted) return;
    setState(() {
      _busy.remove(runtime);
      _messages[runtime] = _runtimeMessage(l10n, runtime, action, outcome);
    });
    await _scan();
  }

  String _runtimeMessage(
    AppLocalizations l10n,
    LocalAiRuntime runtime,
    RuntimeBusy action,
    RuntimeOutcome outcome,
  ) {
    final key = outcome.messageKey(starting: action == RuntimeBusy.starting);
    return l10n.d(key).replaceAll('{naam}', runtime.label);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final survey = _survey;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (survey != null) ...[
          for (final runtime in LocalAiRuntime.values)
            _runtimeCard(l10n, survey.of(runtime)),
          for (final server in survey.others)
            if (!server.clustersAcrossDevices && !server.isGateway)
              SharedAiBackendCard(child: _foundServer(l10n, server)),
        ],
        OutlinedButton.icon(
          onPressed: _scanning ? null : _scan,
          icon: const Icon(Icons.search),
          label: Text(
            survey == null
                ? l10n.d('Zoek lokale server')
                : l10n.d('Opnieuw zoeken'),
          ),
        ),
        if (_failed)
          CopyableMessage(
            l10n.d('Verbinding mislukt'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  Widget _runtimeCard(AppLocalizations l10n, LocalAiRuntimeStatus status) {
    final runtime = status.runtime;
    final server = status.server;
    final running = status.level == RuntimeLevel.running;
    final decision = runtime == LocalAiRuntime.laya;
    final models = localRuntimeModels(runtime, status.models);
    final current = server == null ? null : widget.currentModel(server);
    final model = localRuntimeModel(
      runtime,
      models,
      selected: _models[server?.baseUrl],
      configured: current,
    );
    return SharedAiRuntimeCard(
      runtimeId: runtime.name,
      name: runtime.label,
      translate: l10n.d,
      running: running,
      installed: status.plan.installed,
      decision: decision,
      statusIndicator: AppStatusDot(
        tone: running
            ? AppStatusTone.success
            : status.plan.installed
            ? AppStatusTone.warning
            : AppStatusTone.neutral,
        surface: Theme.of(context).scaffoldBackgroundColor,
      ),
      busy: _busy[runtime],
      message: _messages[runtime],
      inUse: current != null,
      models: models,
      model: model,
      onModelChanged: server == null
          ? null
          : (selected) {
              setState(() => _models[server.baseUrl] = selected);
              if (current != null) widget.onUse(server, selected);
            },
      onUse: server == null || model == null
          ? null
          : () => widget.onUse(server, model),
      onStopUsing: decision ? widget.onStopUsingDecision : null,
      onStart: status.plan.canStart
          ? () => _control(runtime, RuntimeBusy.starting)
          : null,
      onStop: status.plan.canStop
          ? () => _control(runtime, RuntimeBusy.stopping)
          : null,
    );
  }

  Widget _foundServer(AppLocalizations l10n, LocalAiServer server) {
    final modelNames = server.models.toSet().toList();
    final model = localRuntimeModel(
      LocalAiRuntime.ollama,
      modelNames,
      selected: _models[server.baseUrl],
      configured: widget.currentModel(server),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(server.baseUrl),
        if (modelNames.isNotEmpty)
          SharedAiModelPicker(
            key: ValueKey((server.baseUrl, model)),
            label: l10n.d('Modelnaam'),
            selected: model,
            models: modelNames,
            onChanged: (value) {
              if (value != null) {
                setState(() => _models[server.baseUrl] = value);
              }
            },
          ),
        FilledButton(
          onPressed: model == null ? null : () => widget.onUse(server, model),
          child: Text(l10n.d('Gebruik')),
        ),
      ],
    );
  }
}
