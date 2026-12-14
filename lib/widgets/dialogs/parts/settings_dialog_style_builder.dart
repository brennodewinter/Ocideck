// Part of the settings_dialog library — see ../settings_dialog.dart.
// De compacte stijlbouwer met afzonderlijke document- en presentatievlakken.
part of '../settings_dialog.dart';

List<ThemeProfile> _availableStyleProfiles(List<ThemeProfile> stored) {
  final seen = <String>{};
  return AppLocalizations.sortByDisplayName([
    for (final profile in stored)
      if (seen.add(profile.name)) profile,
    // Toon nieuwe presets ook aan bestaande installaties, zonder de provider
    // te muteren voordat de gebruiker Opslaan kiest.
    for (final profile in ThemeProfile.builtIns)
      if (seen.add(profile.name)) profile,
  ], (profile) => profile.name);
}

double _settingsDialogWidth({
  required double scale,
  required double screenWidth,
  required double availableWidth,
  required bool styleBuilder,
}) => math
    .min(
      math.max(
        640.0,
        math.min((styleBuilder ? 1240.0 : 920.0) * scale, screenWidth * 0.92),
      ),
      availableWidth,
    )
    .toDouble();

/// De volgorde van de instellingen en de doelen voor de snelnavigatie.
List<String> _styleSections(AppLocalizations l10n, _StyleSurface surface) =>
    switch (surface) {
      _StyleSurface.general => [
        l10n.d('Kleuren'),
        l10n.d('Lettertype'),
        l10n.d('Logo'),
        l10n.d('Checklist'),
        l10n.d('Tabel'),
        l10n.d('Broncode'),
        l10n.d('Severity (bevindingen)'),
      ],
      _StyleSurface.document => [
        l10n.d('Tekst'),
        l10n.d('Afwijkend logo'),
        l10n.d('Kop- en voettekst'),
      ],
      _StyleSurface.presentation => [
        l10n.d('Titeldia'),
        l10n.d('Logo positie'),
        l10n.d('Footer'),
        l10n.d('Laatste slide'),
        l10n.d('Animatie'),
      ],
    };

_StyleSurface? _styleSurfaceForSection(AppLocalizations l10n, String section) {
  for (final surface in _StyleSurface.values) {
    if (_styleSections(l10n, surface).contains(section)) return surface;
  }
  return null;
}

/// De kleurvelden die alléén op een dia bestaan. Alle andere ankers zitten in
/// het algemene vlak; een lijst van de uitzonderingen blijft klein en is dus de
/// kant die je bijhoudt.
const _slideOnlyThemeFields = {
  'titleBackgroundColor',
  'titleTextColor',
  'sectionBackgroundColor',
};

/// Dezelfde uitzonderingslijst, maar voor het documentvlak: de kopkleur van een
/// document, en de tekst- en achtergrondkleur van de kop- en voetband. Zonder
/// deze lijst landde een contrastsprong op het algemene vlak, waar het veld
/// niet staat — en dan lijkt de melding nergens heen te wijzen.
const _documentOnlyThemeFields = {
  'documentHeadingColor',
  'documentBandTextColor',
  'documentBandBackgroundColor',
};

_StyleSurface _styleSurfaceForField(String field) {
  if (_slideOnlyThemeFields.contains(field)) return _StyleSurface.presentation;
  if (_documentOnlyThemeFields.contains(field)) return _StyleSurface.document;
  return _StyleSurface.general;
}

/// Zelfstandige bouwer: houdt de omvang van de instellingen-State begrensd.
class _DocumentStyleBuilder {
  const _DocumentStyleBuilder(this.owner);

  final _SettingsDialogState owner;

  BuildContext get context => owner.context;
  ThemeProfile get _themeProfile => owner._themeProfile;
  set _themeProfile(ThemeProfile value) => owner._themeProfile = value;
  bool get _stylePreviewShowsContent => owner._stylePreviewShowsContent;
  set _stylePreviewShowsContent(bool value) =>
      owner._stylePreviewShowsContent = value;
  set _profileTouched(bool value) => owner._profileTouched = value;
  bool get mounted => owner.mounted;

  void _rebuild(VoidCallback fn) => owner._rebuild(fn);
  Future<String?> _pickHexColor(String value) => owner._pickHexColor(value);
  Widget _sectionTitle(String title) => owner._sectionTitle(title);
  Widget _fontSection() => owner._fontSection();
  Widget _presentationStyleDivider(String title) =>
      owner._presentationStyleDivider(title);
  List<Widget> _sharedColorFields(Map<String, SlideQualityIssue> contrast) =>
      owner._sharedColorFields(contrast);
  List<Widget> _specializedColorFields(
    Map<String, SlideQualityIssue> contrast,
  ) => [
    ...owner._checklistColorSettings(contrast),
    ...owner._tableColorSettings(contrast),
    ...owner._codeColorSettings(contrast),
    ...owner._severityColorSettings(),
  ];
  List<Widget> _slideColorChildren() => owner._slideColorChildren();
  Widget _themeColorAnchor(String field, Widget child) =>
      owner._themeColorAnchor(field, child);
  Map<String, SlideQualityIssue> _themeContrastByField() =>
      owner._themeContrastByField();
  Widget _colorWithContrastWarning(
    Widget colorSetting,
    String field,
    Map<String, SlideQualityIssue> contrast,
  ) => owner._colorWithContrastWarning(colorSetting, field, contrast);
  List<Widget> _animationSettings() => owner._animationSettings();
  List<Widget> _sharedLogoChildren() => owner._sharedLogoChildren();
  List<Widget> _slideLogoPositionChildren() =>
      owner._slideLogoPositionChildren();
  List<Widget> _footerSettings() => owner._footerSettings();
  List<Widget> _closingSlideSettings() => owner._closingSlideSettings();

  Widget _surfaceSelector(AppLocalizations l10n, _StyleSurface surface) => Wrap(
    spacing: 6,
    runSpacing: 4,
    children: [
      for (final value in _StyleSurface.values)
        ChoiceChip(
          selected: surface == value,
          showCheckmark: false,
          label: Text(
            value.label(l10n),
            key: Key('style-surface-${value.name}'),
          ),
          onSelected: (_) => _rebuild(() => owner._styleSurface = value),
        ),
    ],
  );

  Widget _surfaceHint(AppLocalizations l10n, _StyleSurface surface) => Text(
    surface.hint(l10n),
    key: const Key('style-surface-hint'),
    style: Theme.of(context).textTheme.bodySmall,
  );

  Widget _surfaceEditor(AppLocalizations l10n, _StyleSurface surface) =>
      switch (surface) {
        _StyleSurface.general => _generalStyleSettings(l10n),
        _StyleSurface.document => _documentStyleSettings(l10n),
        _StyleSurface.presentation => _presentationStyleSettings(l10n),
      };

  Widget _surfacePreview(AppLocalizations l10n, _StyleSurface surface) =>
      switch (surface) {
        _StyleSurface.general => _generalStylePreview(l10n),
        _StyleSurface.document => _documentStylePreview(l10n),
        _StyleSurface.presentation => _presentationStylePreview(l10n),
      };

  /// Het algemene vlak: alles wat een document én een presentatie draagt.
  Widget _generalStyleSettings(AppLocalizations l10n) {
    final contrast = _themeContrastByField();
    return Material(
      key: const Key('general-style-editor'),
      color: AppTheme.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: AppTheme.slate300),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _sectionTitle(l10n.d('Kleuren')),
            const SizedBox(height: 8),
            ..._sharedColorFields(contrast),
            _presentationStyleDivider(l10n.d('Lettertype')),
            const SizedBox(height: 8),
            _fontSection(),
            _styleFontFilesButton(owner, l10n, heading: false),
            _localStyleFontField(
              l10n,
              _themeProfile,
              (profile) => _rebuild(() {
                _themeProfile = profile;
                _profileTouched = true;
              }),
            ),
            // De letter die de huisstijl écht vraagt (#2119): een export noemt
            // hem als eerste; op het scherm blijft de keuze hierboven staan.
            _PreferredFontField(
              key: const Key('preferred-font-family'),
              value: _themeProfile.preferredFontFamily,
              label: l10n.d('Gewenst lettertype (export)'),
              helper: l10n.d(
                'De letter die Word, LibreOffice of een browser gebruikt als die hem heeft; hierboven staat wat OciDeck zelf toont.',
              ),
              onChanged: (value) => _rebuild(() {
                _themeProfile = value == null
                    ? _themeProfile.copyWith(clearPreferredFontFamily: true)
                    : _themeProfile.copyWith(preferredFontFamily: value);
                _profileTouched = true;
              }),
            ),
            // Het logo deelt het documentvlak mee — alleen een afwijkend
            // documentlogo en de positie op de dia staan op de eigen vlakken.
            _presentationStyleDivider(l10n.d('Logo')),
            ..._sharedLogoChildren(),
            ..._specializedColorFields(contrast),
          ],
        ),
      ),
    );
  }

  /// Het documentvlak: wat alleen op een blad bestaat — een eigen logo, een
  /// kop- en voetregel en de paginanummering.
  ///
  /// De contrastmeldingen komen uit één analyse voor het hele vlak. Zowel de
  /// kopkleur als de bandtekst vraagt ernaar, en dit vlak tekent ze allebei;
  /// zou elk veld zijn eigen analyse starten, dan draaide die bij élke
  /// kleurbewerking dubbel.
  Widget _documentStyleSettings(AppLocalizations l10n) {
    final contrast = _themeContrastByField();
    return Material(
      key: const Key('document-style-editor'),
      color: AppTheme.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: AppTheme.slate300),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Niet "Lettertype": dat is de sectie van het algemene vlak, waar het
            // lettertype zelf staat. Twee secties met dezelfde kop zouden ook
            // hetzelfde zoekanker dragen, en dan landt een treffer op het
            // verkeerde vlak.
            _sectionTitle(l10n.d('Tekst')),
            const SizedBox(height: 8),
            ..._documentFontSizeSettings(l10n),
            ..._documentHeadingFontControls(
              l10n,
              _themeProfile,
              (profile) => _rebuild(() {
                _themeProfile = profile;
                _profileTouched = true;
              }),
            ),
            _styleFontFilesButton(owner, l10n, heading: true),
            _themeColorAnchor(
              'documentHeadingColor',
              _colorWithContrastWarning(
                _styleColorField(
                  l10n.d('Kop'),
                  _themeProfile.effectiveDocumentHeadingColor,
                  (value) => _themeProfile = _themeProfile.copyWith(
                    documentHeadingColor: value,
                  ),
                  key: const Key('document-heading-color'),
                ),
                'documentHeadingColor',
                contrast,
              ),
            ),
            _presentationStyleDivider(l10n.d('Afwijkend logo')),
            ..._documentLogoSettings(this, l10n),
            _presentationStyleDivider(l10n.d('Kop- en voettekst')),
            ..._documentChromeSettings(l10n, contrast),
          ],
        ),
      ),
    );
  }

  /// De basislettergrootte van een document.
  ///
  /// Alleen hier, want alleen een blad heeft een vaste lettermaat: een dia
  /// schaalt haar tekst naar het 16:9-kader. De koppen, de noten en de
  /// tijdlijnkaartjes verhouden zich tot deze maat, dus één schuif verzet de
  /// hele typografie van het document — in de weergave, in het schrijfvlak, in
  /// de paginaverdeling en in de export.
  List<Widget> _documentFontSizeSettings(AppLocalizations l10n) {
    final size = clampDocumentBodyFontSize(_themeProfile.documentBodyFontSize);
    return [
      Text(
        // Placeholder, geen interpolatie in de bronsleutel: een string mét
        // ingebakken waarde is per definitie onvertaalbaar, en dezelfde vorm
        // draagt de celopvulling hierboven al.
        l10n
            .d('Basislettergrootte: {pt} pt')
            .replaceAll('{pt}', size.toStringAsFixed(1)),
        style: const TextStyle(fontSize: 13),
      ),
      Slider(
        key: const Key('document-body-font-size'),
        value: size,
        min: kDocumentMinBodyFontSize,
        max: kDocumentMaxBodyFontSize,
        divisions: ((kDocumentMaxBodyFontSize - kDocumentMinBodyFontSize) * 2)
            .round(),
        label: size.toStringAsFixed(1),
        onChanged: (value) => _rebuild(() {
          _themeProfile = _themeProfile.copyWith(
            documentBodyFontSize: clampDocumentBodyFontSize(value),
          );
          _profileTouched = true;
        }),
      ),
      const SizedBox(height: 4),
      Text(
        l10n.d(
          'Koppen, voetnoten en tijdlijnkaarten schalen mee met deze maat.',
        ),
        style: TextStyle(fontSize: 11, color: AppTheme.slate400),
      ),
    ];
  }

  List<Widget> _documentChromeSettings(
    AppLocalizations l10n,
    Map<String, SlideQualityIssue> contrast,
  ) => [
    TextFormField(
      key: Key('document-header-${_themeProfile.name}'),
      initialValue: _themeProfile.documentHeaderText,
      minLines: 2,
      maxLines: 4,
      decoration: InputDecoration(
        labelText: '${l10n.d('Koptekst')} · ${l10n.t('markdownMode')}',
        helperText: l10n.d('Gebruik {naam} in de kop- of voettekst.'),
        isDense: true,
      ),
      onChanged: (value) => _rebuild(() {
        _themeProfile = _themeProfile.copyWith(documentHeaderText: value);
        _profileTouched = true;
      }),
    ),
    const SizedBox(height: 12),
    TextFormField(
      key: Key('document-footer-${_themeProfile.name}'),
      initialValue: _themeProfile.documentFooterText,
      minLines: 2,
      maxLines: 4,
      decoration: InputDecoration(
        labelText: '${l10n.d('Footertekst')} · ${l10n.t('markdownMode')}',
        helperText: l10n.d('Gebruik {naam} in de kop- of voettekst.'),
        isDense: true,
      ),
      onChanged: (value) => _rebuild(() {
        _themeProfile = _themeProfile.copyWith(documentFooterText: value);
        _profileTouched = true;
      }),
    ),
    ChromeFontSizeSliders(
      profile: _themeProfile,
      document: true,
      onProfileChanged: (profile) => _rebuild(() {
        _themeProfile = profile;
        _profileTouched = true;
      }),
    ),
    _themeColorAnchor(
      'documentBandTextColor',
      _colorWithContrastWarning(
        _styleColorField(
          l10n.d('Tekst'),
          _themeProfile.effectiveDocumentBandTextColor,
          (value) => _themeProfile = _themeProfile.copyWith(
            documentBandTextColor: value,
          ),
          key: const Key('document-band-text-color'),
        ),
        'documentBandTextColor',
        contrast,
      ),
    ),
    _themeColorAnchor(
      'documentBandBackgroundColor',
      _colorWithContrastWarning(
        _styleColorField(
          l10n.d('Achtergrond'),
          _themeProfile.effectiveDocumentBandBackgroundColor,
          (value) => _themeProfile = _themeProfile.copyWith(
            documentBandBackgroundColor: value,
          ),
          key: const Key('document-band-background-color'),
        ),
        'documentBandBackgroundColor',
        contrast,
      ),
    ),
    CheckboxListTile(
      key: const Key('document-page-numbers'),
      value: _themeProfile.documentShowPageNumbers,
      onChanged: (value) => _rebuild(() {
        _themeProfile = _themeProfile.copyWith(
          documentShowPageNumbers: value ?? false,
        );
        _profileTouched = true;
      }),
      title: Text(
        l10n.d('Paginanummers tonen (rechtsonder)'),
        style: const TextStyle(fontSize: 13),
      ),
      contentPadding: EdgeInsets.zero,
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
    ),
  ];

  /// Het presentatievlak: wat alleen een dia heeft — de titel- en sectiebalk,
  /// het dialogo, de footer, de slotdia en de animatieduur.
  Widget _presentationStyleSettings(AppLocalizations l10n) => Material(
    key: const Key('presentation-style-editor'),
    color: AppTheme.paper,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: BorderSide(color: AppTheme.slate300),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle(l10n.d('Titeldia')),
          const SizedBox(height: 8),
          ..._slideColorChildren(),
          _presentationStyleDivider(l10n.d('Logo positie')),
          ..._slideLogoPositionChildren(),
          _presentationStyleDivider(l10n.d('Footer')),
          ..._footerSettings(),
          _presentationStyleDivider(l10n.d('Laatste slide')),
          ..._closingSlideSettings(),
          _presentationStyleDivider(l10n.d('Animatie')),
          ..._animationSettings(),
        ],
      ),
    ),
  );

  Widget _styleColorField(
    String label,
    String value,
    ValueChanged<String> onChanged, {
    Key? key,
  }) {
    final color = AppTheme.parseHexColor(value);
    return InkWell(
      key: key,
      onTap: () async {
        final picked = await _pickHexColor(value);
        if (picked == null || !mounted) return;
        _rebuild(() {
          onChanged(picked);
          _profileTouched = true;
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.slate300),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
            Text(
              value.toUpperCase(),
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.slate600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.edit_outlined, color: AppTheme.slate500, size: 16),
          ],
        ),
      ),
    );
  }
}

List<DropdownMenuItem<String>> _styleLogoPositions(AppLocalizations l10n) => [
  DropdownMenuItem(value: 'top-left', child: Text(l10n.d('Linksboven'))),
  DropdownMenuItem(value: 'top-center', child: Text(l10n.d('Middenboven'))),
  DropdownMenuItem(value: 'top-right', child: Text(l10n.d('Rechtsboven'))),
  DropdownMenuItem(value: 'bottom-left', child: Text(l10n.d('Linksonder'))),
  DropdownMenuItem(value: 'bottom-right', child: Text(l10n.d('Rechtsonder'))),
];

/// Het afwijkende documentlogo: gedeeld-schakelaar plus, bij een eigen
/// keuze, kiezer/plakker/verwijderaar en een eigen positie en maat.
/// Top-level: houdt _DocumentStyleBuilder binnen zijn klasseplafond.
List<Widget> _documentLogoSettings(
  _DocumentStyleBuilder builder,
  AppLocalizations l10n,
) {
  final shared = builder._themeProfile.documentLogoPath == null;
  return [
    SwitchListTile(
      key: const Key('document-logo-shared'),
      value: shared,
      onChanged: (value) => builder._rebuild(() {
        builder._themeProfile = value
            ? builder._themeProfile.copyWith(clearDocumentLogoOverride: true)
            : builder._themeProfile.copyWith(
                documentLogoPath: builder._themeProfile.logoPath ?? '',
              );
        builder._profileTouched = true;
      }),
      title: Text(
        '${l10n.d('Logo')}: ${l10n.d('Presentatie')} + ${l10n.d('Document')}',
        style: const TextStyle(fontSize: 13),
      ),
      contentPadding: EdgeInsets.zero,
      dense: true,
    ),
    if (!shared) ...[
      Column(
        children: [
          Row(
            children: [
              Container(
                key: const Key('document-logo-preview'),
                width: 64,
                height: 52,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: AppTheme.slate100,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: AppTheme.slate300),
                ),
                child: ThemeProfileLogo(
                  profile: builder._themeProfile,
                  logoPath: builder._themeProfile.documentLogoPath,
                  width: 54,
                  height: 42,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _pathBox(
                  builder.owner.context,
                  builder._themeProfile.documentLogoPath?.isNotEmpty == true
                      ? builder.owner._profileImageLabel(
                          builder._themeProfile.documentLogoPath!,
                        )
                      : l10n.d('Geen logo ingesteld'),
                  muted:
                      builder._themeProfile.documentLogoPath?.isNotEmpty !=
                      true,
                ),
              ),
            ],
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 4,
            children: [
              ElevatedButton.icon(
                onPressed: () => _pickDocumentLogo(builder.owner),
                icon: const Icon(Icons.image_outlined, size: 16),
                label: Text(l10n.d('Kiezen')),
              ),
              Tooltip(
                message: l10n.d('Plak logo van klembord'),
                child: OutlinedButton.icon(
                  key: const Key('document-logo-paste'),
                  onPressed: () => _pasteDocumentLogo(builder.owner),
                  icon: const Icon(Icons.content_paste, size: 16),
                  label: Text(l10n.d('Plakken')),
                ),
              ),
              if (builder._themeProfile.documentLogoPath?.isNotEmpty == true)
                IconButton(
                  onPressed: () => builder._rebuild(() {
                    builder._themeProfile = builder._themeProfile.copyWith(
                      documentLogoPath: '',
                    );
                    builder._profileTouched = true;
                  }),
                  icon: const Icon(Icons.clear, size: 18),
                  tooltip: l10n.d('Verwijder logo'),
                ),
            ],
          ),
        ],
      ),
      const SizedBox(height: 14),
    ],
    DropdownButtonFormField<String>(
      key: const Key('document-logo-position'),
      isExpanded: true,
      initialValue: builder._themeProfile.documentLogoPosition,
      decoration: InputDecoration(
        labelText: l10n.d('Logo positie'),
        isDense: true,
      ),
      items: _styleLogoPositions(l10n),
      onChanged: (value) {
        if (value == null) return;
        builder._rebuild(() {
          builder._themeProfile = builder._themeProfile.copyWith(
            documentLogoPosition: value,
          );
          builder._profileTouched = true;
        });
      },
    ),
    const SizedBox(height: 12),
    TextFormField(
      key: Key('document-logo-size-${builder._themeProfile.name}'),
      initialValue: builder._themeProfile.effectiveDocumentLogoSize.toString(),
      decoration: InputDecoration(labelText: l10n.d('Logo px'), isDense: true),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (raw) {
        final size = int.tryParse(raw);
        if (size == null) return;
        builder._rebuild(() {
          builder._themeProfile = builder._themeProfile.copyWith(
            documentLogoSize: size.clamp(32, 480),
          );
          builder._profileTouched = true;
        });
      },
    ),
  ];
}
