import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../services/transcription/zendkat_handoff.dart';
import '../../state/tabs_provider.dart';
import '../../utils/error_snackbar.dart';
import '../dialogs/transcribe_file_dialog.dart';
import 'transcribe_file_action.dart';

final _inbox = ZendkatInbox();
final _open = <String>{};

Future<bool> openHandoffOrMedia(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  if (path.toLowerCase().endsWith(zendkatHandoffSuffix)) {
    await _openZendkatHandoff(context, ref, path);
    return true;
  }
  return openMediaPathIfMedia(context, path);
}

Future<bool> _openZendkatHandoff(
  BuildContext context,
  WidgetRef ref,
  String path,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  try {
    final accepted = await _inbox.receive(File(path));
    if (!context.mounted || !_open.add(accepted.id)) return true;
    try {
      if (await accepted.document.exists()) {
        if (!context.mounted) return true;
        final result = await ref
            .read(tabsProvider.notifier)
            .openFileByPath(accepted.document.path);
        if (result != OpenResult.opened) {
          throw const FileSystemException('Zendkat transcript');
        }
      } else if (context.mounted) {
        await showTranscribeFileDialog(
          context,
          sourcePath: accepted.audio.path,
          displayName: p.basename(accepted.audio.path),
          zendkat: accepted,
        );
      }
    } finally {
      _open.remove(accepted.id);
    }
  } on Object {
    if (context.mounted) {
      showErrorSnackBar(
        messenger,
        l10n,
        l10n.d('Kon dit bestand niet openen.'),
      );
    }
  }
  return true;
}
