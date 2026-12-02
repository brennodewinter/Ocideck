// Part of the settings_dialog library — see ../settings_dialog.dart.
// Zoeken door de instellingen. Er zijn er inmiddels te veel om te onthouden
// waar iets staat, dus je moet erop kunnen zoeken in plaats van te moeten weten
// onder welk tabblad de bouwers het hebben gehangen.
//
// De ankers komen gratis: élke sectiekop loopt door _sectionTitle, dus die
// registreert daar zijn eigen GlobalKey. Een treffer schakelt naar het tabblad,
// scrollt de sectie in beeld en laat hem oplichten — zonder dat er ergens in de
// tabbladen een regel voor hoefde te veranderen.
part of '../settings_dialog.dart';

/// Eén doorzoekbare instelling: waar hij staat, en waarop hij te vinden is.
///
/// [label] en [section] zijn de Nederlandse bronteksten — exact dezelfde
/// literals die de tabbladen aan `l10n.d(...)` geven. Ze worden hier opnieuw
/// door `d()` gehaald, zodat zoeken en ankeren in elke taal op dezelfde
/// vertaalde tekst uitkomen als wat er op het scherm staat.
///
/// Een handvol koppen en labels komt uit de oudere sleuteltabel (`l10n.t`) in
/// plaats van uit een Nederlandse bronstring. Daarvoor zijn [labelKey] en
/// [sectionKey]: staat er een sleutel, dan wint die. Zonder dat onderscheid
/// zou het anker in het Nederlands toevallig kloppen en in elke andere taal
/// stilletjes mis grijpen.
class SettingsSearchEntry {
  /// De titel van de instelling, zoals hij in het tabblad staat.
  final String? label;

  /// Idem, maar uit de sleuteltabel (`l10n.t`).
  final String? labelKey;

  /// De sectiekop erboven; tevens het anker om naartoe te scrollen. `null` voor
  /// de handvol instellingen die onder geen enkele kop hangen — die springen
  /// naar het tabblad zonder te scrollen.
  final String? section;

  /// Idem, maar uit de sleuteltabel (`l10n.t`).
  final String? sectionKey;

  /// Het tabblad waar deze instelling op staat.
  final SettingsSection tab;

  /// Extra zoektermen die níét op het scherm staan — synoniemen en de woorden
  /// die iemand intypt als hij de officiële term niet kent ("video", "youtube",
  /// "lettertype"). Nederlandstalig; ze staan naast de vertaalde tekst.
  final List<String> keywords;

  /// Of deze ingang bij de module Informatieveiligheid hoort.
  ///
  /// Staat die module uit, dan wordt de bijbehorende instelling niet getekend —
  /// en dan hoort hij ook niet vindbaar te zijn. Een treffer die naar een blok
  /// springt dat er niet staat, is verwarrender dan de instelling die we net
  /// hebben weggehaald (#648).
  final bool infoSafetyOnly;

  /// Of deze ingang alleen bestaat wanneer de module AI-assistentie aan staat
  /// (#731). Zelfde reden als [infoSafetyOnly]: een treffer die naar een
  /// verborgen tabblad springt is erger dan geen treffer.
  ///
  /// Bewust een tweede vlag en geen moduleregister. `info_safety_provider.dart`
  /// belooft dat register "wanneer er een tweede module komt"; die tweede is
  /// dit niet in de zin die daar bedoeld wordt — AI draagt zijn eigen state
  /// (`AiSettings`), er komt geen kopie van het reveal-patroon bij, en twee
  /// vlaggen zijn goedkoper dan een register dat twee klanten bedient. Komt er
  /// een derde, dan is dít de plek die het eerst pijn doet.
  final bool aiOnly;

  /// Of deze ingang bij het tabblad Integraties hoort. Dat tabblad is OpenKAT
  /// en bestaat alleen op desktop met de module Importeren onthuld (zie
  /// [SettingsSection.navItems]). Zelfde reden als [infoSafetyOnly]: een treffer
  /// naar een tabblad dat er niet is, is erger dan geen treffer — en op web is
  /// dat tabblad er nooit.
  final bool integrationsOnly;

  const SettingsSearchEntry({
    required this.tab,
    this.label,
    this.labelKey,
    this.section,
    this.sectionKey,
    this.keywords = const [],
    this.infoSafetyOnly = false,
    this.aiOnly = false,
    this.integrationsOnly = false,
  });

  String resolvedLabel(AppLocalizations l10n) =>
      labelKey != null ? l10n.t(labelKey!) : l10n.d(label ?? '');

  /// De sectietekst zoals `_sectionTitle` hem kreeg — en dus zoals het anker
  /// geregistreerd staat. Leeg wanneer de instelling onder geen kop hangt.
  String resolvedSection(AppLocalizations l10n) => sectionKey != null
      ? l10n.t(sectionKey!)
      : (section == null ? '' : l10n.d(section!));
}

extension _SettingsSearch on _SettingsDialogState {
  /// De sectiekop. Het anker en het oplichten zitten in
  /// [SettingsSectionTitle]; die haalt beide uit [SettingsSectionAnchors],
  /// zodat een paneel er geen toegang tot de venstertoestand voor nodig heeft.
  Widget _sectionTitle(String text) => SettingsSectionTitle(text);

  Widget _settingsSearchField() {
    final l10n = context.l10n;
    // Vaste 260 px liep over op smal web (600×600: 8 px, 320×568: 54 px) omdat
    // de kop-Row de zoekveldbreedte niet kon krimpen — #1885. ConstrainedBox
    // met een maximum laat het veld meebuigen; de Flexible in _contentHeader
    // geeft het de ruimte die over is.
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxWidth: 260,
        maxHeight: 36,
        minHeight: 36,
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (v) => _rebuild(() => _searchQuery = v.trim()),
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          isDense: true,
          hintText: l10n.d('Zoek een instelling'),
          hintStyle: TextStyle(fontSize: 13, color: AppTheme.slate400),
          prefixIcon: const Icon(Icons.search, size: 18),
          prefixIconConstraints: const BoxConstraints(minWidth: 34),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear, size: 16),
                  splashRadius: 14,
                  tooltip: l10n.t('cancel'),
                  onPressed: _clearSettingsSearch,
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppTheme.iceBlue),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppTheme.iceBlue),
          ),
        ),
      ),
    );
  }

  void _clearSettingsSearch() {
    _searchController.clear();
    _rebuild(() => _searchQuery = '');
  }

  /// Treffers, gerangschikt op waar de zoekterm in de tekst begint — een
  /// instelling die ermee begint staat boven een die hem ergens middenin heeft.
  List<SettingsSearchEntry> _settingsSearchHits(AppLocalizations l10n) {
    final q = AppLocalizations.sortKey(_searchQuery);
    if (q.isEmpty) return const [];

    // Wat niet getekend wordt, wordt niet gevonden. Een treffer die naar een
    // verborgen blok springt is verwarrender dan de instelling die er niet is.
    final revealed = ref.watch(infoSafetyRevealProvider);
    // Uit het formulier, net als de zijbalk: zet je de module aan en zoek je
    // meteen daarna, dan hoort de backend-instelling al vindbaar te zijn.
    final aiRevealed = _ai.revealsConfig;
    // Integraties bestaat zodra dit platform een koppeling kan gebruiken
    // (OpenKAT is altijd in het register; op web zichtbaar maar uitgeschakeld).
    final integrationsRevealed = ref.watch(anyIntegrationAvailableProvider);

    final scored = <({int score, SettingsSearchEntry entry})>[];
    for (final entry in kSettingsSearchIndex) {
      if (entry.infoSafetyOnly && !revealed) continue;
      if (entry.aiOnly && !aiRevealed) continue;
      if (entry.integrationsOnly && !integrationsRevealed) continue;
      var best = -1;
      final haystack = [
        entry.resolvedLabel(l10n),
        entry.resolvedSection(l10n),
        ...entry.keywords,
      ];
      for (final hay in haystack) {
        if (hay.isEmpty) continue;
        final i = AppLocalizations.sortKey(hay).indexOf(q);
        if (i >= 0 && (best < 0 || i < best)) best = i;
      }
      if (best >= 0) scored.add((score: best, entry: entry));
    }
    scored.sort((a, b) => a.score.compareTo(b.score));
    return [for (final s in scored) s.entry];
  }

  Widget _settingsSearchResults(AppLocalizations l10n) {
    final hits = _settingsSearchHits(l10n);

    return Material(
      color: AppTheme.slate50,
      child: hits.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  l10n.d('Geen instelling gevonden'),
                  style: TextStyle(fontSize: 13, color: AppTheme.slate500),
                ),
              ),
            )
          : _OverflowHints(
              thumbColor: AppTheme.slate500,
              builder: (context, controller) => ListView.builder(
                controller: controller,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: hits.length,
                itemBuilder: (context, i) {
                  final entry = hits[i];
                  final tab = entry.tab.label(l10n);
                  final section = entry.resolvedSection(l10n);
                  return ListTile(
                    dense: true,
                    title: Text(
                      entry.resolvedLabel(l10n),
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      section.isEmpty ? tab : '$tab › $section',
                      style: TextStyle(fontSize: 11, color: AppTheme.slate500),
                    ),
                    trailing: const Icon(Icons.arrow_forward, size: 16),
                    onTap: () => _jumpToSetting(entry, l10n),
                  );
                },
              ),
            ),
    );
  }

  /// Spring naar de instelling: eerst het tabblad, dán pas scrollen — het anker
  /// van een niet-getoond tabblad heeft nog geen plek op het scherm.
  void _jumpToSetting(SettingsSearchEntry entry, AppLocalizations l10n) {
    final section = entry.resolvedSection(l10n);
    _clearSettingsSearch();
    _rebuild(() {
      _selectedTab = entry.tab;
      _highlightedSection = section.isEmpty ? null : section;
      if (entry.tab == SettingsSection.presentation) {
        _stylePreviewOnly = false;
        if (section == l10n.d('Cockpit-kleurschema')) {
          _styleSurface = _StyleSurface.presentation;
          _styleCockpitSearch++;
        } else {
          _styleSurface =
              _styleSurfaceForSection(l10n, section) ?? _styleSurface;
        }
      }
      // Een treffer in een verbindingssoort klapt de bovenste verbinding van
      // die soort open. Zonder dit staat het anker niet in de boom en scrollt
      // de sprong nergens naartoe — de gebruiker belandt op het tabblad en mag
      // zelf gaan zoeken. De bovenste, want dat is ook de verbinding die de app
      // als standaard gebruikt.
      if (entry.tab == SettingsSection.storage) {
        final kind = StorageConnectionKind.values
            .where((k) => k.sectionSource == entry.section)
            .firstOrNull;
        _expandedConnectionId = kind == null
            ? null
            : _connections.where((c) => c.kind == kind).firstOrNull?.id;
      }
    });
    if (section.isEmpty) return; // hangt onder geen kop: tabblad is genoeg

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _sectionKeys[section]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.15,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted && _highlightedSection == section) {
        _rebuild(() => _highlightedSection = null);
      }
    });
  }
}
