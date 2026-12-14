part of 'document_save_actions.dart';

final _pendingDocumentPaths = <String>{};

Future<bool> _saveAtChosenPath(
  BuildContext context,
  WidgetRef ref,
  DocumentNotifier notifier, {
  String? fileName,
  bool asCopy = false,
  String? sourceProjectPath,
}) async {
  final path = await ref
      .read(fileServiceProvider)
      .pickDocumentSavePath(
        fileName: fileName,
        initialDirectory: ref
            .read(settingsProvider)
            .startDirectoryFor(document: true),
      );
  if (path == null || !context.mounted || !notifier.mounted) return false;
  final target = await _documentPathIdentity(path);
  if (!context.mounted || !notifier.mounted) return false;
  final earlierClaims = _pendingDocumentPaths.toList();
  if (!_pendingDocumentPaths.add(target)) {
    return _saveDestinationMessage(context, _occupiedPathMessage(context));
  }
  try {
    final occupied =
        await _matchesClaim(target, earlierClaims) ||
        (context.mounted &&
            notifier.mounted &&
            await _destinationOpen(ref, notifier, target, asCopy: asCopy));
    if (!context.mounted || !notifier.mounted) return false;
    if (occupied) {
      return _saveDestinationMessage(context, _occupiedPathMessage(context));
    }
    final exists =
        await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.notFound;
    if (!context.mounted || !notifier.mounted) return false;
    if (exists && !await _confirmDocumentReplacement(context, path)) {
      return false;
    }
    if (!context.mounted || !notifier.mounted) return false;
    final opened = await _destinationOpen(
      ref,
      notifier,
      target,
      asCopy: asCopy,
    );
    if (!context.mounted || !notifier.mounted) return false;
    if (opened) {
      return _saveDestinationMessage(context, _occupiedPathMessage(context));
    }

    notifier.flushPendingVisualEdit();
    final state = notifier.currentState;
    final document = state.document;
    if (document == null) return false;
    final saved = await saveDocument(
      documentSourceForCopy(document, state),
      path,
      createNew: !exists,
      sourceProjectPath:
          sourceProjectPath ??
          state.projectPath ??
          (state.filePath == null ? null : p.dirname(state.filePath!)),
      transcriptAudioPath: state.pendingAudioPath,
    );
    if (!context.mounted || !notifier.mounted) return false;
    if (saved == null) {
      return _saveDestinationMessage(
        context,
        context.l10n.d('Het bestand kon niet worden opgeslagen.'),
      );
    }
    if (notifier.currentState.document?.source == document.source) {
      notifier.replaceSource(saved.source);
    }
    notifier.markSaved(
      filePath: path,
      savedFileHash: DocumentIntegrity.hashDocument(saved),
      writtenSource: saved.source,
    );
    final isCurrent = !notifier.currentState.isDirty;
    await ref
        .read(settingsProvider.notifier)
        .addRecentFile(path, kind: MarkdownKind.document);
    if (context.mounted) _warnIfAudioLinkMissed(context, state, saved);
    return isCurrent;
  } finally {
    _pendingDocumentPaths.remove(target);
  }
}

Future<String> _documentPathIdentity(String path) async {
  final absolute = p.canonicalize(path);
  try {
    return await File(absolute).resolveSymbolicLinks();
  } on FileSystemException {
    try {
      final parent = await Directory(
        p.dirname(absolute),
      ).resolveSymbolicLinks();
      return p.join(parent, p.basename(absolute));
    } on FileSystemException {
      return absolute;
    }
  }
}

Future<bool> _matchesClaim(String target, Iterable<String> paths) async {
  for (final path in paths) {
    if (p.equals(target, path)) return true;
    try {
      if (await FileSystemEntity.identical(target, path)) return true;
    } on FileSystemException {
      // Een doelnaam kan nog vrij zijn op schijf.
    }
  }
  return false;
}

Future<bool> _destinationOpen(
  WidgetRef ref,
  DocumentNotifier notifier,
  String target, {
  required bool asCopy,
}) async {
  final paths = [
    if (asCopy && notifier.currentState.filePath != null)
      notifier.currentState.filePath!,
    for (final tab in ref.read(tabsProvider).tabs)
      if (tab.openFilePath != null &&
          (asCopy || !identical(tab.documentNotifier, notifier)))
        tab.openFilePath!,
  ];
  final identities = await Future.wait(paths.map(_documentPathIdentity));
  return _matchesClaim(target, identities);
}

String _occupiedPathMessage(BuildContext context) => context.l10n.d(
  'Dit bestand is in gebruik in OciDeck. Kies een andere naam of map.',
);

bool _saveDestinationMessage(BuildContext context, String message) {
  showErrorSnackBar(ScaffoldMessenger.of(context), context.l10n, message);
  return false;
}

Future<bool> _confirmDocumentReplacement(
  BuildContext context,
  String path,
) async {
  final hash = await _readFileHash(path);
  if (hash == null || !context.mounted) return false;
  final l10n = context.l10n;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.d('Overschrijven')),
      content: Text(path),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l10n.d('Annuleren')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l10n.d('Overschrijven')),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  if (await _readFileHash(path) == hash) return true;
  if (!context.mounted) return false;
  return _saveDestinationMessage(
    context,
    l10n.d('Het bestand is ondertussen opnieuw gewijzigd; vergelijk opnieuw.'),
  );
}
