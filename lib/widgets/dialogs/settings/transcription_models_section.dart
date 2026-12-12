import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/transcription/local_whisper_engine.dart';
import '../../../services/transcription/model_download.dart';
import '../../../services/transcription/model_store.dart';
import '../../../services/transcription/transcription_engine.dart';
import '../../../services/transcription/whisper_model.dart';
import '../../../state/transcription_model_provider.dart';
import '../../../state/transcription_provider.dart';
import '../../../theme/app_theme.dart';

/// Het modelbeheer onder de Transcriptie-modulekaart (§4.4, #2512).
///
/// Elke rij toont wat de gebruiker wil weten vóór hij honderden megabytes
/// binnenhaalt: naam, omvang, licentie en bron — plus de toestand en de
/// knop die erbij hoort. Niets hier start een download vanzelf.
class TranscriptionModelsSection extends ConsumerStatefulWidget {
  const TranscriptionModelsSection({super.key, required this.moduleEnabled});

  /// Binnenhalen van een model mag pas als de module aan staat — de sectie
  /// blijft wél zichtbaar als hij uit staat, zodat de gebruiker kan zien
  /// wat er al op schijf ligt en dat kan opruimen.
  final bool moduleEnabled;

  @override
  ConsumerState<TranscriptionModelsSection> createState() =>
      _TranscriptionModelsSectionState();
}

class _TranscriptionModelsSectionState
    extends ConsumerState<TranscriptionModelsSection> {
  @override
  void initState() {
    super.initState();
    // De schijf is de bron van waarheid en verandert ook buiten de app
    // om — handmatig gekopieerde modellen, downloads van andere tools,
    // net weggegooide bestanden (#2601). De provider scant daarom niet
    // alleen bij zijn eerste build maar opnieuw bij elke open van de
    // kaart: de spiegel mag nooit verleren.
    unawaited(ref.read(transcriptionModelManagerProvider.notifier).refresh());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final states = ref.watch(transcriptionModelManagerProvider);
    final selected = ref.watch(selectedTranscriptionModelProvider);
    final engine = ref.watch(transcriptionEngineProvider);
    final catalog = ref.watch(whisperModelCatalogProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Text(
            l10n.d(
              'Lokaal spraakmodel — blijft op dit apparaat; er gaat niets naar een server',
            ),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        _EngineStatusLine(engine: engine, l10n: l10n),
        RadioGroup<String>(
          groupValue: selected,
          onChanged: (id) {
            if (id != null) {
              ref.read(selectedTranscriptionModelProvider.notifier).select(id);
            }
          },
          child: Column(
            children: [
              for (final model in catalog)
                _ModelRow(
                  model: model,
                  status: states[model.id] ?? const TranscriptionModelStatus(),
                  moduleEnabled: widget.moduleEnabled,
                  l10n: l10n,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _EngineStatusLine extends ConsumerWidget {
  const _EngineStatusLine({required this.engine, required this.l10n});

  final TranscriptionEngine? engine;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = engine;
    if (local is! LocalWhisperEngine) return const SizedBox.shrink();
    return FutureBuilder<LocalEngineStatus>(
      future: local.status(),
      builder: (context, snap) {
        final (icon, text) = switch (snap.data?.support) {
          LocalEngineSupport.ready => (
            Icons.check_circle_outline,
            l10n.d('Engine: gereed — de lokale helper is aanwezig'),
          ),
          LocalEngineSupport.missingHelper => (
            Icons.error_outline,
            l10n.d('Engine ontbreekt in deze installatie'),
          ),
          LocalEngineSupport.unsupportedArchitecture => (
            Icons.error_outline,
            l10n.d('Deze processorarchitectuur heeft geen lokale engine'),
          ),
          LocalEngineSupport.noIsolation => (
            Icons.error_outline,
            l10n.d(
              'Deze browser of hosting kan geen lokale spraakengine draaien (cross-origin isolatie ontbreekt)',
            ),
          ),
          null => (Icons.hourglass_empty, l10n.d('Engine: controleren…')),
        };
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
          child: Row(
            children: [
              Icon(icon, size: 15, color: AppTheme.slate600),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(fontSize: 12, color: AppTheme.slate600),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ModelRow extends ConsumerWidget {
  const _ModelRow({
    required this.model,
    required this.status,
    required this.moduleEnabled,
    required this.l10n,
  });

  final WhisperModel model;
  final TranscriptionModelStatus status;
  final bool moduleEnabled;
  final AppLocalizations l10n;

  String _tierLabel() => switch (model.tier) {
    'light' => l10n.d('Licht — snel, minder nauwkeurig'),
    'accurate' => l10n.d('Nauwkeurig — beste kwaliteit, groot'),
    _ => l10n.d('Gebalanceerd — aanbevolen'),
  };

  String _stateLabel() {
    if (status.downloading) {
      return l10n.d('Bezig met binnenhalen');
    }
    if (status.installing) {
      return l10n.d('Bezig met installeren');
    }
    return switch (status.install) {
      ModelInstallState.verified => l10n.d('Geïnstalleerd en getoetst'),
      ModelInstallState.present => l10n.d('Geïnstalleerd'),
      ModelInstallState.absent => l10n.d('Niet geïnstalleerd'),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.read(transcriptionModelManagerProvider.notifier);
    final installed = status.install != ModelInstallState.absent;

    return RadioListTile<String>(
      value: model.id,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      title: Text(
        '${l10n.d('Whisper')} ${model.id}',
        style: const TextStyle(fontSize: 13),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // De gewichten zijn van OpenAI (MIT); whisper.cpp is de runtime.
            // Verwarrend labelen zou de ggml-notice als gewichtenlicentie
            // presenteren (#2939).
            '${_tierLabel()} · ${_formatBytes(model.downloadBytes)} · '
            '${l10n.d('MIT · OpenAI')}',
            style: TextStyle(fontSize: 11, color: AppTheme.slate600),
          ),
          Text(
            _stateLabel() +
                (status.failure != null
                    ? ' — ${_failureLabel(status.failure!)}'
                    : ''),
            style: TextStyle(fontSize: 11, color: AppTheme.slate600),
          ),
          // Een gelijkend bestand elders op schijf is de kortste route
          // naar geïnstalleerd (#2601): de rij noemt waar het ligt, zodat
          // de knop eronder leesbaar blijft als bewijs, geen stille magie.
          if (!installed && status.externalCandidate != null)
            Text(
              l10n
                  .d('Gevonden op schijf: {pad}')
                  .replaceAll('{pad}', status.externalCandidate!.path),
              style: TextStyle(fontSize: 11, color: AppTheme.slate600),
              overflow: TextOverflow.ellipsis,
            ),
          if (!installed && status.candidateAccessDenied)
            Text(
              l10n.d('macOS weigerde toegang tot een of meer modelmappen.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (status.downloading)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(value: status.progress),
            ),
          if (status.installing)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: LinearProgressIndicator(),
            ),
          // De actie staat ónder de tekst, niet als trailing-kolom: bij
          // tekstschaal 200% heeft een knop in de trailing-positie geen
          // ruimte naast een drieregelige titel en faalt de tile-layout.
          Align(
            alignment: Alignment.centerRight,
            child: _action(context, manager, installed),
          ),
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context,
    TranscriptionModelManager manager,
    bool installed,
  ) {
    if (status.downloading) {
      return IconButton(
        tooltip: l10n.d('Afbreken'),
        icon: const Icon(Icons.close, size: 18),
        onPressed: () => manager.cancel(model),
      );
    }
    // Overnemen loopt te kort voor een afbreekknop; de voortgangsstrook
    // en het label tonen dat er iets staat te lopen.
    if (status.installing) return const SizedBox.shrink();
    if (installed) {
      // De modelnaam in het label: drie rijen met elk "Verwijderen" zeggen
      // een schermlezer niet wélk model.
      final name = '${l10n.d('Whisper')} ${model.id}';
      return IconButton(
        tooltip: l10n.d('{model} verwijderen').replaceAll('{model}', name),
        icon: const Icon(Icons.delete_outline, size: 18),
        onPressed: () => _confirmDelete(context, manager, name),
      );
    }
    final candidate = status.externalCandidate;
    if (candidate != null) {
      // Adopteren staat voorop: een bewezen gelijkend bestand halen we
      // niet nog eens over de lijn. Binnenhalen blijft ernaast staan —
      // het gevonden bestand hoeft niet degene te zijn die de gebruiker
      // bedoelde.
      return Wrap(
        alignment: WrapAlignment.end,
        spacing: 4,
        children: [
          TextButton.icon(
            icon: const Icon(Icons.drive_file_move_outlined, size: 16),
            label: Text(
              l10n.d('Van schijf installeren'),
              style: const TextStyle(fontSize: 12),
            ),
            onPressed: moduleEnabled
                ? () => manager.adopt(model, candidate)
                : null,
          ),
          TextButton.icon(
            icon: const Icon(Icons.download_outlined, size: 16),
            label: Text(
              l10n.d('Binnenhalen'),
              style: const TextStyle(fontSize: 12),
            ),
            onPressed: moduleEnabled ? () => manager.download(model) : null,
          ),
        ],
      );
    }
    return TextButton.icon(
      icon: const Icon(Icons.download_outlined, size: 16),
      label: Text(l10n.d('Binnenhalen'), style: const TextStyle(fontSize: 12)),
      onPressed: moduleEnabled ? () => manager.download(model) : null,
    );
  }

  String _failureLabel(ModelDownloadFailure failure) => switch (failure) {
    ModelDownloadFailure.cancelled => l10n.d('afgebroken'),
    ModelDownloadFailure.networkFailed => l10n.d('netwerkfout'),
    ModelDownloadFailure.refused => l10n.d('door de beveiliging geweigerd'),
    ModelDownloadFailure.invalidHash => l10n.d(
      'controlesom klopt niet — probeer opnieuw',
    ),
    ModelDownloadFailure.ioFailed => l10n.d('schrijffout op schijf'),
  };

  /// Eerst vragen (#2759). Verwijderen gooit een geverifieerde download van
  /// 141 MB tot 1,5 GB weg; één mis-tik op dit kleine knopje kostte een
  /// nieuwe download, en op een netwerk met datalimiet of achter een
  /// bedrijfsproxy lukt die niet altijd. Annuleren laat het model staan.
  Future<void> _confirmDelete(
    BuildContext context,
    TranscriptionModelManager manager,
    String name,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.d('{model} verwijderen').replaceAll('{model}', name)),
        content: Text(
          l10n
              .d(
                'Het model ({grootte}) verdwijnt van deze computer. Om weer lokaal te transcriberen, haal je het opnieuw binnen.',
              )
              .replaceAll('{grootte}', _formatBytes(model.downloadBytes)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.d('Annuleren')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.d('Verwijderen')),
          ),
        ],
      ),
    );
    if (confirmed == true) await manager.delete(model);
  }

  static String _formatBytes(int bytes) {
    if (bytes >= 1 << 30) {
      return '${(bytes / (1 << 30)).toStringAsFixed(1)} GB';
    }
    return '${(bytes / (1 << 20)).toStringAsFixed(0)} MB';
  }
}
