// Part of the settings_dialog library — see ../settings_dialog.dart.
// Split out for navigability (the style-profile tab); all imports live in
// the main library file. Instance methods relocate verbatim into an extension on
// _SettingsDialogState — same library, same members, no behaviour change.
part of '../settings_dialog.dart';

/// Voor welk vlak de instellingen in beeld staan.
///
/// Een stijlprofiel draagt drie soorten instellingen, en die liepen door
/// elkaar: het lettertype en de basiskleuren gelden overal, een titelbalk
/// bestaat alleen op een dia, en een koptekst alleen op een blad. Wie de
/// documentkant openzette kreeg tóch de dia-kleuren te zien, met een
/// schakelaar ("Logo: presentatie + document") die moest uitleggen wat waar
/// gold.
///
/// Vandaar deze drie: [general] is wat beide vlakken dragen, [document] en
/// [presentation] zijn wat alléén dáár bestaat. Een veld hoort in precies één
/// van de drie — dat is de hele regel, en het is aan de indeling te zien.
enum _StyleSurface {
  general,
  document,
  presentation;

  String label(AppLocalizations l10n) => switch (this) {
    _StyleSurface.general => l10n.d('Algemeen'),
    _StyleSurface.document => l10n.d('Document'),
    _StyleSurface.presentation => l10n.d('Presentatie'),
  };

  /// De regel onder de keuzeknoppen: waar de instellingen hieronder landen.
  /// Zonder die regel moet de gebruiker het uit de veldnamen afleiden, en juist
  /// dat ging eerder mis.
  String hint(AppLocalizations l10n) => switch (this) {
    _StyleSurface.general => l10n.d('Geldt voor documenten en presentaties'),
    _StyleSurface.document => l10n.d('Alleen voor documenten'),
    _StyleSurface.presentation => l10n.d('Alleen voor presentaties'),
  };
}

enum _StyleSlidePreview {
  title,
  section,
  content,
  closing;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.d('Titeldia'),
    section => l10n.d('Sectie'),
    content => l10n.d('Inhoud'),
    closing => l10n.d('Laatste slide'),
  };
}

extension _SettingsPresentationTab on _SettingsDialogState {
  Widget _presentationStyleTab(List<ThemeProfile> profiles) {
    final l10n = context.l10n;
    final builder = _DocumentStyleBuilder(this);
    final editor = _tabBody(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 18, 18),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _profileSelector(profiles),
          const SizedBox(height: 12),
          builder._surfaceSelector(l10n, _styleSurface),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              builder._surfaceHint(l10n, _styleSurface),
              _styleSectionMenu(l10n),
            ],
          ),
          const SizedBox(height: 8),
          builder._surfaceEditor(l10n, _styleSurface),
          if (_styleSurface == _StyleSurface.presentation) ...[
            const SizedBox(height: 24),
            AdvancedSection(
              key: ValueKey(_styleCockpitSearch),
              title: l10n.d('Cockpit'),
              initiallyExpanded: _styleCockpitSearch > 0,
              children: [_cockpitTab()],
            ),
          ],
        ],
      ),
    );
    final preview = SingleChildScrollView(
      primary: false,
      padding: const EdgeInsets.fromLTRB(14, 22, 20, 22),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 512),
          child: builder._surfacePreview(l10n, _styleSurface),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);
        if (constraints.maxWidth >= 668 * scale) {
          return Row(
            children: [
              Expanded(flex: 6, child: editor),
              const VerticalDivider(width: 1),
              Expanded(flex: 5, child: preview),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: IndexedStack(
                index: _stylePreviewOnly ? 1 : 0,
                sizing: StackFit.expand,
                children: [editor, preview],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('style-preview-toggle'),
                  icon: Icon(
                    _stylePreviewOnly
                        ? Icons.edit_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _stylePreviewOnly
                        ? l10n.d('Bewerken')
                        : l10n.d('Voorvertoning'),
                  ),
                  onPressed: () {
                    FocusScope.of(context).unfocus();
                    _rebuild(() => _stylePreviewOnly = !_stylePreviewOnly);
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _styleSectionMenu(AppLocalizations l10n) => PopupMenuButton<String>(
    key: const Key('style-section-menu'),
    tooltip: l10n.d('Ga naar'),
    onSelected: (section) {
      final anchor = _sectionKeys[section]?.currentContext;
      if (anchor != null) {
        Scrollable.ensureVisible(
          anchor,
          alignment: 0.1,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    },
    itemBuilder: (context) => [
      for (final section in _styleSections(l10n, _styleSurface))
        PopupMenuItem(value: section, child: Text(section)),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.d('Ga naar')),
          const SizedBox(width: 2),
          const Icon(Icons.arrow_drop_down, size: 18),
        ],
      ),
    ),
  );

  Widget _presentationStyleDivider(String title) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        const Divider(height: 1),
        const SizedBox(height: 16),
        _sectionTitle(title),
      ],
    );
  }
}
