import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/error_snackbar.dart';

class CopyableIntakeError extends StatelessWidget {
  const CopyableIntakeError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: CopyableMessage(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
      copyLabel: context.l10n.d('Kopiëren'),
    ),
  );
}
