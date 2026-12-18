import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../models/library_folder.dart';
import '../../theme/app_theme.dart';

/// Vraagt waar en onder welke naam het open deck of document als eigen
/// sjabloon in de map `templates/` van een bibliotheek komt. De waarschuwing
/// staat in de dialoog zelf en niet achteraf: wie op Opslaan klikt, moet al
/// weten dat de kopie alles meeneemt.
class SaveAsTemplateDialog extends StatefulWidget {
  const SaveAsTemplateDialog({
    super.key,
    required this.libraries,
    required this.suggestedName,
  });

  final List<LibraryFolder> libraries;
  final String suggestedName;

  /// `null` bij annuleren.
  static Future<({LibraryFolder library, String name})?> show(
    BuildContext context, {
    required List<LibraryFolder> libraries,
    required String suggestedName,
  }) => showDialog(
    context: context,
    builder: (_) => SaveAsTemplateDialog(
      libraries: libraries,
      suggestedName: suggestedName,
    ),
  );

  @override
  State<SaveAsTemplateDialog> createState() => _SaveAsTemplateDialogState();
}

class _SaveAsTemplateDialogState extends State<SaveAsTemplateDialog> {
  late final _nameCtrl = TextEditingController(text: widget.suggestedName);
  final _formKey = GlobalKey<FormState>();
  late LibraryFolder _library = widget.libraries.first;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, (library: _library, name: _nameCtrl.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
      },
      child: AlertDialog(
        title: Text(l10n.d('Bewaar als sjabloon')),
        content: Form(
          key: _formKey,
          child: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    autofocus: true,
                    decoration: InputDecoration(labelText: l10n.d('Naam')),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? l10n.d('Vul een naam in')
                        : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  // Eén bibliotheek is geen keuze; dan staat er alleen de
                  // bestemming, zodat de gebruiker ziet waar het heen gaat.
                  const SizedBox(height: 12),
                  if (widget.libraries.length == 1)
                    Text(
                      widget.libraries.first.path,
                      style: TextStyle(fontSize: 12, color: AppTheme.slate500),
                    )
                  else
                    RadioGroup<LibraryFolder>(
                      groupValue: _library,
                      onChanged: (v) => setState(() => _library = v!),
                      child: Column(
                        children: [
                          for (final library in widget.libraries)
                            RadioListTile<LibraryFolder>(
                              value: library,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(library.name),
                              subtitle: Text(library.path),
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.d(
                      'Het sjabloon is een volledige kopie van dit bestand, ook van persoonsgegevens die erin staan.',
                    ),
                    style: TextStyle(fontSize: 12, color: AppTheme.slate600),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.t('cancel')),
          ),
          ElevatedButton(onPressed: _submit, child: Text(l10n.t('save'))),
        ],
      ),
    );
  }
}
