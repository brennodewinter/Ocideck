import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../models/deck.dart';
import '../../models/settings.dart';
import '../../models/slide.dart';
import '../../services/font_substitution.dart';
import '../../services/import/models/source_image.dart';
import '../../services/import/models/source_slide.dart';
import '../../services/import/pipeline/slide_classifier.dart';
import '../../services/file_service.dart' hide ImportFailure;
import '../../services/import/bulk_import_runner.dart';
import '../../services/import/deck_builder.dart';
import '../../services/import/importers/import_failure.dart';
import '../../services/import/logo_detection.dart';
import '../../services/import/presentation_import_service.dart';
import '../../services/style_logo_lookup.dart';
import '../../services/import/utils/import_budget.dart';
import '../../services/web_asset_store.dart';
import '../../state/deck_provider.dart';
import '../../state/import_module_provider.dart';
import '../../state/settings_provider.dart';
import '../../state/tabs_provider.dart';
import '../../utils/error_snackbar.dart';
import '../../utils/log.dart';
import '../../utils/user_facing_error.dart';
import '../dialogs/settings_dialog.dart';
import '../dialogs/import_presentation_warning_dialog.dart';
import '../dialogs/oversized_import_warning_dialog.dart';
import '../dialogs/import_decision_dialog.dart';
import '../dialogs/import_logo_dialog.dart';
import '../dialogs/import_security_alarm_dialog.dart';
import '../dialogs/import_rename_dialog.dart';
import '../dialogs/presentation_import_progress_dialog.dart';
import '../dialogs/presentation_import_queue_dialog.dart';
import '../dialogs/import_template_style_dialog.dart';
import '../../utils/file_extension.dart';

/// Eén gekozen bestand: de bytes plus de naam waaronder het gekozen werd.
typedef PickedPresentation = ({Uint8List bytes, String name});

/// Een presentatie (`.pptx`) importeren: waarschuwing → bestandskiezer →
/// conversie → open in een nieuwe tab. Cross-platform: de import werkt op
/// bytes, dus ook op web (geen `dart:io`). Het geopende deck is ongewijzigd
/// opgeslagen; wie het bewaart, kiest zelf een map — de waarschuwing raadt een
/// aparte importmap aan.
///
/// Kiest de gebruiker méér dan één bestand, dan splitst het pad: dan opent de
/// wachtrijdialoog (#772), die alles naar één doelmap wegschrijft in plaats van
/// tien tabbladen te openen. De grens ligt precies bij "meer dan één", want pas
/// dan bestaan de vragen die die dialoog stelt — volgorde en bestemming.
///
/// Bewust géén 1-op-1-kopie: OciDeck heeft een eenvoudiger diamodel, dus wat
/// niet past wordt een "niet overgenomen"-notitiedia. De melding telt hoeveel
/// dia's aandacht vragen.
///
/// [fileOverride] (één bestand) en [filesOverride] (een rij) slaan de
/// bestandskiezer over; dat is de testroute, net als `directoryOverride` bij de
/// OpenKAT-actie hiernaast — de statische `FilePicker` laat zich onder
/// `flutter test` niet aansturen. Alles ná de keuze is exact hetzelfde pad.
/// [targetDirectoryOverride] doet hetzelfde voor de mapkiezer in de wachtrij.
Future<void> importPresentation(
  BuildContext context,
  WidgetRef ref, {
  PickedPresentation? fileOverride,
  List<PickedPresentation>? filesOverride,
  String? targetDirectoryOverride,
  PathExistsProbe? pathExists,
}) async {
  final proceed = await showPresentationImportWarning(context);
  if (!proceed || !context.mounted) return;

  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);

  final picked =
      filesOverride ??
      (fileOverride != null
          ? [fileOverride]
          : await _pickPresentations(
              l10n,
              initialDirectory: ref.read(settingsProvider).homeDirectory,
            ));
  if (picked == null || picked.isEmpty || !context.mounted) return;

  if (picked.length > 1) {
    await _importQueue(
      context,
      ref,
      picked,
      targetDirectoryOverride,
      pathExists,
    );
    return;
  }
  final chosen = picked.first;

  // De 512 MiB-bronlimiet is een zachte grens: een legitiem grote presentatie
  // mag er niet op stuklopen. Overschrijdt het bestand hem, dan vraagt de
  // waarschuwing of de gebruiker het zeker weet — en bij ja krijgt de import
  // een budget met precies deze bestandsgrootte als bronlimiet. De harde
  // grenzen (uitgepakt totaal, aantal onderdelen) blijven gehandhaafd: die
  // beschermen tegen een zip-bom, en daar mag geen bevestiging overheen.
  final standardBudget = ImportBudget.standard;
  var budget = standardBudget;
  if (chosen.bytes.length > standardBudget.maxSourceBytes) {
    final proceed = await showOversizedImportWarning(
      context,
      fileSize: chosen.bytes.length,
      limit: standardBudget.maxSourceBytes,
    );
    if (!proceed || !context.mounted) return;
    budget = ImportBudget(maxSourceBytes: chosen.bytes.length);
  }

  // Twee fasen, met de vraag ertussen: lezen en classificeren, dán pas
  // beslissen wát er met de probleemdia's gebeurt, dán pas bouwen. Zo hoeft
  // het bestand niet twee keer geparseerd te worden (#812). Het lezen draait op
  // een worker-isolate met een klein annuleerbaar voortgangsvenster (#875), dus
  // de UI blijft reageren en de gebruiker kan een groot of vastgelopen bestand
  // stoppen.
  final prep = await PresentationImportProgressDialog.run(
    context,
    fileName: chosen.name,
    task: (report, cancel) async {
      try {
        // `translate: l10n.d` maakt de notitiedia's — die in het document van de
        // gebruiker worden opgeslagen — in zijn eigen taal (#806). De naad zit
        // op de bouwer; de service geeft hem door.
        return await PresentationImportService(
          builder: DeckBuilder(translate: l10n.d),
          budget: budget,
        ).prepare(
          chosen.bytes,
          filename: chosen.name,
          onProgress: report,
          cancel: cancel,
        );
      } catch (e, s) {
        logError('importPresentation', e, s);
        return const PreparedImportResult.failed(
          ImportFailure('Importeren mislukt.'),
        );
      }
    },
  );
  if (!context.mounted) return;

  // De gebruiker heeft het lezen gestopt: stil afbreken, er is niets gebouwd.
  if (prep.wasCancelled) return;

  final prepared = prep.prepared;
  // Faalt de import, dan toont het voortgangsvenster de foutmelding mét
  // technische detail zelf (kopieerbaar, met Sluiten-knop) — hier hoeven we
  // geen vage snackbar meer achteraan te zetten.
  if (prepared == null) return;

  if (prepared.sourceDeck.slides.isEmpty) {
    await _importEmptyTemplateStyle(context, ref, prepared, chosen.name);
    return;
  }

  final ImportLogoResolution? logo;
  try {
    logo = await _resolveImportLogo(
      context,
      ref,
      prepared,
      fallbackName: stemOfFileName(chosen.name),
    );
  } on WebAssetBudgetExceeded catch (e) {
    logWarning('importPresentation: webgeheugen voor logo vol', e);
    showErrorSnackBar(messenger, l10n, webAssetBudgetMessage(l10n));
    return;
  }
  if (!context.mounted) return;

  final decisions = await ImportDecisionDialog.ask(
    context,
    prepared.problemSlidesFor(logo: logo?.candidate),
  );
  // `null` betekent: de gebruiker breekt de hele import af.
  if (decisions == null || !context.mounted) return;

  final BuiltDeck built;
  try {
    built = prepared.build(policies: decisions, logo: logo);
  } on WebAssetBudgetExceeded catch (e) {
    logWarning('importPresentation: webgeheugen vol', e);
    showErrorSnackBar(messenger, l10n, webAssetBudgetMessage(l10n));
    return;
  }
  // Fail-closed backstop (#876): draagt de gebouwde import na neutralisatie tóch
  // uitvoerbare inhoud, dan opent hij niet — hetzelfde alarm als bij een vreemd
  // bestand, in plaats van een deck dat bij het volgende openen wordt geweigerd.
  if (built.safetyFindings.isNotEmpty) {
    if (context.mounted) {
      await ImportSecurityAlarmDialog.show(
        context,
        ImportSecurityAlarm(path: chosen.name, findings: built.safetyFindings),
      );
    }
    return;
  }
  final savedStyle = await _offerPresentationStyle(
    context,
    ref,
    prepared,
    chosen.name,
    alreadyOfferedWithLogo: logo?.profile != null,
  );
  if (!context.mounted) return;
  final templateTheme =
      savedStyle ?? _templateThemeFor(prepared, chosen.name, logo);
  final deck = _applyImportedStyle(built.deck, templateTheme, savedStyle);
  await _openImportedDeck(
    context,
    ref,
    deck: deck,
    problemCount: built.problemSlides.length,
    messenger: messenger,
    l10n: l10n,
    preserveThemeProfile: logo?.profile != null || templateTheme != null,
  );
}

Deck _applyImportedStyle(
  Deck deck,
  ThemeProfile? theme,
  ThemeProfile? savedStyle,
) {
  if (savedStyle == null ||
      deck.slides.isEmpty ||
      RegExp(r'[\r\n]|-->').hasMatch(savedStyle.name)) {
    return deck.copyWith(themeProfile: theme);
  }
  // Use the ordinary slide-style cascade to restore the profile by name when
  // the Markdown is reopened with another application-wide profile active.
  return deck.copyWith(
    themeProfile: theme,
    slides: [
      deck.slides.first.copyWith(styleName: savedStyle.name),
      ...deck.slides.skip(1),
    ],
    slideStyles: {...deck.slideStyles, savedStyle.name: savedStyle},
  );
}

Future<ThemeProfile?> _offerPresentationStyle(
  BuildContext context,
  WidgetRef ref,
  PreparedImport prepared,
  String filename, {
  required bool alreadyOfferedWithLogo,
}) async {
  if (!filename.toLowerCase().endsWith('.pptx')) return null;
  final backgrounds = kIsWeb
      ? const <String, SourceImage>{}
      : _presentationStyleBackgrounds(prepared.sourceDeck.slides);
  final source = prepared.sourceDeck.theme;
  final hasTheme =
      source?.accentColor != null ||
      source?.textColor != null ||
      source?.titleTextColor != null ||
      source?.slideBackgroundColor != null ||
      source?.fontFamily != null;
  if (backgrounds.isEmpty && (alreadyOfferedWithLogo || !hasTheme)) {
    return null;
  }
  final name = stemOfFileName(filename).trim();
  final sourceFont = source?.fontFamily;
  final fallback = sourceFont == null ? null : _missingFontFallback(sourceFont);
  final profile = importedThemeProfile(source, name: name).copyWith(
    fontFamily: fallback,
    preferredFontFamily: fallback == null ? null : sourceFont,
    titleTextColor:
        source?.titleTextColor ??
        (backgrounds.isEmpty ? null : source?.textColor),
    titleBackgroundColor: backgrounds.isEmpty
        ? null
        : source?.titleBackgroundColor ?? source?.slideBackgroundColor,
    sectionBackgroundColor: backgrounds.containsKey('content')
        ? source?.sectionBackgroundColor ?? source?.slideBackgroundColor
        : null,
  );
  final settings = ref.read(settingsProvider.notifier);
  final files = ref.read(fileServiceProvider);
  final l10n = context.l10n;
  final choice = await ImportTemplateStyleDialog.ask(
    context,
    profile: profile,
    suggestedName: name,
    importedDetails: [
      if (backgrounds.containsKey('title')) l10n.d('Titelachtergrond'),
      if (backgrounds.containsKey('content')) l10n.d('Dia-achtergrond'),
      if (source?.accentColor != null) l10n.d('Accentkleur'),
      if (source?.textColor != null) l10n.d('Tekstkleur'),
      if (source?.titleTextColor != null) l10n.d('Titeltekstkleur'),
      if (sourceFont != null && fallback == null)
        '${l10n.d('Lettertype')}: $sourceFont',
    ],
    omittedDetails: [
      if (prepared.problemSlides.isNotEmpty)
        l10n.d('Vrije plaatsing en PowerPoint-layouts'),
      if (fallback != null) '${l10n.d('Lettertype')}: $sourceFont → $fallback',
      if (kIsWeb &&
          prepared.sourceDeck.slides.any(
            (slide) => slide.backgroundImage != null,
          ))
        l10n.d('Achtergrondafbeelding'),
    ],
    existingNames: ref
        .read(settingsProvider)
        .themeProfiles
        .map((p) => p.name)
        .toSet(),
    backgroundImages: backgrounds,
    isPresentation: true,
  );
  if (choice == null || !context.mounted) return null;
  try {
    final backgroundsByHash = <String, String>{};
    final paths = <String, String>{};
    for (final entry in backgrounds.entries) {
      final image = entry.value;
      final path =
          backgroundsByHash[image.sha256] ??
          await files.materializeImportedStyleLogo(
            image.bytes,
            profileName: '${choice.name} achtergrond ${entry.key}',
          );
      if (path == null) {
        throw StateError('Achtergrond kon niet worden opgeslagen');
      }
      backgroundsByHash[image.sha256] = path;
      paths[entry.key] = path;
    }
    return await addThemeProfileWithoutSelection(
      settings,
      profile.copyWith(name: choice.name, slideBackgroundImages: paths),
    );
  } catch (error, stack) {
    logError('saveImportedPresentationStyle', error, stack);
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        l10n,
        l10n.d('De stijl kon niet worden bewaard.'),
      );
    }
    return null;
  }
}

/// Flutter resolves unknown families through the specified fallbacks. If the
/// measurement follows two distinct bundled fallbacks, the source face did
/// not resolve. An inconclusive probe must not report a missing font.
String? _missingFontFallback(String family) {
  double measure(String font, String fallback) {
    final builder =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(textDirection: ui.TextDirection.ltr),
          )
          ..pushStyle(
            ui.TextStyle(fontFamily: font, fontFamilyFallback: [fallback]),
          )
          ..addText('Hamburgefonstiv Wm 0123456789');
    final paragraph = builder.build()
      ..layout(const ui.ParagraphConstraints(width: double.infinity));
    final width = paragraph.maxIntrinsicWidth;
    paragraph.dispose();
    return width;
  }

  bool missing(String font) =>
      (measure(font, 'Roboto') - measure(font, 'EB Garamond')).abs() > .1;
  if (!missing(family)) return null;
  final replacement = nearestAvailableFont(family);
  return missing(replacement) ? 'Arial' : replacement;
}

Map<String, SourceImage> _presentationStyleBackgrounds(
  List<SourceSlide> slides,
) {
  SourceImage? title;
  final content = <String, ({SourceImage image, int count})>{};
  for (final slide in slides) {
    final image = slide.backgroundImage;
    if (image == null || slide.isHidden) continue;
    if (classifySlide(slide).type == SlideType.title) {
      title ??= image;
    } else {
      final count = content[image.sha256]?.count ?? 0;
      content[image.sha256] = (image: image, count: count + 1);
    }
  }
  SourceImage? common;
  var highest = 0;
  for (final entry in content.values) {
    if (entry.count <= highest) continue;
    highest = entry.count;
    common = entry.image;
  }
  return {'title': ?title, 'content': ?common};
}

ThemeProfile? _templateThemeFor(
  PreparedImport prepared,
  String filename,
  ImportLogoResolution? logo,
) {
  if (!filename.toLowerCase().endsWith('.potx') ||
      logo?.profile != null ||
      prepared.sourceDeck.theme == null) {
    return null;
  }
  return importedThemeProfile(
    prepared.sourceDeck.theme,
    name: stemOfFileName(filename),
  );
}

Future<void> _importEmptyTemplateStyle(
  BuildContext context,
  WidgetRef ref,
  PreparedImport prepared,
  String filename,
) async {
  final sourceDeck = prepared.sourceDeck;
  final source = sourceDeck.theme;
  final logoCandidate = kIsWeb
      ? null
      : templateLogoCandidates(sourceDeck).firstOrNull;
  final l10n = context.l10n;
  final suggestedName = stemOfFileName(filename);
  final profile = importedThemeProfile(source, name: suggestedName);
  final imported = <String>[
    if (source?.accentColor != null &&
        profile.accentColor == source!.accentColor)
      l10n.d('Accentkleur'),
    if (source?.textColor != null && profile.textColor == source!.textColor)
      l10n.d('Tekstkleur'),
    if (source?.fontFamily != null && profile.fontFamily == source!.fontFamily)
      l10n.d('Lettertype'),
    if (source?.slideBackgroundColor != null &&
        profile.slideBackgroundColor == source!.slideBackgroundColor)
      l10n.d('Dia-achtergrond'),
    if (source?.titleBackgroundColor != null &&
        profile.titleBackgroundColor == source!.titleBackgroundColor)
      l10n.d('Titelachtergrond'),
    if (source?.sectionBackgroundColor != null &&
        profile.sectionBackgroundColor == source!.sectionBackgroundColor)
      l10n.d('Sectieachtergrond'),
    if (source?.footerText != null && profile.footerText == source!.footerText)
      l10n.d('Voettekst'),
    if (source?.showPageNumbers != null &&
        profile.footerShowPageNumbers == source!.showPageNumbers)
      l10n.d('Dianummers'),
  ];
  if (imported.isEmpty && logoCandidate == null) {
    showErrorSnackBar(
      ScaffoldMessenger.of(context),
      l10n,
      l10n.d('Dit sjabloon bevat geen stijl die OciDeck kan overnemen.'),
    );
    return;
  }
  final name = await ImportTemplateStyleDialog.ask(
    context,
    profile: profile,
    suggestedName: suggestedName,
    importedDetails: imported,
    omittedDetails: [
      l10n.d('Vrije plaatsing en PowerPoint-layouts'),
      l10n.d('Animaties en overgangen'),
      if (sourceDeck.templateMasterCount > 1)
        l10n.d('Extra diamasters; de eerste is gekozen'),
      if (sourceDeck.templateImages.length > (logoCandidate == null ? 0 : 1))
        l10n.d('Andere vaste afbeeldingen'),
      if (sourceDeck.issues.isNotEmpty)
        l10n.d('Afbeeldingen die niet konden worden gelezen'),
    ],
    logoCandidate: logoCandidate,
    existingNames: ref
        .read(settingsProvider)
        .themeProfiles
        .map((p) => p.name)
        .toSet(),
  );
  if (name == null || !context.mounted) return;
  try {
    var stored = profile.copyWith(name: name.name);
    if (name.useLogo && logoCandidate != null) {
      final files = ref.read(fileServiceProvider);
      final logoPath = await files.materializeImportedStyleLogo(
        logoCandidate.image.bytes,
        profileName: name.name,
      );
      if (logoPath == null) {
        throw StateError('Template logo could not be saved');
      }
      String? brandStripPath;
      if (logoCandidate.brandStrip case final strip?) {
        brandStripPath = await files.materializeImportedStyleLogo(
          strip.bytes,
          profileName: '${name.name} merkstrook',
        );
        if (brandStripPath == null) {
          throw StateError('Template brand strip could not be saved');
        }
      }
      stored = importedLogoProfile(
        deck: sourceDeck,
        candidate: logoCandidate,
        logoPath: logoPath,
        brandStripPath: brandStripPath,
        name: name.name,
      );
    }
    await addThemeProfileWithoutSelection(
      ref.read(settingsProvider.notifier),
      stored,
    );
  } catch (e, s) {
    logError('importTemplateStyle', e, s);
    if (context.mounted) {
      showErrorSnackBar(
        ScaffoldMessenger.of(context),
        l10n,
        l10n.d('De stijl kon niet worden bewaard.'),
      );
    }
    return;
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.d('Stijl bewaard voor nieuwe presentaties.')),
      ),
    );
  }
}

Future<ImportLogoResolution?> _resolveImportLogo(
  BuildContext context,
  WidgetRef ref,
  PreparedImport prepared, {
  required String fallbackName,
}) async {
  final candidates = prepared.logoCandidates;
  if (candidates.isEmpty) return null;
  final settings = ref.read(settingsProvider);
  final profiles = [
    settings.themeProfile,
    for (final profile in settings.themeProfiles)
      if (profile.name != settings.themeProfile.name) profile,
  ];
  final suggested = context.l10n
      .d('Stijl van {naam}')
      .replaceAll(
        '{naam}',
        prepared.sourceDeck.title.trim().isEmpty
            ? fallbackName
            : prepared.sourceDeck.title.trim(),
      );
  final known = await styleProfilesByLogoHash(
    profiles,
    pathOf: (profile) => profile.logoPath,
  );
  for (final candidate in candidates) {
    final matchingProfile = known[candidate.image.sha256];
    if (!context.mounted) return null;
    final choice = await ImportLogoDialog.ask(
      context,
      candidate: candidate,
      suggestedStyleName: suggested,
      canAddAsStyle: !kIsWeb,
      knownStyleName: matchingProfile?.name,
    );
    if (choice.isIgnored) return ImportLogoResolution.ignored(candidate);
    if (!choice.isLogo) continue;

    final profileName = choice.styleName.isEmpty ? suggested : choice.styleName;
    String? durableBrandStripPath;
    if (choice.addAsStyle && candidate.brandStrip != null) {
      durableBrandStripPath = await ref
          .read(fileServiceProvider)
          .materializeImportedStyleLogo(
            candidate.brandStrip!.bytes,
            profileName: '$profileName merkstrook',
          );
      if (durableBrandStripPath == null && context.mounted) {
        showErrorSnackBar(
          ScaffoldMessenger.of(context),
          context.l10n,
          context.l10n.d(
            'De stijl kon niet blijvend worden bewaard. De merkstrook wordt alleen in deze presentatie gebruikt.',
          ),
        );
      }
    }
    final brandStripPath = candidate.brandStrip == null
        ? null
        : durableBrandStripPath ??
              WebAssetStore.put(
                candidate.brandStrip!.bytes,
                name:
                    candidate.brandStrip!.name ??
                    'merkstrook.${candidate.brandStrip!.ext}',
              );

    if (matchingProfile != null) {
      // De overeenkomst bewijst dat het beeld een bekend logo is, niet dat de
      // overige bronopmaak exact dat OciDeck-profiel volgt. Neem daarom alleen
      // het duurzame logopad over en bouw de importstijl uit de bron zelf. Het
      // blijft een keuze: ook een bekend logo mag uit deze import verdwijnen.
      return ImportLogoResolution(
        candidate: candidate,
        profile: importedLogoProfile(
          deck: prepared.sourceDeck,
          candidate: candidate,
          logoPath: matchingProfile.logoPath!,
          brandStripPath: brandStripPath,
          name: suggested,
          base: settings.themeProfile,
        ),
      );
    }

    String? durablePath;
    if (choice.addAsStyle) {
      durablePath = await ref
          .read(fileServiceProvider)
          .materializeImportedStyleLogo(
            candidate.image.bytes,
            profileName: profileName,
          );
      if (durablePath == null && context.mounted) {
        showErrorSnackBar(
          ScaffoldMessenger.of(context),
          context.l10n,
          context.l10n.d(
            'De stijl kon niet blijvend worden bewaard. Het logo wordt alleen in deze presentatie gebruikt.',
          ),
        );
      }
    }
    final logoPath =
        durablePath ??
        WebAssetStore.put(
          candidate.image.bytes,
          name: candidate.image.name ?? 'logo.${candidate.image.ext}',
        );
    var profile = importedLogoProfile(
      deck: prepared.sourceDeck,
      candidate: candidate,
      logoPath: logoPath,
      brandStripPath: brandStripPath,
      name: profileName,
      base: settings.themeProfile,
    );
    if (choice.addAsStyle &&
        durablePath != null &&
        (candidate.brandStrip == null || durableBrandStripPath != null)) {
      profile = await addThemeProfileWithoutSelection(
        ref.read(settingsProvider.notifier),
        profile,
      );
    }
    return ImportLogoResolution(candidate: candidate, profile: profile);
  }
  return null;
}

/// Zet het geïmporteerde deck in een nieuw tabblad: vraagt de titel, markeert
/// als onopgeslagen, en toont de melding. Het deck staat nog nergens op schijf,
/// dus de tab-stip en statusbalk moeten direct tonen dat bewaren nog moet.
Future<void> _openImportedDeck(
  BuildContext context,
  WidgetRef ref, {
  required Deck deck,
  required int problemCount,
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required bool preserveThemeProfile,
}) async {
  final slideCount = deck.slides.length;
  final confirmedTitle = await ImportRenameDialog.show(
    context,
    initialTitle: deck.title,
    slideCount: slideCount,
  );
  if (!context.mounted) return;
  final finalDeck = confirmedTitle != null && confirmedTitle != deck.title
      ? deck.copyWith(title: confirmedTitle)
      : deck;

  ref.read(tabsProvider.notifier).newEmptyTab();
  ref
      .read(tabsProvider)
      .current!
      .deckNotifier
      .loadDeck(
        finalDeck,
        isDirty: true,
        preserveThemeProfile: preserveThemeProfile,
      );

  messenger.showSnackBar(
    SnackBar(
      content: Text(
        problemCount == 0
            ? '${l10n.d('Presentatie geïmporteerd.')} '
                  '($slideCount ${l10n.d('dia’s')})'
            : '${l10n.d('Presentatie geïmporteerd; controleer de aandachtspunten.')} '
                  '($slideCount ${l10n.d('dia’s')}, $problemCount ${l10n.d('met verlies')})',
      ),
    ),
  );
}

/// De wachtrij voor meer dan één bestand: volgorde en doelmap in de dialoog,
/// daarna één melding met de uitkomst. De decks openen niet in tabbladen — dat
/// zou bij tien bestanden geen resultaat zijn maar een puinhoop — dus de
/// melding herhaalt waar ze staan, ook nadat de dialoog dicht is.
Future<void> _importQueue(
  BuildContext context,
  WidgetRef ref,
  List<PickedPresentation> picked,
  String? targetDirectoryOverride,
  PathExistsProbe? pathExists,
) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final summary = await PresentationImportQueueDialog.show(
    context,
    files: [
      for (final file in picked)
        BulkImportItem(bytes: file.bytes, name: file.name),
    ],
    fileService: ref.read(fileServiceProvider),
    initialDirectory:
        targetDirectoryOverride ?? ref.read(settingsProvider).homeDirectory,
    pathExists: pathExists,
  );
  if (summary == null || summary.outcomes.isEmpty) return;
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        '${l10n.d('Presentaties geïmporteerd.')} '
        '(${summary.succeeded} ${l10n.d('geslaagd')}, '
        '${summary.failed} ${l10n.d('mislukt')}) '
        '${summary.targetDirectory}',
      ),
    ),
  );
}

/// De bestandskiezer, apart gehouden zodat de import zelf één rechte lijn
/// blijft. `null` betekent: niets gekozen; bestanden zonder bytes vallen af,
/// want zonder inhoud valt er niets om te zetten.
///
/// [initialDirectory] is de thuismap uit de instellingen (de eerste bibliotheek),
/// zodat de kiezer daar opent in plaats van op een door het OS onthouden
/// willekeurige map (#1943).
Future<List<PickedPresentation>?> _pickPresentations(
  AppLocalizations l10n, {
  String? initialDirectory,
}) async {
  final List<PlatformFile> picked;
  try {
    // Ook het kiezerproces zelf kan falen (worker-exit op Windows, sinds
    // windows_file_picker 2.0.2 een fout i.p.v. een eindeloos wachten) —
    // dat is "niets gekozen" met een logregel, geen ongegrepene fout (#2878).
    picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: presentationImportExtensions,
      // Meer tegelijk mag: wie een stapel presentaties overzet, doet dat zelden
      // één voor één. Bij precies één blijft het gedrag ongewijzigd.
      dialogTitle: l10n.d('Presentatie kiezen'),
      initialDirectory: initialDirectory,
    );
  } catch (e) {
    logWarning('Presentatie-import: bestandskiezer faalde', e);
    return null;
  }
  if (picked.isEmpty) return null;
  final presentations = <PickedPresentation>[];
  for (final file in picked) {
    try {
      presentations.add((
        bytes: Uint8List.fromList(await file.readAsBytes()),
        name: file.name,
      ));
    } catch (e) {
      // Eén gekozen bestand dat niet leest mag de rest van de stapel niet
      // meenemen — en evenmin als ongegrepene fout uit de importknop lopen
      // (#2886).
      logWarning('Presentatie-import: ${logName(file.name)} niet leesbaar', e);
    }
  }
  return presentations;
}

/// Het menulabel voor de presentatie-import.
String presentationImportLabel(AppLocalizations l10n) =>
    l10n.d('Presentaties importeren…');

/// De bestandsextensies die de import kent (zonder punt). Eén bron voor de
/// bestandskiezer én voor de herkenning bij een mislukte "Openen": groeit een
/// importeur mee, dan groeien beide mee. Bewust formaat-loos in de teksten
/// eromheen, zodat er niets te herzien valt als er een formaat bij komt.
const presentationImportExtensions = ['pptx', 'potx', 'odp', 'key'];

/// Herkent aan de bestandsnaam of dit een presentatie is die de import kan
/// omzetten. Gebruikt bij een mislukte "Openen": koos de gebruiker eigenlijk
/// een `.pptx`/`.potx`/`.odp`/`.key`, dan is een import de bedoeling — geen Markdown.
bool isImportablePresentationName(String name) {
  final dot = name.lastIndexOf('.');
  if (dot < 0) return false;
  return presentationImportExtensions.contains(
    name.substring(dot + 1).toLowerCase(),
  );
}

/// De uitweg die een mislukte "Openen" van een presentatie krijgt, in plaats
/// van een doodlopende melding. `null` als [sourceName] geen presentatie is —
/// dan blijft de gewone open-foutmelding staan.
///
/// Twee dingen: wát het is, en wát de gebruiker nu kan doen. Staat de module
/// Importeren aan ([importModuleAvailable]), dan is dat "importeer hem meteen"
/// ([startsImport] `true`). Staat hij uit, dan eerst aanzetten — de melding
/// wijst naar de instellingen in plaats van de module stil aan te zetten.
({String message, bool startsImport})? presentationOpenRescue(
  AppLocalizations l10n,
  String sourceName, {
  required bool importModuleAvailable,
}) {
  if (!isImportablePresentationName(sourceName)) return null;
  if (importModuleAvailable) {
    return (
      message: l10n.d(
        'Dit is een presentatie, geen Markdown-bestand. OciDeck kan hem importeren naar een nieuw deck.',
      ),
      startsImport: true,
    );
  }
  return (
    message: l10n.d(
      'Dit is een presentatie, geen Markdown-bestand. Zet de module Importeren aan om hem om te zetten naar een deck.',
    ),
    startsImport: false,
  );
}

/// De melding-met-uitweg als kant-en-klare [SnackBar], of `null` wanneer
/// [sourceName] geen presentatie is (dan blijft de gewone open-fout staan).
/// [onImport] converteert het al-gekozen bestand; [onOpenSettings] opent de
/// instellingen om de module aan te zetten — welke van de twee de knop krijgt,
/// bepaalt de module. De duur is ruimer dan standaard: dit is een "wat nu"-
/// moment, de knop mag niet wegvallen terwijl de gebruiker nog leest.
SnackBar? presentationOpenRescueSnackBar(
  AppLocalizations l10n,
  String sourceName, {
  required bool importModuleAvailable,
  required VoidCallback onImport,
  required VoidCallback onOpenSettings,
}) {
  final rescue = presentationOpenRescue(
    l10n,
    sourceName,
    importModuleAvailable: importModuleAvailable,
  );
  if (rescue == null) return null;
  return SnackBar(
    content: Text(rescue.message),
    duration: const Duration(seconds: 8),
    persist: false,
    action: SnackBarAction(
      label: rescue.startsImport ? l10n.d('Importeren') : l10n.t('settings'),
      onPressed: rescue.startsImport ? onImport : onOpenSettings,
    ),
  );
}

/// Gesleepte presentatiebestanden verwerken. De bytes zijn al gelezen door de
/// dropafhandeling (desktop uit het pad, web uit de drop), dus dit deelt de
/// route met "Presentaties importeren…": staat de module Importeren aan, dan
/// gaat het hele stel de import in — één bestand opent direct, meer gaan naar de
/// wachtrij. Staat de module uit, dan dezelfde uitweg als bij "Openen": de
/// melding wijst naar de instellingen in plaats van stil te importeren, zodat
/// een standaard-uit module ook via slepen niet ongemerkt aangaat.
Future<void> importDroppedPresentations(
  BuildContext context,
  WidgetRef ref,
  List<PickedPresentation> presentations,
) async {
  if (presentations.isEmpty) return;
  // Wacht op de geladen module-stand vóór de keuze: een sleep vlak na de start
  // mag niet op de ladende default vallen en de import stil weigeren (#1209).
  final revealed = await importModuleRevealedWhenReady(ref);
  if (!context.mounted) return;
  if (revealed) {
    await importPresentation(context, ref, filesOverride: presentations);
    return;
  }
  final bar = presentationOpenRescueSnackBar(
    context.l10n,
    presentations.first.name,
    importModuleAvailable: false,
    onImport: () {},
    onOpenSettings: () => SettingsDialog.show(context),
  );
  if (bar != null) ScaffoldMessenger.of(context).showSnackBar(bar);
}
