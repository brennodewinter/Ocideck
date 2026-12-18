// Eigen sjablonen: "Bewaar als sjabloon", importeren in en openen van de map
// `templates/` van een bibliotheek, en de zinnen bij een kapot sjabloon. De
// handelingen lezen de providers zelf via de container, net als
// `newDocumentFromDialog`, zodat menubalk, documentmenu en instellingen geen
// `ref` hoeven door te geven.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../models/library_folder.dart';
import '../../models/slide.dart';
import '../../platform/platform_features.dart';
import '../../services/custom_template_library.dart';
import '../../services/template_content_service.dart';
import '../../state/custom_templates_provider.dart';
import '../../state/deck_provider.dart';
import '../../state/document_provider.dart';
import '../../state/settings_provider.dart';
import '../../utils/error_snackbar.dart';
import '../../utils/file_extension.dart';
import '../../utils/log.dart';
import '../dialogs/save_as_template_dialog.dart';

/// Wat er mis is met een sjabloon én wat de gebruiker eraan kan doen. Werkt
/// zowel bij de lijst in de kiezers als bij een geweigerde import, dus geen
/// verwijzing naar een plek: het advies gaat over het bestand zelf.
String customTemplateProblemText(
  AppLocalizations l10n,
  CustomTemplateProblem problem,
) => switch (problem) {
  CustomTemplateProblem.unreadable => l10n.d(
    'Het bestand kon niet worden gelezen. Controleer of het nog bestaat en of je het mag openen.',
  ),
  CustomTemplateProblem.notText => l10n.d(
    'Het bestand is geen leesbare tekst. Sla het op als Markdown met UTF-8-codering.',
  ),
  CustomTemplateProblem.tooLarge => l10n.d(
    'Het bestand is groter dan OciDeck kan openen. Maak het kleiner.',
  ),
  CustomTemplateProblem.empty => l10n.d(
    'Het bestand is leeg. Zet er de inhoud in waarmee een nieuw deck of document moet beginnen.',
  ),
  CustomTemplateProblem.noSlides => l10n.d(
    'Het bestand heeft marp: true maar geen leesbare dia’s. Controleer de Markdown, of haal marp: true weg voor een documentsjabloon.',
  ),
};

/// De dia's voor een nieuw deck uit een eigen sjabloon, met [deckTitle] op de
/// eerste — via dezelfde parseroute als de ingebouwde sjablonen. `null`
/// wanneer het sjabloon sinds de scan onleesbaar werd; de gebruiker krijgt
/// dan de reden te zien.
Future<List<Slide>?> loadCustomTemplateSlides(
  ScaffoldMessengerState messenger,
  AppLocalizations l10n,
  CustomTemplate template,
  String deckTitle,
) async {
  try {
    final slides = slidesFromTemplateMarkdown(
      await readCustomTemplate(template),
      deckTitle: deckTitle,
    );
    if (slides == null) {
      throw const CustomTemplateException(CustomTemplateProblem.noSlides);
    }
    return slides;
  } on CustomTemplateException catch (e) {
    showErrorSnackBar(messenger, l10n, customTemplateLoadError(l10n, e));
    return null;
  }
}

/// De melding wanneer een gekozen sjabloon bij het gebruik niet te lezen is.
String customTemplateLoadError(
  AppLocalizations l10n,
  CustomTemplateException e,
) =>
    '${l10n.d('Kon het sjabloon niet laden.')} '
    '${customTemplateProblemText(l10n, e.problem)}';

/// "Bewaar als sjabloon" voor het open deck. Het deck wordt geschreven zoals
/// opslaan het zou doen, met grafiekdata ingevouwen: een sjabloon is één los
/// bestand, en een verwijzing naar `data/…` zou in een nieuw deck leeg blijven.
Future<void> saveDeckAsTemplate(BuildContext context) async {
  final container = ProviderScope.containerOf(context);
  final state = container.read(deckProvider);
  final deck = state.deck;
  if (deck == null) return;
  final path = state.filePath;
  await _saveAsTemplate(
    context,
    container,
    source: container.read(deckProvider.notifier).generateMarkdown(),
    suggestedName: path != null
        ? stemOfFileName(path)
        : (deck.title.isNotEmpty ? deck.title : context.l10n.d('Sjabloon')),
  );
}

/// "Bewaar als sjabloon" voor het open document: de bron zoals hij nu is,
/// front matter inbegrepen — een formulier blijft zo een formulier.
Future<void> saveDocumentAsTemplate(BuildContext context) async {
  final container = ProviderScope.containerOf(context);
  final state = container.read(documentProvider);
  final document = state.document;
  if (document == null) return;
  final path = state.filePath;
  await _saveAsTemplate(
    context,
    container,
    source: document.source,
    suggestedName: path != null
        ? stemOfFileName(path)
        : (state.suggestedName ?? context.l10n.d('Sjabloon')),
  );
}

Future<void> _saveAsTemplate(
  BuildContext context,
  ProviderContainer container, {
  required String source,
  required String suggestedName,
}) async {
  final libraries = container.read(settingsProvider).libraries;
  if (libraries.isEmpty) return;
  final choice = await SaveAsTemplateDialog.show(
    context,
    libraries: libraries,
    suggestedName: suggestedName,
  );
  if (choice == null || !context.mounted) return;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final path = await saveCustomTemplate(
      choice.library,
      name: choice.name,
      source: source,
    );
    container.invalidate(customTemplatesProvider);
    showCopyableSnackBar(
      messenger,
      l10n,
      '${l10n.d('Opgeslagen als sjabloon')}: $path',
    );
  } on FileSystemException catch (e) {
    logWarning('saveAsTemplate', e);
    showErrorSnackBar(
      messenger,
      l10n,
      '${l10n.d('Kon het sjabloon niet opslaan.')} '
      '${l10n.d('Controleer of je in de bibliotheek mag schrijven.')}',
    );
  }
}

/// "Sjabloon importeren…": kopieert een gekozen `.md` naar de sjabloonmap van
/// [library]. Een bestand dat geen bruikbaar sjabloon is, wordt geweigerd met
/// de reden — niet gekopieerd om daarna als kapot in de lijst te staan.
Future<void> importTemplateInto(
  BuildContext context,
  LibraryFolder library,
) async {
  // In de browser heeft een gekozen bestand geen pad, en is er ook geen
  // bibliotheek om in te kopiëren; de knop staat daar dan ook niet.
  if (!supportsLocalProjectFolders) return;
  final container = ProviderScope.containerOf(context);
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final picked = await FilePicker.pickFiles(
    dialogTitle: l10n.d('Sjabloon importeren…'),
    type: FileType.custom,
    allowedExtensions: const ['md'],
  );
  final sourcePath = picked.isEmpty ? null : picked.first.path;
  if (sourcePath == null) return;
  try {
    final path = await importCustomTemplate(library, sourcePath);
    container.invalidate(customTemplatesProvider);
    showCopyableSnackBar(
      messenger,
      l10n,
      '${l10n.d('Opgeslagen als sjabloon')}: $path',
    );
  } on CustomTemplateException catch (e) {
    showErrorSnackBar(
      messenger,
      l10n,
      '${l10n.d('Niet geïmporteerd.')} '
      '${customTemplateProblemText(l10n, e.problem)}',
    );
  } on FileSystemException catch (e) {
    logWarning('importTemplateInto', e);
    showErrorSnackBar(
      messenger,
      l10n,
      '${l10n.d('Kon het sjabloon niet opslaan.')} '
      '${l10n.d('Controleer of je in de bibliotheek mag schrijven.')}',
    );
  }
}

/// "Map openen": toont de sjabloonmap in de bestandsbeheerder, zodat de
/// gebruiker er zelf bestanden in kan zetten. Bestaat de map nog niet, dan
/// maakt deze uitdrukkelijke vraag hem aan — een lege map openen is wat de
/// gebruiker hier vraagt.
Future<void> openTemplatesFolder(
  BuildContext context,
  LibraryFolder library,
) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final dir = Directory(customTemplatesDir(library));
  var opened = false;
  try {
    await dir.create(recursive: true);
    opened = await launchUrl(Uri.directory(dir.path));
  } on Object catch (e) {
    logWarning('openTemplatesFolder', e);
  }
  if (!opened) {
    showErrorSnackBar(
      messenger,
      l10n,
      '${l10n.d('Kon de map niet openen.')}\n${dir.path}',
    );
  }
}
