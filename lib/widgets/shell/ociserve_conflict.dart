import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../services/document_integrity.dart';
import '../../services/file/ociserve_outcome.dart';
import '../../services/file_service.dart';
import '../../services/markdown_service.dart';
import '../../state/deck_provider.dart';
import '../../state/document_provider.dart';
import '../../state/ociserve_edit.dart';
import '../../utils/error_snackbar.dart';

enum _Choice { cancel, mine, server }

bool _textual(String name) {
  final ext = name.split('.').last.toLowerCase();
  return ext == 'md' || ext == 'markdown' || ext == 'txt';
}

/// [stored]: de verzonden revisie staat op de server.
/// [loaded]: dit tabblad toont de serverversie; er is niets geschreven.
enum OciServeRecovery { abandoned, stored, loaded }

/// Na een conflict, een verlopen sessie of een verloren antwoord. Er gaat
/// geen tweede schrijfactie de deur uit zonder een knop in deze dialoog.
Future<OciServeRecovery> resolveOciServeSave({
  required BuildContext context,
  required OciServeEdit file,
  required int status,
  required Uint8List sent,
  DeckNotifier? deck,
  DocumentNotifier? document,
}) async {
  final source = file.source;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  void tell(String message) {
    if (messenger.mounted) showErrorSnackBar(messenger, l10n, message);
  }

  if (source == null) return OciServeRecovery.abandoned;
  if (status == 0 && file.saveUnconfirmed) {
    final check = await _ask(
      context,
      l10n.d('Opslaan is nog niet bevestigd.'),
      l10n.d('Controleren'),
    );
    if (!check || !context.mounted) return OciServeRecovery.abandoned;
    final outcome = await source.reconcile();
    if (!context.mounted) return OciServeRecovery.abandoned;
    switch (outcome) {
      case OciServeReconcile.confirmed:
        tell(l10n.d('De verzonden versie staat op de server.'));
        return OciServeRecovery.stored;
      case OciServeReconcile.unchanged:
        final again = await _ask(
          context,
          l10n.d('De server heeft deze versie nog niet.'),
          l10n.d('Opnieuw opslaan'),
        );
        if (!again || !context.mounted) return OciServeRecovery.abandoned;
        final retry = await source.save(sent, confirmRetry: true);
        return retry == 204
            ? OciServeRecovery.stored
            : OciServeRecovery.abandoned;
      case OciServeReconcile.conflict:
        final snap = await source.inspect();
        if (!context.mounted) return OciServeRecovery.abandoned;
        return _choose(
          context,
          source,
          sent,
          snap,
          deck: deck,
          document: document,
        );
      case OciServeReconcile.unavailable:
        tell(
          l10n.d(
            'Dezelfde identiteit is niet vastgesteld. Terugschrijven blijft geblokkeerd.',
          ),
        );
        return OciServeRecovery.abandoned;
    }
  }
  if (status == 401) {
    final login = source.uri.resolve('/files/');
    final go = await _ask(
      context,
      l10n.d('Meld u opnieuw aan bij OciServe.'),
      l10n.d('Opnieuw aanmelden'),
    );
    if (!go || !context.mounted) return OciServeRecovery.abandoned;
    try {
      await launchUrl(login, webOnlyWindowName: '_blank');
    } on Exception {
      if (!context.mounted) return OciServeRecovery.abandoned;
      tell(l10n.d('De actie is niet gelukt. Probeer het opnieuw.'));
      return OciServeRecovery.abandoned;
    }
    if (!context.mounted) return OciServeRecovery.abandoned;
    final ready = await _ask(
      context,
      l10n.d('Meld u opnieuw aan bij OciServe.'),
      l10n.d('Sessie controleren'),
    );
    if (!ready || !context.mounted) return OciServeRecovery.abandoned;
  }
  final snap = await source.inspect();
  if (!context.mounted) return OciServeRecovery.abandoned;
  final identity = await source.identityMatches(snap);
  if (!context.mounted) return OciServeRecovery.abandoned;
  if (!identity || snap.status != 200 || snap.bytes == null) {
    tell(
      l10n.d(
        'Dezelfde identiteit is niet vastgesteld. Terugschrijven blijft geblokkeerd.',
      ),
    );
    return OciServeRecovery.abandoned;
  }
  if (DocumentIntegrity.hashBytes(snap.bytes!) ==
      DocumentIntegrity.hashBytes(sent)) {
    return source.adoptSnapshot(snap, identityConfirmed: true)
        ? OciServeRecovery.stored
        : OciServeRecovery.abandoned;
  }
  return _choose(context, source, sent, snap, deck: deck, document: document);
}

Future<OciServeRecovery> _choose(
  BuildContext context,
  OciServeFileSource source,
  Uint8List sent,
  OciServeSnapshot shown, {
  DeckNotifier? deck,
  DocumentNotifier? document,
}) async {
  final l10n = context.l10n;
  final server = shown.bytes;
  if (server == null || !context.mounted) return OciServeRecovery.abandoned;
  final localText = _textual(source.name ?? '') ? _text(sent) : null;
  final serverText = localText == null ? null : _text(server);
  final choice = await showDialog<_Choice>(
    context: context,
    builder: (context) => _ConflictDialog(
      localText: localText,
      serverText: serverText,
      byteNote: localText == null || serverText == null,
    ),
  );
  if (choice == null || choice == _Choice.cancel || !context.mounted) {
    return OciServeRecovery.abandoned;
  }
  final fresh = await source.inspect();
  if (fresh.etag != shown.etag || fresh.bytes == null) {
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        l10n,
        l10n.d(
          'Dit bestand is gewijzigd in OciServe. Uw wijzigingen zijn niet opgeslagen.',
        ),
      );
    }
    return OciServeRecovery.abandoned;
  }
  if (choice == _Choice.server) {
    // Eerst de editor. Lukt dat niet, dan blijft de oude versie staan en
    // schrijft een volgende opslag niet over de server heen.
    if (!_replaceLocal(fresh.bytes!, deck: deck, document: document)) {
      return OciServeRecovery.abandoned;
    }
    source.adoptSnapshot(fresh, identityConfirmed: true);
    return OciServeRecovery.loaded;
  }
  if (!source.adoptSnapshot(fresh, identityConfirmed: true)) {
    return OciServeRecovery.abandoned;
  }
  return await source.save(sent, confirmRetry: true) == 204
      ? OciServeRecovery.stored
      : OciServeRecovery.abandoned;
}

bool _replaceLocal(
  Uint8List bytes, {
  DeckNotifier? deck,
  DocumentNotifier? document,
}) {
  final text = _text(bytes);
  if (text == null) return false;
  if (document != null && document.mounted) {
    document.replaceSource(text);
    document.markSaved(writtenSource: text);
    return !document.currentState.isDirty;
  }
  if (deck == null || !deck.mounted) return false;
  final parsed = MarkdownService().parseDeck(text);
  if (parsed == null) return false;
  deck.adoptServerDeck(parsed);
  return true;
}

String? _text(Uint8List bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return null;
  }
}

/// Opent de bestaande aanmeldpagina van dezelfde installatie en wacht tot
/// de gebruiker zegt dat die ronde klaar is. Eén hervatting, geen token in
/// de adresbalk.
Future<bool> promptOciServeLogin(BuildContext context, Uri filesPage) async {
  final l10n = context.l10n;
  final start = await _ask(
    context,
    l10n.d('Meld u opnieuw aan bij OciServe.'),
    l10n.d('Opnieuw aanmelden'),
  );
  if (!start || !context.mounted) return false;
  try {
    await launchUrl(filesPage, webOnlyWindowName: '_blank');
  } on Exception {
    return false;
  }
  if (!context.mounted) return false;
  return _ask(
    context,
    l10n.d('Meld u opnieuw aan bij OciServe.'),
    l10n.d('Opnieuw openen'),
  );
}

Future<bool> _ask(BuildContext context, String message, String action) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.t('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.l10n.d(action)),
        ),
      ],
    ),
  );
  return result ?? false;
}

class _ConflictDialog extends StatelessWidget {
  const _ConflictDialog({
    required this.localText,
    required this.serverText,
    required this.byteNote,
  });

  final String? localText;
  final String? serverText;
  final bool byteNote;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final diff = localText != null && serverText != null
        ? boundedLineDiff(localText!, serverText!)
        : null;
    return AlertDialog(
      title: Text(l10n.d('Actuele versie bekijken')),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Text(
            byteNote
                ? l10n.d(
                    'De serverversie verschilt. Uw bewerking blijft staan tot u kiest.',
                  )
                : diff?.join('\n') ??
                      '${l10n.d('Uw tekst')}\n$localText\n\n${l10n.d('Versie op de server')}\n$serverText',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, _Choice.cancel),
          child: Text(l10n.t('cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _Choice.server),
          child: Text(l10n.d('Serverversie laden')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _Choice.mine),
          child: Text(l10n.d('Mijn versie bewaren')),
        ),
      ],
    );
  }
}
