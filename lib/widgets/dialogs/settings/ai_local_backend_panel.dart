import 'package:ai_client/ai_client.dart';
import 'package:ai_client/local_ai_runtime.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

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
  const AiLocalBackendPanel({super.key, required this.onUse});

  final void Function(LocalAiServer server, String model) onUse;

  @override
  ConsumerState<AiLocalBackendPanel> createState() =>
      _AiLocalBackendPanelState();
}

class _AiLocalBackendPanelState extends ConsumerState<AiLocalBackendPanel> {
  LocalAiSurvey? _survey;
  final _models = <String, String>{};
  bool _busy = false;
  bool _failed = false;

  Future<void> _surveyRuntime({
    LocalAiRuntime? runtime,
    bool start = false,
  }) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final runtimes = ref.read(localAiRuntimeProvider);
      final outcome = runtime == null
          ? null
          : start
          ? await runtimes.start(runtime)
          : await runtimes.stop(runtime);
      final survey = await runtimes.survey();
      if (!mounted) return;
      setState(() {
        _survey = survey;
        _failed =
            outcome != null &&
            outcome != RuntimeOutcome.running &&
            outcome != RuntimeOutcome.stopped;
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
          onPressed: _busy ? null : _surveyRuntime,
          icon: const Icon(Icons.search),
          label: Text(
            survey == null
                ? l10n.d('Zoek lokale server')
                : l10n.d('Opnieuw zoeken'),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_failed)
          Text(
            l10n.d('Verbinding mislukt'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  Widget _runtimeCard(AppLocalizations l10n, LocalAiRuntimeStatus status) {
    final server = status.server;
    final running = status.level == RuntimeLevel.running;
    final action = running ? status.plan.canStop : status.plan.canStart;
    final text = switch (status.level) {
      RuntimeLevel.running => l10n.d('Draait'),
      RuntimeLevel.stopped => l10n.d('Geïnstalleerd, niet gestart'),
      RuntimeLevel.missing => l10n.d('Niet gevonden'),
    };
    return SharedAiBackendCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${status.runtime.label} · $text',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (server != null) _foundServer(l10n, server),
          if (action)
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _surveyRuntime(
                      runtime: status.runtime,
                      start: !running,
                    ),
              child: Text(running ? l10n.d('Stop') : l10n.d('Start')),
            ),
        ],
      ),
    );
  }

  Widget _foundServer(AppLocalizations l10n, LocalAiServer server) {
    final modelNames = server.models.toSet().toList();
    final explicit = _models[server.baseUrl];
    final preferred = server.backend == LocalAiBackend.ollaya
        ? OllayaClient.defaultModel
        : null;
    final model = modelNames.contains(explicit)
        ? explicit
        : modelNames.contains(preferred)
        ? preferred
        : modelNames.firstOrNull;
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
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) {
                      setState(() => _models[server.baseUrl] = value);
                    }
                  },
          ),
        FilledButton(
          onPressed: model == null || _busy
              ? null
              : () => widget.onUse(server, model),
          child: Text(l10n.d('Gebruik')),
        ),
      ],
    );
  }
}
