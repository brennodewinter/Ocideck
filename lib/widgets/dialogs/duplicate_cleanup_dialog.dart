import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../utils/error_snackbar.dart';
import '../../l10n/app_localizations.dart';
import '../../platform/platform_features.dart';
import '../../services/trash_service.dart';
import '../../state/settings_provider.dart';
import '../../state/tabs_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_path.dart';
import '../../utils/log.dart';
import '../duplicate_badges.dart';
import '../resizable_dialog_box.dart';

/// Eén stel byte-identieke kopieën van dezelfde presentatie.
class CleanupGroup {
  final String title;
  final List<String> paths;

  const CleanupGroup({required this.title, required this.paths});
}

/// Zet groepen identieke kopieën naast elkaar (vindplaats + wijzigingsdatum)
/// en verplaatst overbodige naar de prullenbak. Voor Windows-netwerkpaden
/// bevestigt de gebruiker de bestanden die permanent worden verwijderd.
/// De laatste kopie en bestanden in open tabbladen blijven beschermd.
///
/// Geeft true terug wanneer er iets is verplaatst (de aanroeper kan dan
/// bijvoorbeeld opnieuw scannen).
class DuplicateCleanupDialog extends ConsumerStatefulWidget {
  final List<CleanupGroup> groups;
  final String? homeDir;

  /// Injecteerbaar voor tests, zodat die niet naar de echte prullenbak
  /// van de ontwikkelaar schrijven.
  final TrashService? trashService;

  const DuplicateCleanupDialog({
    super.key,
    required this.groups,
    required this.homeDir,
    this.trashService,
  });

  static Future<bool> show(
    BuildContext context, {
    required List<CleanupGroup> groups,
    required String? homeDir,
  }) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => DuplicateCleanupDialog(groups: groups, homeDir: homeDir),
    );
    return changed ?? false;
  }

  @override
  ConsumerState<DuplicateCleanupDialog> createState() =>
      _DuplicateCleanupDialogState();
}

class _DuplicateCleanupDialogState
    extends ConsumerState<DuplicateCleanupDialog> {
  late final TrashService _trash = widget.trashService ?? TrashService();
  final Map<String, DateTime?> _modified = {};
  final Set<String> _removed = {};
  final Set<String> _busy = {};
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _loadDates();
  }

  Future<void> _loadDates() async {
    for (final group in widget.groups) {
      for (final path in group.paths) {
        try {
          _modified[path] = (await File(path).stat()).modified;
        } catch (e) {
          logWarning('DuplicateCleanupDialog: stat failed', e);
        }
      }
    }
    if (mounted) setState(() {});
  }

  /// Paden die nu in een tabblad openstaan: die kopieën blijven met rust.
  ///
  /// Gebruikt [TabInfo.openFilePath] (soort-agnostisch) in plaats van
  /// `deckNotifier` — een documenttabblad ertussen gooide anders een
  /// `StateError` (#1661).
  Set<String> _openPaths() {
    return {for (final tab in ref.read(tabsProvider).tabs) ?tab.openFilePath};
  }

  Future<List<String>?> _confirmNetworkDeletion(String path) async {
    final targets = _trash.permanentDeleteTargets(path);
    if (targets.isEmpty) return null;
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.d('Verwijderen')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(path),
              for (final sidecar in targets.skip(1))
                Text(p.windows.basename(sidecar)),
              const SizedBox(height: 12),
              Text(
                l10n.d(
                  'Het bestand wordt permanent van schijf verwijderd. Deze actie kan niet ongedaan worden gemaakt.',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.d('Verwijderen')),
          ),
        ],
      ),
    );
    return confirmed == true ? targets : null;
  }

  bool _samePath(String path, String other) {
    if (path == other) return true;
    if (!_trash.canPermanentlyDelete(path)) return false;
    final key = TrashService.networkDeckKey(path);
    return key != null && key == TrashService.networkDeckKey(other);
  }

  bool _isOpen(String path, Set<String> openPaths) =>
      openPaths.any((other) => _samePath(path, other));

  Iterable<String> _otherCopies(String path, List<String> groupPaths) =>
      groupPaths.where(
        (other) =>
            !_samePath(path, other) &&
            !_removed.any((removed) => _samePath(other, removed)) &&
            !_busy.any((busy) => _samePath(other, busy)),
      );

  bool _hasOtherCopy(String path, List<String> groupPaths) =>
      _otherCopies(path, groupPaths).isNotEmpty;

  Future<void> _remove(String path, List<String> groupPaths) async {
    final permanent = _trash.canPermanentlyDelete(path);
    final targets = permanent ? await _confirmNetworkDeletion(path) : null;
    if (!mounted || (permanent && targets == null)) return;
    if (_isOpen(path, _openPaths()) || !_hasOtherCopy(path, groupPaths)) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(path));
    final ok = targets == null
        ? await _trash.moveToTrash(path)
        : await _deleteVerifiedNetworkCopy(path, targets, groupPaths);
    if (!mounted) return;
    setState(() {
      _busy.remove(path);
      if (ok) {
        _removed.add(path);
        _changed = true;
      }
    });
    if (ok) {
      await ref.read(settingsProvider.notifier).removeRecentFile(path);
      if (!mounted || permanent) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${l10n.d('Naar de prullenbak verplaatst:')} '
            '${displayFolder(path, homeDir: widget.homeDir, osHome: osHomeDirectory)}',
          ),
        ),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: CopyableMessage(
            permanent
                ? l10n.d('Verwijderen is niet gelukt. Probeer het opnieuw.')
                : l10n.d('Kon niet naar de prullenbak verplaatsen.'),
          ),
        ),
      );
    }
  }

  Future<bool> _deleteVerifiedNetworkCopy(
    String path,
    List<String> targets,
    List<String> groupPaths,
  ) async {
    final survivor = await _trash.findSurvivingCopy(
      path,
      _otherCopies(path, groupPaths).toList(),
    );
    if (!mounted || survivor == null || _isOpen(path, _openPaths())) {
      return false;
    }
    if (!_otherCopies(path, groupPaths).contains(survivor)) return false;
    return _trash.permanentlyDeleteNetworkDeck(path, targets);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final openPaths = _openPaths();
    final groups = [
      for (final group in widget.groups)
        (
          title: group.title,
          paths: group.paths.where((path) => !_removed.contains(path)).toList(),
        ),
    ].where((group) => group.paths.isNotEmpty).toList();

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.cleaning_services_outlined, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(l10n.d('Dubbele presentaties opruimen'))),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      content: ResizableDialogBox(
        initialWidth: 640,
        height: 420,
        builder: (context, handle) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Opgeruimde groepen blijven zichtbaar met hun overgebleven kopie
            // (uitgegrijsd): dat bevestigt wat er is gebeurd en wat er staat.
            Expanded(
              child: groups.isEmpty
                  ? Center(
                      child: Text(
                        l10n.d('Geen dubbele presentaties gevonden.'),
                        style: TextStyle(
                          color: AppTheme.slate500,
                          fontSize: 13,
                        ),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final group in groups)
                          _groupSection(
                            l10n,
                            group.title,
                            group.paths,
                            openPaths,
                          ),
                      ],
                    ),
            ),
            Align(alignment: Alignment.centerRight, child: handle),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _changed),
          child: Text(l10n.t('close')),
        ),
      ],
    );
  }

  Widget _groupSection(
    AppLocalizations l10n,
    String title,
    List<String> paths,
    Set<String> openPaths,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.copy_outlined, size: 14, color: AppTheme.accentFg),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$title  ·  ${paths.length} × ${l10n.d('Identieke kopieën').toLowerCase()}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final path in paths) _pathRow(l10n, path, paths, openPaths),
        ],
      ),
    );
  }

  Widget _pathRow(
    AppLocalizations l10n,
    String path,
    List<String> groupPaths,
    Set<String> openPaths,
  ) {
    final isLast = !_hasOtherCopy(path, groupPaths);
    final isOpen = _isOpen(path, openPaths);
    final date = formatModifiedDate(_modified[path]);
    final String? blockReason = isLast
        ? l10n.d('Laatste kopie blijft behouden')
        : (isOpen ? l10n.d('Nog geopend in een tabblad') : null);

    return Padding(
      padding: const EdgeInsets.only(left: 20, bottom: 2),
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: path,
              waitDuration: const Duration(milliseconds: 400),
              child: Text(
                '${displayFolder(path, homeDir: widget.homeDir, osHome: osHomeDirectory)}'
                '  ·  ${p.basename(path)}${date.isEmpty ? '' : '  ·  $date'}',
                style: TextStyle(fontSize: 12, color: AppTheme.slate600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (_busy.contains(path))
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            IconButton(
              tooltip:
                  blockReason ??
                  (_trash.canPermanentlyDelete(path)
                      ? l10n.d('Verwijderen')
                      : l10n.d('Naar prullenbak')),
              icon: const Icon(Icons.delete_outline, size: 18),
              visualDensity: VisualDensity.compact,
              color: blockReason == null
                  ? AppTheme.slate600
                  : AppTheme.slate200,
              onPressed: blockReason == null
                  ? () => _remove(path, groupPaths)
                  : null,
            ),
        ],
      ),
    );
  }
}
