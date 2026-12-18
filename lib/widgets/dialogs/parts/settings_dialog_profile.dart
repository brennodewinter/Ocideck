// Part of the settings_dialog library — see ../settings_dialog.dart.
// Split out for navigability (stijlprofiel kiezen/beheren + het los
// exporteren en importeren van een profiel); all imports live in the main
// library file. Instance methods relocate verbatim into an extension on
// _SettingsDialogState — same library, same members. Muteren gaat via
// _adoptProfile in de hoofdklasse: setState is protected en dus niet vanuit
// een extension aan te roepen.
part of '../settings_dialog.dart';

String _importFailureText(
  AppLocalizations l10n,
  StyleProfileImportFailure failure,
) => switch (failure) {
  StyleProfileImportFailure.tooLarge => l10n.d(
    'Dit bestand is te groot voor een stijlprofiel',
  ),
  StyleProfileImportFailure.unsupportedVersion => l10n.d(
    'Dit stijlprofiel komt uit een nieuwere versie van OciDeck',
  ),
  StyleProfileImportFailure.memoryBudgetExceeded => webAssetBudgetMessage(l10n),
  StyleProfileImportFailure.unreadable => l10n.d(
    'Kon dit bestand niet lezen — geen toegang of het bestand is weggevallen',
  ),
  // cancelled komt hier nooit: dat handelt _importProfile stil af.
  _ => l10n.d('Dit is geen geldig stijlprofiel-bestand'),
};

enum _StyleProfileAction {
  reset,
  import,
  export,
  delete,
  organization,
  website,
}

ThemeProfile _resolveInitialStyleProfile(
  ThemeProfile? candidate,
  List<ThemeProfile> availableProfiles,
  ThemeProfile fallback,
) {
  // An open deck can hold a local copy of a profile removed from settings.
  if (candidate == null ||
      !availableProfiles.any((profile) => profile.name == candidate.name)) {
    return fallback;
  }
  return candidate;
}

extension _SettingsProfile on _SettingsDialogState {
  void _selectProfile(String name) {
    if (name == _originalName) return;
    final selected = _profiles.firstWhere((profile) => profile.name == name);
    _commitEditedStyleProfile(this);
    _adoptProfile(selected);
  }

  Future<void> _saveStyleProfiles(SettingsNotifier notifier) {
    _commitEditedStyleProfile(this);
    final saving = replaceThemeProfiles(
      notifier,
      _styleProfiles,
      selectedName: widget.openDocumentStyles
          ? _selectedApplicationProfileName
          : _originalName,
    );
    // De documentbeheerder kan profielen bekijken en aanpassen zonder de
    // geselecteerde presentatiestijl te veranderen.
    if (_profileTouched && !widget.openDocumentStyles) {
      final deck = ref.read(tabsProvider).current?.deckNotifierOrNull;
      deck?.updateThemeProfile(_themeProfile);
    }
    return saving;
  }

  void _notifyDocumentStyleRenamed() {
    final name = _documentProfileName;
    if (name != null &&
        name != widget.initialStyleProfile?.name &&
        _styleProfiles.any((profile) => profile.name == name)) {
      widget.onInitialStyleRenamed?.call(name);
    }
  }

  Widget _profileSelector(List<ThemeProfile> profiles) => _StyleProfileHeader(
    owner: this,
    profiles: profiles,
    organizationAvailable: ref.watch(
      ociServeProvider.select((state) => state.authenticated),
    ),
  );

  void _deleteProfile() {
    if (_styleProfiles.length <= 1) return;
    final removing = _originalName;
    _styleProfiles = [
      for (final profile in _styleProfiles)
        if (profile.name != removing) profile,
    ];
    if (_documentLayout.defaultStyle == removing) {
      _documentLayout.defaultStyle = null;
      _documentLayout.styleEnforced = false;
    }
    final selected = _styleProfiles.firstWhere(
      (profile) => profile.name == _selectedApplicationProfileName,
      orElse: () => _styleProfiles.first,
    );
    _adoptProfile(selected, applyToDeck: false);
  }

  void _createProfile({bool fromStandard = false}) {
    _commitEditedStyleProfile(this);
    final base = fromStandard ? const ThemeProfile() : _themeProfile;
    final created = base.copyWith(
      name: _uniqueStyleName(this, context.l10n.d('Nieuw profiel')),
    );
    _styleProfiles = [..._styleProfiles, created];
    _adoptProfile(created);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _originalName != created.name) return;
      _profileNameFocus.requestFocus();
      _profileName.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _profileName.text.length,
      );
    });
  }

  /// De projectmap van de presentatie die nu open staat — nodig om een
  /// projectrelatief logo (`logos/…`) te kunnen inlezen bij het exporteren.
  String? get _currentProjectPath => ref
      .read(tabsProvider)
      .current
      ?.deckNotifier
      .currentState
      .deck
      ?.projectPath;

  /// Schrijf het profiel zoals het in de editor staat weg als los bestand.
  /// Bewust het bewerkte profiel en niet het opgeslagene: je exporteert wat je
  /// ziet, ook zonder eerst op Opslaan te drukken.
  Future<void> _exportProfile() => _exportStyleProfileAndReport(
    ref.read(fileServiceProvider),
    _editedProfile(),
    projectPath: _currentProjectPath,
    context: context,
    messenger: ScaffoldMessenger.of(context),
    l10n: context.l10n,
    stillMounted: () => mounted,
  );

  /// Lees een los profielbestand in, bewaar het als nieuw profiel en zet het
  /// meteen in de editor. Opslaan gaat via saveThemeProfile, die de naam al
  /// uniek maakt — vandaar dat we de bewaarde naam daarna teruglezen.
  Future<void> _importProfile() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final StyleProfileImportOutcome outcome;
    try {
      outcome = await ref.read(fileServiceProvider).importStyleProfile();
    } catch (e) {
      logWarning('SettingsDialog: stijlprofiel importeren mislukt', e);
      if (!mounted) return;
      showErrorSnackBar(
        messenger,
        l10n,
        l10n.d('Stijlprofiel importeren mislukt'),
      );
      return;
    }
    if (!mounted) return;

    final failure = outcome.failure;
    if (failure == StyleProfileImportFailure.cancelled) return;
    if (failure != null) {
      showErrorSnackBar(messenger, l10n, _importFailureText(l10n, failure));
      return;
    }

    _commitEditedStyleProfile(this);
    final imported = outcome.profile!;
    // De naam wordt uniek in de werkkopie. Opslaan schrijft de lijst pas weg;
    // tot dan mag Annuleren het geïmporteerde profiel weer laten vallen.
    final saved = imported.copyWith(
      name: _uniqueStyleName(this, imported.name),
    );
    _styleProfiles = [..._styleProfiles, saved];
    _adoptProfile(saved);

    final renamed = saved.name != imported.name;
    final message = [
      l10n.d('Stijlprofiel geïmporteerd'),
      if (renamed)
        '— ${l10n.d('die naam bestond al, bewaard als')} "${saved.name}"',
      if (outcome.logoOmitted)
        '— ${l10n.d('een ingesloten stijlafbeelding kon niet worden teruggezet')}',
    ].join(' ');
    messenger.showSnackBar(SnackBar(content: CopyableMessage(message)));
    if (outcome.assetIssues.isNotEmpty) {
      await _showStyleAssetReport(
        context,
        outcome.assetIssues,
        exporting: false,
      );
    }
  }
}

class _StyleProfileHeader extends StatelessWidget {
  const _StyleProfileHeader({
    required this.owner,
    required this.profiles,
    required this.organizationAvailable,
  });

  final _SettingsDialogState owner;
  final List<ThemeProfile> profiles;
  final bool organizationAvailable;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pickerProfiles =
        profiles.any((profile) => profile.name == owner._originalName)
        ? profiles
        : AppLocalizations.sortByDisplayName([
            ...profiles,
            owner._themeProfile.copyWith(name: owner._originalName),
          ], (profile) => profile.name);
    final picker = InputDecorator(
      decoration: InputDecoration(
        labelText: l10n.d('Stijlprofiel'),
        isDense: true,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: const Key('style-profile-picker'),
          value: owner._originalName,
          isExpanded: true,
          isDense: true,
          menuMaxHeight: 350,
          onChanged: (name) {
            if (name != null) owner._selectProfile(name);
          },
          items: [
            for (final profile in pickerProfiles)
              DropdownMenuItem(
                key: Key('style-profile-${profile.name}'),
                value: profile.name,
                child: Text(profile.name, overflow: TextOverflow.ellipsis),
              ),
          ],
        ),
      ),
    );
    final name = TextField(
      key: const Key('style-profile-name'),
      controller: owner._profileName,
      focusNode: owner._profileNameFocus,
      textInputAction: TextInputAction.done,
      decoration: InputDecoration(labelText: l10n.d('Naam'), isDense: true),
      onChanged: (_) => owner._rebuild(() => owner._profileTouched = true),
    );
    final actions = Wrap(
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [_newStyleButton(context, l10n), _styleProfileActions(l10n)],
    );
    return LayoutBuilder(
      key: owner._sectionKeys.putIfAbsent(
        l10n.t('styleProfile'),
        GlobalKey.new,
      ),
      builder: (context, constraints) {
        final fields = constraints.maxWidth < 570
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [picker, const SizedBox(height: 10), name],
              )
            : Row(
                children: [
                  Expanded(child: picker),
                  const SizedBox(width: 12),
                  Expanded(child: name),
                ],
              );
        if (constraints.maxWidth < 760 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [fields, const SizedBox(height: 10), actions],
          );
        }
        return Row(
          children: [
            Expanded(child: fields),
            const SizedBox(width: 12),
            actions,
          ],
        );
      },
    );
  }

  Widget _newStyleButton(BuildContext context, AppLocalizations l10n) {
    final menuWidth = math.min(272.0, MediaQuery.sizeOf(context).width - 48);
    final labelWidth = math.max(0.0, menuWidth - 32);
    return MenuAnchor(
      crossAxisUnconstrained: false,
      style: MenuStyle(
        maximumSize: WidgetStatePropertyAll(Size(menuWidth, double.infinity)),
      ),
      builder: (context, controller, _) => FilledButton.icon(
        key: const Key('style-profile-create'),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.add, size: 18),
        label: Text(l10n.d('Nieuwe stijl toevoegen')),
      ),
      menuChildren: [
        MenuItemButton(
          key: const Key('style-profile-create-standard'),
          onPressed: () => owner._createProfile(fromStandard: true),
          child: SizedBox(
            width: labelWidth,
            child: Text(l10n.d('Standaard'), overflow: TextOverflow.ellipsis),
          ),
        ),
        MenuItemButton(
          key: const Key('style-profile-create-copy'),
          onPressed: owner._createProfile,
          child: SizedBox(
            width: labelWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.d('Kopie maken en aanpassen'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  owner._originalName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _styleProfileActions(AppLocalizations l10n) {
    return PopupMenuButton<_StyleProfileAction>(
      key: const Key('style-profile-actions'),
      tooltip: l10n.d('Meer opties'),
      onSelected: (action) {
        switch (action) {
          case _StyleProfileAction.reset:
            owner._adoptProfile(owner.ref.read(settingsProvider).themeProfile);
          case _StyleProfileAction.import:
            unawaited(owner._importProfile());
          case _StyleProfileAction.export:
            unawaited(owner._exportProfile());
          case _StyleProfileAction.delete:
            owner._deleteProfile();
          case _StyleProfileAction.organization:
            OciServeOrgThemes.show(
              owner.context,
              current: owner._editedProfile(),
              onAdopt: (profile) {
                if (!owner.mounted) return;
                _commitEditedStyleProfile(owner);
                final added = profile.copyWith(
                  name: _uniqueStyleName(owner, profile.name),
                );
                owner._styleProfiles = [...owner._styleProfiles, added];
                owner._adoptProfile(added);
              },
            );
          case _StyleProfileAction.website:
            unawaited(_importWebsiteStyleFor(owner));
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _StyleProfileAction.import,
          child: Text(l10n.d('Profiel importeren')),
        ),
        PopupMenuItem(
          value: _StyleProfileAction.export,
          child: Text(l10n.d('Profiel exporteren')),
        ),
        if (WebsiteStyleDialog.supported)
          PopupMenuItem(
            value: _StyleProfileAction.website,
            child: Text(l10n.d('Stijl overnemen van website')),
          ),
        if (organizationAvailable)
          PopupMenuItem(
            value: _StyleProfileAction.organization,
            child: Text(l10n.d('Thema’s van de organisatie')),
          ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: _StyleProfileAction.reset,
          child: Text(l10n.d('Standaardprofiel laden')),
        ),
        PopupMenuItem(
          value: _StyleProfileAction.delete,
          // Niet op opgeslagen + ingebouwde profielen letten, maar op de werkkopie.
          enabled:
              owner._styleProfiles.length > 1 &&
              owner._styleProfiles.any((p) => p.name == owner._originalName),
          child: Text(l10n.d('Profiel verwijderen')),
        ),
      ],
    );
  }
}

/// Zet de editor terug in de werkkopie. Top-level: de dialoogklasse zit tegen
/// haar plafond, en dit is boekhouding van de lijst, geen widget.
void _commitEditedStyleProfile(_SettingsDialogState state) {
  final edited = state._editedProfile();
  final previousName = state._originalName;
  final name = _uniqueStyleName(state, edited.name, except: previousName);
  final stored = edited.copyWith(name: name);
  final index = state._styleProfiles.indexWhere(
    (p) => p.name == state._originalName,
  );
  if (index < 0) {
    state._styleProfiles = [...state._styleProfiles, stored];
  } else {
    state._styleProfiles = [
      for (var i = 0; i < state._styleProfiles.length; i++)
        if (i == index) stored else state._styleProfiles[i],
    ];
  }
  if (state._documentLayout.defaultStyle == previousName) {
    state._documentLayout.defaultStyle = name;
  }
  if (state._documentProfileName == previousName) {
    state._documentProfileName = name;
  }
  if (state._selectedApplicationProfileName == previousName) {
    state._selectedApplicationProfileName = name;
  }
  state._originalName = name;
  state._themeProfile = stored;
  state._profileName.text = name;
}

String _uniqueStyleName(
  _SettingsDialogState state,
  String raw, {
  String? except,
}) {
  final base = raw.trim().isEmpty ? 'Stijlprofiel' : raw.trim();
  final used = state._profiles
      .map((profile) => profile.name)
      .where((name) => name != except)
      .toSet();
  if (!used.contains(base)) return base;
  var index = 2;
  while (used.contains('$base $index')) {
    index++;
  }
  return '$base $index';
}

Future<void> _pickPresentationLogo(_SettingsDialogState state) =>
    _pickStyleLogo(
      state,
      dialogTitle: state.context.l10n.d('Logo kiezen'),
      // Een geïmporteerde merkstrook bevat het oude logo. Bij een bewuste
      // wissel moet die strook weg, anders blijft het vorige merk staan.
      apply: (path) =>
          state._themeProfile.copyWith(logoPath: path, clearBrandStrip: true),
    );

Future<void> _pickDarkPresentationLogo(_SettingsDialogState state) =>
    _pickStyleLogo(
      state,
      dialogTitle: state.context.l10n.d('Donker logo kiezen'),
      apply: (path) => state._themeProfile.copyWith(logoDarkPath: path),
    );

Future<void> _pickDocumentLogo(_SettingsDialogState state) => _pickStyleLogo(
  state,
  dialogTitle: state.context.l10n.d('Logo kiezen'),
  apply: (path) => state._themeProfile.copyWith(documentLogoPath: path),
);

Future<void> _pastePresentationLogo(_SettingsDialogState state) =>
    _pasteStyleLogo(
      state,
      // Zelfde merkstrook-redenatie als bij kiezen: een bewuste wissel ruimt
      // het ingesloten oude merk op.
      apply: (path) =>
          state._themeProfile.copyWith(logoPath: path, clearBrandStrip: true),
    );

Future<void> _pasteDarkPresentationLogo(_SettingsDialogState state) =>
    _pasteStyleLogo(
      state,
      apply: (path) => state._themeProfile.copyWith(logoDarkPath: path),
    );

Future<void> _pasteDocumentLogo(_SettingsDialogState state) => _pasteStyleLogo(
  state,
  apply: (path) => state._themeProfile.copyWith(documentLogoPath: path),
);

/// Plak een logo rechtstreeks van het klembord (#3003). Anders dan bij
/// "Kiezen" is er geen bronbestand om naar te verwijzen; de bytes gaan daarom
/// door dezelfde duurzame route als een ingesloten logo uit een
/// `.ocideckstyle`-import (`style_logos/` op desktop, `mem:` op web), zodat
/// het pad in het opgeslagen profiel na een herstart nog klopt.
Future<void> _pasteStyleLogo(
  _SettingsDialogState state, {
  required ThemeProfile Function(String path) apply,
}) async {
  Uint8List? bytes;
  try {
    bytes = await Pasteboard.image;
  } catch (e) {
    logWarning('SettingsDialog: afbeelding van klembord lezen mislukt', e);
  }
  if (!state.mounted) return;
  final l10n = state.context.l10n;
  if (bytes == null || bytes.isEmpty) {
    showErrorSnackBar(
      ScaffoldMessenger.of(state.context),
      l10n,
      l10n.d('Er staat geen afbeelding op het klembord'),
    );
    return;
  }
  final path = await state.ref
      .read(fileServiceProvider)
      .materializeImportedStyleLogo(
        bytes,
        profileName: state._themeProfile.name,
      );
  if (!state.mounted) return;
  if (path == null) {
    _reportRejectedStyleLogo(state);
    return;
  }
  state._rebuild(() {
    state._themeProfile = apply(path);
    state._profileTouched = true;
    rememberStyleEditorMemoryPins(state._themeProfile);
  });
}

/// Desktop bewaart het pad. Web leest bytes: `PlatformFile.path` bestaat
/// daar niet en een blob-adres zou na herladen nergens heen wijzen.
/// [supportsLocalProjectFolders] is die grens.
Future<void> _pickStyleLogo(
  _SettingsDialogState state, {
  required String dialogTitle,
  required ThemeProfile Function(String path) apply,
}) async {
  final file = await FilePicker.pickFile(
    dialogTitle: dialogTitle,
    type: FileType.image,
  );
  if (!state.mounted || file == null) return;
  final length = await file.length();
  if (!state.mounted) return;
  if (length == null ||
      length <= 0 ||
      length > FileService.maxStyleProfileLogoBytes) {
    _reportRejectedStyleLogo(state);
    return;
  }
  final Uint8List bytes;
  try {
    bytes = await file.readAsBytes();
  } catch (e) {
    logWarning('SettingsDialog: logo lezen mislukt', e);
    if (state.mounted) _reportRejectedStyleLogo(state);
    return;
  }
  if (!state.mounted || styleLogoFromBytes(bytes) == null) {
    if (state.mounted) _reportRejectedStyleLogo(state);
    return;
  }
  final String path;
  if (!supportsLocalProjectFolders) {
    try {
      final name = file.name.trim().isEmpty ? 'logo.png' : file.name;
      path = WebAssetStore.put(bytes, name: name);
    } on WebAssetBudgetExceeded {
      if (state.mounted) _reportRejectedStyleLogo(state);
      return;
    }
  } else {
    final picked = file.path;
    if (picked == null) return;
    path = picked;
  }
  state._rebuild(() {
    state._themeProfile = apply(path);
    state._profileTouched = true;
    rememberStyleEditorMemoryPins(state._themeProfile);
  });
}

void _reportRejectedStyleLogo(_SettingsDialogState state) {
  final l10n = state.context.l10n;
  showErrorSnackBar(
    ScaffoldMessenger.of(state.context),
    l10n,
    l10n.d(
      'Het logo is geen afbeelding of groter dan 8 MB. Kies een kleiner PNG, JPEG, GIF of WebP.',
    ),
  );
}

/// Exporteert [profile] en meldt de uitkomst aan de gebruiker.
///
/// Top-level en niet in `_SettingsDialogState`: het gebruikt niets van de
/// dialoogtoestand behalve wat het meekrijgt, en die klasse zit tegen haar
/// plafond. [stillMounted] blijft nodig omdat het scherm tijdens het exporteren
/// kan sluiten — de melding hoort dan achterwege te blijven, net als voorheen.
Future<void> _exportStyleProfileAndReport(
  FileService fileService,
  ThemeProfile profile, {
  required String? projectPath,
  required BuildContext context,
  required ScaffoldMessengerState messenger,
  required AppLocalizations l10n,
  required bool Function() stillMounted,
}) async {
  try {
    final outcome = await fileService.exportStyleProfile(
      profile,
      projectPath: projectPath,
      confirmPartial: (issues) => context.mounted
          ? _showStyleAssetReport(context, issues, exporting: true)
          : Future.value(false),
    );
    if (!stillMounted()) return;
    // Afbreken is stil; een geweigerde browserdownload niet — de gebruiker heeft
    // daar niets afgebroken en zou anders denken dat het bestand er is (#1902).
    if (outcome.downloadRefused) {
      showErrorSnackBar(
        messenger,
        l10n,
        l10n.d(
          'De browser heeft de download niet aangenomen. Sta downloads voor deze site toe en probeer het opnieuw.',
        ),
      );
      return;
    }
    if (!outcome.saved) return;
    messenger.showSnackBar(
      SnackBar(
        content: CopyableMessage(
          outcome.logoOmitted
              ? l10n.d(
                  'Stijlprofiel geëxporteerd — een eigen stijlafbeelding kon niet worden meegenomen',
                )
              : l10n.d('Stijlprofiel geëxporteerd'),
        ),
      ),
    );
  } catch (e) {
    logWarning('SettingsDialog: stijlprofiel exporteren mislukt', e);
    if (!stillMounted()) return;
    showErrorSnackBar(
      messenger,
      l10n,
      l10n.d('Stijlprofiel exporteren mislukt'),
    );
  }
}

Future<bool> _showStyleAssetReport(
  BuildContext context,
  List<StyleAssetIssue> issues, {
  required bool exporting,
}) async {
  final l10n = context.l10n;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.d('Niet overgenomen')),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final issue in issues.toSet())
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_styleAssetReportLine(l10n, issue)),
                  ),
                if (issues.any(
                  (issue) => issue.reason == StyleAssetReason.tooLarge,
                ))
                  Text(
                    l10n.d(
                      'De afbeelding is te groot. Kies een kleiner bestand.',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            if (exporting)
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.d('Annuleren')),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(exporting ? l10n.d('Doorgaan') : l10n.d('OK')),
            ),
          ],
        ),
      ) ??
      false;
}

String _styleAssetReportLine(AppLocalizations l10n, StyleAssetIssue issue) {
  final label = switch (issue.part) {
    StyleAssetPart.logo => l10n.d('Logo'),
    StyleAssetPart.logoDark => '${l10n.d('Logo')} (${l10n.d('Donker')})',
    StyleAssetPart.documentLogo => '${l10n.d('Logo')} (${l10n.d('Document')})',
    StyleAssetPart.brandStrip => l10n.d('Merkstrook'),
    StyleAssetPart.titleBackground => l10n.d('Titelachtergrond'),
    StyleAssetPart.contentBackground => l10n.d('Dia-achtergrond'),
    StyleAssetPart.closingImage =>
      '${l10n.d('Afbeelding')} (${l10n.d('Laatste slide')})',
    StyleAssetPart.bodyFont => l10n.d('Lettertype'),
    StyleAssetPart.headingFont => l10n.d('Kopletter'),
  };
  final reason = switch (issue.reason) {
    StyleAssetReason.unavailable => l10n.d('Bestand niet gevonden'),
    StyleAssetReason.tooLarge => l10n.d(
      'Dit bestand is te groot voor een stijlprofiel',
    ),
    StyleAssetReason.invalid => l10n.d('Bestand kon niet worden gelezen'),
    StyleAssetReason.notRestored => l10n.d('Niet overgenomen'),
    StyleAssetReason.external => l10n.d(
      'Gebruik de naam van een lettertype dat op je apparaat is geïnstalleerd.',
    ),
  };
  final detail = issue.detail?.trim();
  return [
    label,
    if (detail != null && detail.isNotEmpty) detail,
    reason,
  ].join(' · ');
}

String _styleFontPickerTitle(AppLocalizations l10n, bool heading) =>
    '${heading ? l10n.d('Kopletter') : l10n.d('Lettertype')} · ${l10n.d('Bestand kiezen')}';

Widget _styleFontFilesButton(
  _SettingsDialogState owner,
  AppLocalizations l10n, {
  required bool heading,
}) {
  return TextButton.icon(
    key: ValueKey(
      heading ? 'attach-style-heading-fonts' : 'attach-style-body-fonts',
    ),
    icon: const Icon(Icons.attach_file),
    label: Text(_styleFontPickerTitle(l10n, heading)),
    onPressed: () => _attachStyleFontFiles(owner, heading: heading),
  );
}

Future<void> _attachStyleFontFiles(
  _SettingsDialogState owner, {
  required bool heading,
}) async {
  final l10n = owner.context.l10n;
  final messenger = ScaffoldMessenger.of(owner.context);
  final current = owner._themeProfile;
  try {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['ttf', 'otf'],
      dialogTitle: _styleFontPickerTitle(l10n, heading),
    );
    if (picked.isEmpty ||
        !owner.mounted ||
        owner._themeProfile.name != current.name) {
      return;
    }
    if (picked.length > maxStyleFontFaces) {
      throw const FormatException('Too many font faces');
    }
    final faces = <Uint8List>[];
    for (final file in picked) {
      final length = await file.length();
      if (length == null || length > maxStyleFontBytes) {
        throw const FormatException('Invalid font file size');
      }
      faces.add(await file.readAsBytes());
    }
    final family = heading
        ? current.exportDocumentHeadingFontFamily
        : current.exportFontFamily;
    final alias = await registerStyleFontFamily(StyleFontFamily(family, faces));
    if (alias == null) {
      throw const FormatException('Invalid or non-shareable font');
    }
    if (!owner.mounted || owner._themeProfile.name != current.name) return;
    owner._rebuild(() {
      owner._themeProfile = heading
          ? owner._themeProfile.copyWith(
              documentHeadingFontFamily: alias,
              preferredDocumentHeadingFontFamily: family,
            )
          : owner._themeProfile.copyWith(
              fontFamily: alias,
              preferredFontFamily: family,
            );
      owner._profileTouched = true;
    });
  } catch (error) {
    logWarning('Style font selection failed', error);
    if (owner.mounted) {
      showErrorSnackBar(
        messenger,
        l10n,
        l10n.d('Bestand kon niet worden gelezen'),
      );
    }
  }
}

Future<void> _importWebsiteStyleFor(_SettingsDialogState state) async {
  final files = state.ref.read(fileServiceProvider);
  final imported = await WebsiteStyleDialog.show(
    state.context,
    save: (selection) => _storeWebsiteStyleImages(files, selection),
  );
  if (!state.mounted || imported == null) return;
  _commitEditedStyleProfile(state);
  final saved = imported.copyWith(name: _uniqueStyleName(state, imported.name));
  state._styleProfiles = [...state._styleProfiles, saved];
  state._adoptProfile(saved);
  ScaffoldMessenger.of(state.context).showSnackBar(
    SnackBar(
      content: Text(
        state.context.l10n.d(
          'Stijl toegevoegd. Klik op Opslaan om het profiel te bewaren.',
        ),
      ),
    ),
  );
}

Future<ThemeProfile> _storeWebsiteStyleImages(
  FileService files,
  WebsiteStyleSelection selection,
) async {
  final profile = selection.profile;
  final paths = <WebsiteStyleImage, String>{};
  for (final entry in selection.images.entries) {
    final path = await files.materializeImportedStyleLogo(
      entry.value,
      profileName: '${profile.name} ${entry.key.name}',
    );
    if (path == null) {
      throw const FormatException('Website image was not saved');
    }
    paths[entry.key] = path;
  }
  return profile.copyWith(
    logoPath: paths[WebsiteStyleImage.logo],
    slideBackgroundImages: {
      'title': ?paths[WebsiteStyleImage.title],
      'content': ?paths[WebsiteStyleImage.content],
    },
  );
}
