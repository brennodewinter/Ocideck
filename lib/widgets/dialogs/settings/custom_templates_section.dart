import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/library_folder.dart';
import '../../../models/markdown_kind.dart';
import '../../../platform/platform_features.dart';
import '../../../services/custom_template_library.dart';
import '../../../state/custom_templates_provider.dart';
import '../../../state/settings_provider.dart';
import '../../../theme/app_theme.dart';
import '../../shell/custom_template_actions.dart';
import 'settings_section_title.dart';

/// Het tabblad Sjablonen: per bibliotheek de eigen sjablonen uit haar map
/// `templates/`, met "Map openen" en "Sjabloon importeren…". Er staat hier
/// niets in de instellingen zelf — de map is de bron, dit tabblad kijkt erin.
///
/// Op web bestaat geen lokale bibliotheek. Eigen sjablonen krijgen daar
/// bewust geen browseropslag; het tabblad zegt dan alleen waarom.
class CustomTemplatesSection extends ConsumerWidget {
  const CustomTemplatesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    if (!supportsLocalProjectFolders) {
      return Text(
        l10n.d(
          'Eigen sjablonen staan in de map templates van een bibliotheek op je computer. In de browser is er geen bibliotheek, dus hier zijn ze niet beschikbaar.',
        ),
        style: const TextStyle(fontSize: 12, height: 1.4),
      );
    }
    final libraries = ref.watch(settingsProvider.select((s) => s.libraries));
    final templates = ref.watch(customTemplatesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.d(
            'Een Markdown-bestand in de map templates van een bibliotheek is een eigen sjabloon. Met marp: true in de front matter is het een presentatie, anders een document.',
          ),
          style: const TextStyle(fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 20),
        if (templates.hasError)
          Text(
            customTemplateProblemText(l10n, CustomTemplateProblem.unreadable),
          )
        else if (templates.hasValue)
          for (final library in libraries)
            _LibraryTemplates(
              library: library,
              templates: [
                for (final t in templates.value!)
                  if (t.library.path == library.path) t,
              ],
            ),
      ],
    );
  }
}

class _LibraryTemplates extends StatelessWidget {
  const _LibraryTemplates({required this.library, required this.templates});

  final LibraryFolder library;
  final List<CustomTemplate> templates;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsSectionTitle(library.name),
          Text(
            customTemplatesDir(library),
            style: TextStyle(fontSize: 11, color: AppTheme.slate400),
          ),
          const SizedBox(height: 6),
          if (templates.isEmpty)
            Text(
              l10n.d('Nog geen eigen sjablonen.'),
              style: TextStyle(fontSize: 12, color: AppTheme.slate400),
            ),
          for (final template in templates) _templateRow(l10n, template),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => openTemplatesFolder(context, library),
                icon: const Icon(Icons.folder_open_outlined, size: 16),
                label: Text(l10n.d('Map openen')),
              ),
              OutlinedButton.icon(
                onPressed: () => importTemplateInto(context, library),
                icon: const Icon(Icons.file_upload_outlined, size: 16),
                label: Text(l10n.d('Sjabloon importeren…')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _templateRow(AppLocalizations l10n, CustomTemplate template) {
    final problem = template.problem;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        problem != null
            ? Icons.error_outline
            : template.kind == MarkdownKind.presentation
            ? Icons.slideshow_outlined
            : Icons.description_outlined,
        size: 18,
        color: problem != null ? AppTheme.dangerFg : null,
      ),
      title: Text(template.title),
      subtitle: Text(
        problem != null
            ? customTemplateProblemText(l10n, problem)
            : template.kind == MarkdownKind.presentation
            ? l10n.d('Presentatie')
            : l10n.d('Document'),
      ),
    );
  }
}
