import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class CopyableIntakeError extends StatefulWidget {
  const CopyableIntakeError({super.key, required this.message});

  final String message;

  @override
  State<CopyableIntakeError> createState() => _CopyableIntakeErrorState();
}

class _CopyableIntakeErrorState extends State<CopyableIntakeError> {
  bool? _copied;

  @override
  void didUpdateWidget(CopyableIntakeError oldWidget) {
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: SelectionArea(
            child: Text(
              widget.message,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
        TextButton.icon(
          onPressed: _copy,
          icon: const Icon(Icons.copy_outlined),
          label: Text(l10n.d('Kopiëren')),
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
