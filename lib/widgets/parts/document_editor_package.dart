part of '../document_editor_screen.dart';

Future<DocumentExportOutcome> _writeDocumentPackage(
  _DocumentEditorScreenState editor, {
  required bool Function() isCancelled,
}) async {
  final notifier = editor.ref.read(documentProvider.notifier);
  notifier.flushPendingVisualEdit();
  final state = notifier.currentState;
  final current = state.document;
  if (current == null) return const DocumentExportCancelled();
  final document = documentSourceForCopy(current, state);
  final settings = editor.ref.read(settingsProvider);
  final context = editor.context;
  final policy = ClassificationEnforcementPolicy.fromAppSettings(settings);
  if (!documentClassificationAllowed(context, policy.evaluate(document.tlp))) {
    return const DocumentExportCancelled();
  }

  final projectPath = _documentProjectPath(editor.ref);
  final title =
      document.fields['title'] ??
      state.suggestedName ??
      _documentTitle(document.body, state.filePath);
  final fileService = editor.ref.read(fileServiceProvider);
  final privacyBundle = await buildDocumentExportBundle(
    document.body,
    projectPath: projectPath,
    profile: PrivacyExportProfile.full,
    ownIdentity: OwnIdentity.fromLines(settings.privacyOwnIdentity),
    regions: settings.privacyRegions,
    disabledRules: settings.privacyDisabledRules,
    markdownService: editor.ref.read(markdownServiceProvider),
    title: title,
    tlp: document.tlp,
    fields: document.fields,
  );
  final privacy = PrivacyExportPolicy(gate: settings.privacyExportGate);
  if (!context.mounted ||
      isCancelled() ||
      !await confirmDocumentPrivacyExport(
        context,
        privacy.evaluate(privacyBundle.privacySummary),
      )) {
    return const DocumentExportCancelled();
  }
  if (!context.mounted || isCancelled()) return const DocumentExportCancelled();

  final String? target;
  if (deliversByDownload) {
    target = null;
  } else {
    final path = await fileService.pickDocumentPackageDestination(
      title,
      initialDirectory: projectPath,
    );
    if (path == null || !context.mounted || isCancelled()) {
      return const DocumentExportCancelled();
    }
    target = withExtension(path, documentPackageExtension);
    if (await sameDocumentExportFile(state.filePath, target)) {
      return const DocumentExportRefused(DocumentExportRefusal.sourceIsTarget);
    }
  }

  final bytes = await buildDocumentPackageBytes(
    document,
    title: title,
    projectPath: projectPath,
  );
  if (!context.mounted || isCancelled()) return const DocumentExportCancelled();
  if (target != null) {
    await writeBytesAtomic(File(target), bytes);
    return DocumentExportWritten(target);
  }
  final name = documentPackageFileName(title);
  final delivered = deliverAsDownload([
    (name: name, bytes: bytes),
  ], bundleName: name);
  return delivered == null
      ? const DocumentExportFailed()
      : DocumentExportWritten(delivered);
}
