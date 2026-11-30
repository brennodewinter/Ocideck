import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../models/markdown_document.dart';
import '../../models/ociserve_intake.dart';
import '../../services/download_delivery.dart';
import '../../services/form/form_intake_context.dart';
import '../../services/form/form_intake_snapshot.dart';
import '../../services/form/form_submission_export.dart';
import '../../services/ociserve/ociserve_intake_respondent.dart';
import 'form_export_picker.dart';
import 'form_fill_view.dart';
import 'form_image_picker.dart';
import 'form_intake_error.dart';
import 'form_intake_invitation_dialog.dart';

class PublicIntakeFormPage extends StatefulWidget {
  const PublicIntakeFormPage({
    super.key,
    required this.invitation,
    this.clientFor,
  });

  final String invitation;
  final IntakeRespondentClient Function(String baseUrl)? clientFor;

  @override
  State<PublicIntakeFormPage> createState() => _PublicIntakeFormPageState();
}

class _PublicIntakeFormPageState extends State<PublicIntakeFormPage> {
  IntakeFormSnapshot? _snapshot;
  ({String body, String frontMatter, FormIntakeSession session})? _draft;
  FormSubmissionBuilt? _submission;
  int? _revision;
  bool _downloadFailed = false;

  void _openForm(String text, FormIntakeSession session) {
    final document = MarkdownDocument.parse(text);
    setState(() {
      _draft = (
        body: document.body,
        frontMatter: document.frontMatter,
        session: session,
      );
    });
  }

  void _showReceipt(FormSubmissionBuilt submission) {
    setState(() {
      _revision = _draft?.session.context.revision;
      _submission = submission;
      _draft = null;
    });
  }

  void _download(FormSubmissionBuilt submission) {
    String? offeredName;
    try {
      offeredName = deliverAsDownload([
        (name: submission.fileName, bytes: submission.bytes),
      ], bundleName: submission.fileName);
    } on Object {
      // The confirmed submission stays available for another download attempt.
    }
    setState(() => _downloadFailed = offeredName == null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Title(
      title:
          IntakeFormTranslation.displayTitle(_snapshot, l10n.languageCode) ??
          l10n.d('Formulier'),
      color: Theme.of(context).colorScheme.primary,
      child: Scaffold(body: SafeArea(child: _content(context))),
    );
  }

  Widget _content(BuildContext context) {
    if (_submission case final submission?) {
      return _receipt(context, submission);
    }

    final draft = _draft;
    if (draft == null) {
      return FormIntakeInvitationDialog(
        standalone: true,
        initialLink: widget.invitation,
        onOpenPath: (_) async {},
        onOpenText: _openForm,
        onSnapshotChanged: (snapshot) => setState(() => _snapshot = snapshot),
        clientFor:
            widget.clientFor ??
            (origin) => IntakeRespondentClient(baseUrl: origin),
      );
    }

    final l10n = context.l10n;
    return FormFillView(
      body: draft.body,
      translation: draft.session.translation,
      onChanged: (body, _) => setState(() {
        _draft = (
          body: body,
          frontMatter: draft.frontMatter,
          session: draft.session,
        );
      }),
      images: formImageSupportFor(
        projectPath: null,
        dialogTitle: l10n.d('Kies een afbeelding'),
        sessionImages: draft.session.images,
      ),
      export: formExportSupportFor(
        projectPath: null,
        frontMatter: draft.frontMatter,
        pickTitle: l10n.d('Kies het formulier zoals je het kreeg'),
        saveTitle: l10n.d('Inzending opslaan'),
        intakeSession: draft.session,
        intakeClientFor: widget.clientFor,
      ),
      onSubmitted: _showReceipt,
    );
  }

  Widget _receipt(BuildContext context, FormSubmissionBuilt submission) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                liveRegion: true,
                child: Text(
                  l10n.d('Inzending verstuurd'),
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              if (_revision case final revision?) ...[
                const SizedBox(height: 8),
                SelectableText(
                  l10n
                      .d('Verstuurd als revisie {n}.')
                      .replaceAll('{n}', '$revision'),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                l10n.d(
                  'Het zipbestand bevat je ingevulde formulier en eventuele foto’s.',
                ),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _download(submission),
                icon: const Icon(Icons.download_outlined),
                label: Text(l10n.d('Download mijn inzending (.zip)')),
              ),
              if (_downloadFailed) ...[
                const SizedBox(height: 12),
                CopyableIntakeError(
                  message: l10n.d('De inzending kon niet worden opgeslagen.'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
