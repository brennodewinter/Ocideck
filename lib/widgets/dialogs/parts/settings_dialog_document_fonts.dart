// Part of the settings_dialog library — see ../settings_dialog.dart.
//
// De letterinstellingen die #2119 aan een stijl toevoegde: het gewenste
// lettertype (de naam die een export noemt, ook als OciDeck hem zelf niet kan
// tonen) en de kopletter van een document. Zelfstandige widgets, geen leden
// van de instellingen-State: ze lezen alleen een waarde en melden een nieuwe,
// en de State zit tegen haar plafond.

part of '../settings_dialog.dart';

/// Tekstveld voor een lettertypenaam voor weergave of export.
/// Namen volgen dezelfde validatie als bij het lezen van een profiel.
class _PreferredFontField extends StatefulWidget {
  const _PreferredFontField({
    super.key,
    required this.value,
    required this.label,
    required this.helper,
    required this.onChanged,
    this.hideOfferedValue = false,
  });

  final String? value;
  final String label;
  final String helper;

  /// Het keuzelijstje toont deze namen al bij de weergave-instellingen.
  final bool hideOfferedValue;

  /// Krijgt de gesaneerde naam, of `null` wanneer het veld leeg is.
  final ValueChanged<String?> onChanged;

  @override
  State<_PreferredFontField> createState() => _PreferredFontFieldState();
}

class _PreferredFontFieldState extends State<_PreferredFontField> {
  late final TextEditingController _controller;
  String? _error;

  String get _displayText =>
      widget.hideOfferedValue &&
          AppSettings.availableFonts.contains(widget.value)
      ? ''
      : widget.value ?? '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _displayText);
  }

  @override
  void didUpdateWidget(covariant _PreferredFontField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Een ander profiel gekozen: het veld volgt, zonder de cursor te storen
    // terwijl iemand typt (dan is de tekst al gelijk).
    final entered = _controller.text.trim();
    if (widget.value != oldWidget.value &&
        entered != widget.value &&
        entered != _displayText) {
      _controller.text = _displayText;
      _error = null;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _changed(String raw) {
    final name = raw.trim();
    if (name.isEmpty) {
      setState(() => _error = null);
      widget.onChanged(null);
      return;
    }
    if (!kPreferredFontFamilyPattern.hasMatch(name)) {
      setState(
        () => _error = context.l10n.d(
          'Alleen letters, cijfers, spaties, punten en koppeltekens.',
        ),
      );
      return;
    }
    setState(() => _error = null);
    widget.onChanged(name);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: _controller,
      onChanged: _changed,
      decoration: InputDecoration(
        labelText: widget.label,
        helperText: widget.helper,
        helperMaxLines: 3,
        error: copyableFieldError(_error),
        isDense: true,
      ),
    ),
  );
}

/// Naast de veelgebruikte keuzes kan elk profiel een lokale lettertypenaam
/// opgeven. De profielvelden worden door zowel meting als weergave gebruikt.
Widget _localStyleFontField(
  AppLocalizations l10n,
  ThemeProfile profile,
  ValueChanged<ThemeProfile> onChanged, {
  bool heading = false,
}) => KeyedSubtree(
  key: ValueKey(profile.name),
  child: _PreferredFontField(
    key: heading
        ? const Key('custom-document-heading-font-family')
        : const Key('custom-font-family'),
    value: heading
        ? isManagedStyleFont(profile.documentHeadingFontFamily)
              ? profile.preferredDocumentHeadingFontFamily
              : profile.documentHeadingFontFamily
        : isManagedStyleFont(profile.fontFamily)
        ? profile.preferredFontFamily
        : profile.fontFamily,
    hideOfferedValue: true,
    label: heading
        ? l10n.d('Eigen kopletter (OciDeck)')
        : l10n.d('Eigen lettertype (OciDeck)'),
    helper: l10n.d(
      'Gebruik de naam van een lettertype dat op je apparaat is geïnstalleerd.',
    ),
    onChanged: (value) => onChanged(
      heading
          ? profile.copyWith(
              documentHeadingFontFamily: value,
              clearDocumentHeadingFontFamily: value == null,
            )
          : profile.copyWith(fontFamily: value ?? 'Arial'),
    ),
  ),
);

/// De kopletter van een document: dezelfde lijst als het lettertype, met
/// vooraan de keuze om de koppen de lopende tekst te laten volgen — de stand
/// die er altijd was en die `null` in het profiel blijft.
class _DocumentHeadingFontPicker extends StatelessWidget {
  const _DocumentHeadingFontPicker({
    required this.selected,
    required this.bodyFont,
    required this.onSelected,
  });

  /// `null` = volgt de lopende tekst.
  final String? selected;
  final String bodyFont;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final options = <String?>[null, ...AppSettings.availableFonts];
    return Container(
      key: const Key('document-heading-font'),
      decoration: _boxDecoration(context),
      child: Column(
        children: [
          for (final font in options)
            InkWell(
              key: Key('document-heading-font-${font ?? 'body'}'),
              onTap: () => onSelected(font),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: font == selected
                      ? AppTheme.accent.withValues(alpha: 0.08)
                      : Colors.transparent,
                  border: Border(
                    bottom: BorderSide(
                      color: AppTheme.slate200,
                      width: font == options.last ? 0 : 1,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        font ??
                            l10n
                                .d('Zelfde als de tekst ({letter})')
                                .replaceAll('{letter}', bodyFont),
                        style: _fontStyle(
                          font ?? bodyFont,
                          TextStyle(
                            fontSize: 14,
                            color: font == selected
                                ? AppTheme.accentFg
                                : AppTheme.slate700,
                            fontWeight: font == selected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                    if (font == selected)
                      Icon(Icons.check, size: 16, color: AppTheme.accentFg),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// De kopletterinstellingen van het documentvlak (#2119): welke aangeboden
/// letter de koppen dragen, en de naam die een export daarvoor noemt. Een
/// top-level bouwer — hij leest alleen [profile] en meldt het nieuwe profiel
/// via [onChanged] — zodat de stijlbouwer onder zijn plafond blijft.
List<Widget> _documentHeadingFontControls(
  AppLocalizations l10n,
  ThemeProfile profile,
  ValueChanged<ThemeProfile> onChanged,
) => [
  const SizedBox(height: 12),
  Text(l10n.d('Kopletter'), style: const TextStyle(fontSize: 13)),
  const SizedBox(height: 6),
  _DocumentHeadingFontPicker(
    selected: profile.documentHeadingFontFamily,
    bodyFont: profile.fontFamily,
    onSelected: (font) => onChanged(
      font == null
          ? profile.copyWith(clearDocumentHeadingFontFamily: true)
          : profile.copyWith(documentHeadingFontFamily: font),
    ),
  ),
  _localStyleFontField(l10n, profile, onChanged, heading: true),
  _PreferredFontField(
    key: const Key('preferred-document-heading-font-family'),
    value: profile.preferredDocumentHeadingFontFamily,
    label: l10n.d('Gewenste kopletter (export)'),
    helper: l10n.d(
      'Leeg: de koppen volgen bij export het gewenste lettertype van de tekst.',
    ),
    onChanged: (value) => onChanged(
      value == null
          ? profile.copyWith(clearPreferredDocumentHeadingFontFamily: true)
          : profile.copyWith(preferredDocumentHeadingFontFamily: value),
    ),
  ),
];
