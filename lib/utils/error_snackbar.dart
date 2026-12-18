import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';

/// Voor InputDecoration.error. Een geldig veld houdt geen ruimte vrij.
Widget? copyableFieldError(String? message) => message == null
    ? null
    : Builder(
        builder: (context) => CopyableMessage(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      );

/// Een kopieerbaar bericht voor foutpanelen en meldingen mét een andere
/// actie. De knop hoort bij de tekst, dus herstel, opnieuw proberen en
/// openen blijven beschikbaar. Deel alleen de al getoonde gebruikersmelding.
class CopyableMessage extends StatefulWidget {
  const CopyableMessage(
    this.message, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.copyLabel,
  });

  final String message;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// Als er ruimte is voor een uitgeschreven knop, bijvoorbeeld bij een
  /// formulierfout. Anders volstaat een pictogram met toegankelijke naam.
  final String? copyLabel;

  @override
  State<CopyableMessage> createState() => _CopyableMessageState();
}

class _CopyableMessageState extends State<CopyableMessage> {
  bool? _copied;

  @override
  void didUpdateWidget(CopyableMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.message != oldWidget.message) _copied = null;
  }

  Future<void> _copy() async {
    final message = widget.message;
    bool copied;
    try {
      await Clipboard.setData(ClipboardData(text: message));
      copied = true;
    } on Exception {
      copied = false;
    }
    if (!mounted || widget.message != message) return;
    setState(() => _copied = copied);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = SelectionArea(
      child: Text(
        widget.message,
        style: widget.style,
        textAlign: widget.textAlign,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
      ),
    );
    final foreground = DefaultTextStyle.of(context).style.color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.copyLabel case final label?) ...[
          text,
          TextButton.icon(
            onPressed: _copy,
            style: TextButton.styleFrom(foregroundColor: foreground),
            icon: const Icon(Icons.copy_outlined),
            label: Text(label),
          ),
        ] else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: text),
              IconButton(
                tooltip: l10n.d('Kopiëren'),
                icon: const Icon(Icons.copy_outlined),
                color: foreground,
                iconSize: 18,
                onPressed: _copy,
              ),
            ],
          ),
        if (_copied case final copied?)
          Semantics(
            liveRegion: true,
            child: Text(
              copied ? l10n.d('Gekopieerd') : l10n.d('Kopiëren mislukt.'),
            ),
          ),
      ],
    );
  }
}

/// Show a snackbar whose text the user can COPY: a **Kopiëren (Copy)** action
/// puts the exact text on the clipboard — so a URL, path, git result or error
/// can be forwarded without retyping it. Pass the [messenger] the caller
/// already holds (captured before an await, or `ScaffoldMessenger.of(context)`),
/// so it is safe after async gaps.
void showCopyableSnackBar(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  String message, {
  Duration duration = const Duration(seconds: 5),
}) {
  messenger.showSnackBar(
    SnackBar(
      content: CopyableMessage(message, copyLabel: l10n.d('Kopiëren')),
      duration: duration,
      persist: false,
    ),
  );
}

/// Show a snackbar with ONE action button that still dismisses itself.
/// Replaces whatever snackbar is currently showing. The `persist: false` is
/// load-bearing: without it a SnackBar with an action stays up forever, and
/// SnackBarTheme offers no duration to lean on — that was #2149.
void showActionSnackBar(
  ScaffoldMessengerState messenger,
  String message,
  String actionLabel,
  VoidCallback onAction, {
  Duration duration = const Duration(seconds: 4),
  Color? backgroundColor,
  Color? actionTextColor,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: CopyableMessage(message),
        backgroundColor: backgroundColor,
        duration: duration,
        persist: false,
        action: SnackBarAction(
          label: actionLabel,
          textColor: actionTextColor,
          onPressed: onAction,
        ),
      ),
    );
}

/// Show an error message the user can COPY — [showCopyableSnackBar] with a
/// longer dwell so there is time to read and copy a failure.
void showErrorSnackBar(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  String message,
) => showCopyableSnackBar(
  messenger,
  l10n,
  message,
  duration: const Duration(seconds: 8),
);
