import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../models/markdown_document.dart';
import '../../platform/platform_features.dart';
import '../../state/deck_provider.dart';
import '../../state/document_provider.dart';
import '../../state/ociserve_edit.dart';
import '../../state/save_progress_provider.dart';
import '../../state/tabs_provider.dart';
import '../../utils/error_snackbar.dart';
import 'ociserve_conflict.dart';
import 'ociserve_file_actions.dart';

String ociServeSaveLabel(AppLocalizations l10n, OciServeEdit file) =>
    file.canWrite
    ? l10n.d('Opslaan in OciServe')
    : file.unsupported
    ? l10n.d('Dit bestandsformaat kan niet veilig worden teruggeschreven.')
    : l10n.d('U hebt geen schrijfrechten voor dit bestand.');

/// Ook documenten hebben op web een zichtbare opslagknop nodig. De naam van
/// de bron blijft zichtbaar als de editor de inhoud heeft geconverteerd.
class OciServeFileBar extends ConsumerWidget {
  const OciServeFileBar({super.key, required this.file, required this.save});

  final OciServeEdit file;
  final VoidCallback save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final label = ociServeSaveLabel(l10n, file);
    final saving = ref.watch(saveProgressProvider) != null;
    return Material(
      color: colors.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            if (file.filesUri case final files?)
              _OciServeLinks(file: file, files: files)
            else
              Icon(Icons.cloud_outlined, size: 18, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(child: _FileTitle(file: file)),
            if (file.shareUri != null) _ShareButton(file: file),
            const SizedBox(width: 6),
            Flexible(
              child: Tooltip(
                message: label,
                child: TextButton.icon(
                  key: const Key('ociserve-save'),
                  onPressed: file.canWrite && !saving ? save : null,
                  icon: file.busy
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          file.canWrite
                              ? Icons.save_outlined
                              : Icons.lock_outline,
                          size: 18,
                        ),
                  label: Text(
                    file.canWrite ? label : l10n.d('Alleen-lezen'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileTitle extends ConsumerWidget {
  const _FileTitle({required this.file});

  final OciServeEdit file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final deck = ref.watch(deckProvider);
    final document = ref.watch(documentProvider);
    final deckOutside =
        deck.isOpen && deck.isDirty && !file.editFits(deck: deck.deck);
    final documentOutside =
        document.isOpen &&
        document.isDirty &&
        !file.editFits(document: document.document);
    final outside = file.limited && (deckOutside || documentOutside);
    final status = !file.canWrite
        ? null
        : file.limited
        ? l10n.d('Beperkt bewerkbaar')
        : l10n.d('Bewerkbaar');
    final detail = outside
        ? l10n.d(
            'Deze bewerking valt buiten wat veilig kan worden teruggeschreven. De tekst blijft staan.',
          )
        : file.limited
        ? l10n.d(
            'U kunt bestaande tekst of cellen vervangen. Een extra dia of rij wordt niet teruggeschreven.',
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Tooltip(
          message: file.name,
          child: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (status != null)
          Text(
            detail == null ? status : '$status. $detail',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: outside ? colors.error : colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

final _keikoLink = FutureProvider.autoDispose.family<Uri?, OciServeEdit>(
  (ref, file) => file.keikoUri(),
);

class _OciServeLinks extends ConsumerWidget {
  const _OciServeLinks({required this.file, required this.files});

  final OciServeEdit file;
  final Uri files;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final admin = isWebPlatform
        ? ref.watch(_keikoLink(file)).asData?.value
        : null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: const Key('ociserve-files'),
          tooltip: l10n.d('Bestanden'),
          icon: const Icon(Icons.folder_open_outlined, size: 20),
          onPressed: () => _open(context, files),
        ),
        if (admin != null)
          IconButton(
            key: const Key('ociserve-keiko'),
            tooltip: l10n.d('Beheer in Keiko (nieuw tabblad)'),
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
            onPressed: () => _open(context, admin),
          ),
      ],
    );
  }

  Future<void> _open(BuildContext context, Uri uri) async {
    try {
      if (await launchUrl(uri, webOnlyWindowName: '_blank')) return;
    } on Exception {
      // Laat de editor en eventuele wijzigingen open.
    }
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        context.l10n,
        context.l10n.d('De actie is niet gelukt. Probeer het opnieuw.'),
      );
    }
  }
}

class _ShareButton extends ConsumerWidget {
  const _ShareButton({required this.file});

  final OciServeEdit file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = context.l10n.d('Laatst opgeslagen versie delen');
    void share() {
      if (identical(ref.read(tabsProvider).current?.serverFile, file)) {
        shareOciServeCurrent(context, ref);
      }
    }

    const icon = Icon(Icons.share_outlined, size: 18);
    const key = Key('ociserve-share');
    if (MediaQuery.sizeOf(context).width < 700) {
      return IconButton(
        key: key,
        tooltip: label,
        onPressed: file.busy ? null : share,
        icon: icon,
      );
    }
    return Flexible(
      child: Tooltip(
        message: label,
        child: TextButton.icon(
          key: key,
          onPressed: file.busy ? null : share,
          icon: icon,
          label: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

/// Houd de notifier en versie van díé tab vast, ook wanneer iemand intussen
/// een ander tabblad kiest. Pas na bevestiging door OciServe vervalt de stip.
Future<bool> saveOciServeFile(
  BuildContext context,
  WidgetRef ref,
  OciServeEdit file, {
  DeckNotifier? deck,
  DocumentNotifier? document,
  MarkdownDocument? patched,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  bool fail(String message) {
    if (messenger.mounted) showErrorSnackBar(messenger, l10n, message);
    return false;
  }

  if (!file.canWrite) return fail(ociServeSaveLabel(l10n, file));
  final progress = ref.read(saveProgressProvider.notifier);
  if (file.busy || progress.state != null) return false;
  final tabs = ref.read(tabsProvider.notifier);
  final tab = tabs.currentState.tabs
      .where((tab) => identical(tab.serverFile, file))
      .firstOrNull;
  bool pendingDraft() =>
      tab?.deckNotifierOrNull != null &&
      tab!.editorNotifier.mounted &&
      tab.editorNotifier.currentState.hasMarkdownDraft;
  if (pendingDraft()) return fail(l10n.d('Niet-toegepaste wijzigingen'));
  final presentation = deck?.currentState;
  final doc = document?.currentState;
  if (!(presentation?.isDirty ?? doc?.isDirty ?? false)) return true;

  bool stillOpen() => deck != null
      ? deck.mounted && identical(deck.serverFile, file)
      : document != null &&
            document.mounted &&
            identical(document.serverFile, file);

  file.busy = true;
  progress.state = SaveTarget.ociServe;
  try {
    final bytes = await file.encode(
      ref.read(fileServiceProvider),
      deck: presentation?.deck,
      document: patched,
    );
    if (!stillOpen()) return false;
    if (bytes == null) {
      return fail(
        l10n.d('Dit bestandsformaat kan niet veilig worden teruggeschreven.'),
      );
    }
    final status = await file.replace(bytes);
    if (!stillOpen()) return false;
    if (status != 204) {
      final recoverable =
          file.source != null &&
          (status == 0 || status == 401 || status == 409 || status == 412);
      final recovery = recoverable && context.mounted
          ? await resolveOciServeSave(
              context: context,
              file: file,
              status: status,
              sent: bytes,
              deck: deck,
              document: document,
            )
          : OciServeRecovery.abandoned;
      if (!stillOpen()) return false;
      if (recovery == OciServeRecovery.loaded) {
        if (messenger.mounted) {
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                l10n.d('De actuele serverversie staat in dit tabblad.'),
              ),
            ),
          );
        }
        return true;
      }
      if (recovery != OciServeRecovery.stored) {
        if (!file.canWrite) refreshServerTab(tabs);
        return fail(switch (status) {
          401 => l10n.d('Meld u opnieuw aan bij OciServe.'),
          403 ||
          404 ||
          410 => l10n.d('U hebt geen schrijfrechten voor dit bestand.'),
          409 || 412 => l10n.d(
            'Dit bestand is gewijzigd in OciServe. Uw wijzigingen zijn niet opgeslagen.',
          ),
          415 || 422 => l10n.d(
            'Dit bestandsformaat kan niet veilig worden teruggeschreven.',
          ),
          _ => l10n.d('Opslaan in OciServe is mislukt.'),
        });
      }
    }
    final bool saved;
    if (deck != null && presentation != null) {
      saved =
          deck.markBrowserSaved(presentation.deck!, presentation.revision) &&
          !pendingDraft();
    } else {
      document!.flushPendingVisualEdit();
      final current = document.currentState;
      if (current.revision == doc!.revision &&
          identical(current.document, doc.document)) {
        document.replaceSource(patched!.source);
      }
      document.markSaved(writtenSource: patched!.source);
      saved = !document.currentState.isDirty;
    }
    if (!saved) {
      return fail(
        l10n.d(
          'Tijdens het opslaan zijn er nieuwe wijzigingen gemaakt. Sla opnieuw op.',
        ),
      );
    }
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.d('Opgeslagen in OciServe.'))),
      );
    }
    return true;
  } on FormatException {
    return fail(
      l10n.d('Dit bestandsformaat kan niet veilig worden teruggeschreven.'),
    );
  } on Exception {
    return fail(l10n.d('Opslaan in OciServe is mislukt.'));
  } finally {
    file.busy = false;
    if (progress.mounted) progress.state = null;
  }
}
