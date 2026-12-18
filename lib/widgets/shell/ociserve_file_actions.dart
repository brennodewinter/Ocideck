import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ociserve_file_contract/ociserve_file_contract.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../l10n/app_localizations.dart';
import '../../models/ociserve_file_origin.dart';
import '../../services/ociserve/ociserve_gateway.dart';
import '../../state/ociserve_provider.dart';
import '../../state/tabs_provider.dart';
import '../../state/ociserve_edit.dart';
import '../../utils/error_snackbar.dart';
import '../dialogs/ociserve_file_browser.dart';
import '../dialogs/ociserve_file_shares.dart';
import 'open_failure_message.dart';

bool isOciServeShareUrl(String raw) {
  final uri = Uri.tryParse(raw.trim());
  return uri != null && FileShareLink.resembles(uri);
}

Future<void> openOciServeFiles(BuildContext context, WidgetRef ref) async {
  final selection = await OciServeFileBrowser.show(context);
  if (selection != null && context.mounted) {
    await _openOciServeSelection(context, ref, selection);
  }
}

Future<void> _openOciServeSelection(
  BuildContext context,
  WidgetRef ref,
  OciServeFileSelection selection,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final file = OciServeEdit.open(
    selection.entry.name,
    selection.bytes,
    write: selection.origin.publicShare ? null : selection.save,
  );
  final result = await ref
      .read(tabsProvider.notifier)
      .openDeckFromBytes(
        selection.bytes,
        selection.entry.name,
        serverFile: file,
      );
  if (!context.mounted) return;
  if (result == OpenResult.opened) {
    for (final tab in ref.read(tabsProvider).tabs) {
      if (identical(tab.serverFile, file)) {
        tab.ociServeOrigin = selection.origin;
      }
    }
  } else {
    if (result == OpenResult.unreadable ||
        result == OpenResult.notAPresentation) {
      showErrorSnackBar(
        messenger,
        l10n,
        openFailureMessage(l10n, ref.read(openFailureProvider)),
      );
    }
  }
}

/// Resolved before media probes, proxy fallback, URL persistence or generic
/// error logging. A malformed capability link must never reach those paths.
Future<bool> tryOpenOciServeShare(
  BuildContext context,
  WidgetRef ref,
  String raw,
) async {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !FileShareLink.resembles(uri)) return false;
  try {
    final link = FileShareLink.parse(raw);
    // Only a previously and explicitly trusted server can opt into private
    // DNS. Trust never follows the signed-in account to an unrelated origin.
    final settings = ref.read(ociServeProvider).settings;
    final trusted =
        settings.trustedInternal &&
        settings.isConfigured &&
        Uri.parse(settings.normalizedBaseUrl).origin == link.origin.origin;
    final client = OciServePublicFiles(link, trustedInternal: trusted);
    final selection = await OciServeFileBrowser.show(
      context,
      publicFiles: client,
    );
    if (selection != null && context.mounted) {
      await _openOciServeSelection(context, ref, selection);
    }
  } catch (e) {
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        context.l10n,
        ociServeFileError(context, e),
      );
    }
  }
  return true;
}

bool canShareOciServeCatalog(WidgetRef ref, OciServeFileOrigin? origin) {
  if (origin == null || !origin.canShare) return false;
  final session = ref.read(ociServeProvider);
  return session.authenticated &&
      origin.sharing?.accountId == session.account?.id &&
      session.settings.isConfigured &&
      Uri.parse(session.settings.normalizedBaseUrl).origin ==
          Uri.parse(origin.server).origin &&
      session.memberships.any(
        (m) => m.organizationId == origin.organizationId && m.canShareFiles,
      );
}

Future<void> shareOciServeCurrent(BuildContext context, WidgetRef ref) async {
  final tab = ref.read(tabsProvider).current;
  final file = tab?.serverFile;
  final uri = file?.shareUri;
  if (uri != null) {
    if (file!.busy) return;
    // Open direct tijdens de klik, zonder eerst iets op te slaan. De
    // weblauncher gebruikt noopener en noreferrer voor het nieuwe tabblad.
    try {
      if (await launchUrl(uri, webOnlyWindowName: '_blank')) return;
    } on Exception {
      // De melding bevat geen bronadres of sessiegegevens.
    }
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        context.l10n,
        context.l10n.d('Delen is niet gelukt. Probeer het opnieuw.'),
      );
    }
    return;
  }
  final origin = tab?.ociServeOrigin;
  if (origin == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: CopyableMessage(
          context.l10n.d(
            'Delen vereist een gepubliceerd OciServe-bestand. Sla een lokaal bestand eerst bewust op bij de organisatie en open het via OciServe.',
          ),
        ),
      ),
    );
    return;
  }
  if (!canShareOciServeCatalog(ref, origin)) {
    showErrorSnackBar(
      ScaffoldMessenger.of(context),
      context.l10n,
      origin.canShare
          ? context.l10n.d('Meld u aan bij de oorspronkelijke OciServe-server.')
          : context.l10n.d(
              'U hebt geen toegang tot deze bestanden of deze actie.',
            ),
    );
    return;
  }
  // The server pins the published version at create time. The dialog
  // explicitly distinguishes that snapshot from unpublished local edits.
  await OciServeFileShares.show(
    context,
    organizationId: origin.organizationId!,
    target: CatalogEntry(
      id: origin.fileId,
      name: origin.name,
      directory: false,
      etag: origin.etag,
      canShare: origin.canShare,
      canWrite: origin.canGrantWrite,
    ),
  );
}
