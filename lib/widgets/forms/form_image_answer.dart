// De foto's van een afbeeldingsveld: elke foto met een voorbeeld, een
// beschrijving en een maker waar het veld daarom vraagt, en de knop om er een
// toe te voegen. Eigen bestand omdat de invoervelden samen boven de regelgrens
// van het project kwamen.

import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:ocideck_form_core/ocideck_form_core.dart';
import 'package:pasteboard/pasteboard.dart';

import '../../l10n/app_localizations.dart';
import '../signature_draw_dialog.dart';
import '../slides/image_zoom_dialog.dart' show showImageProviderZoomDialog;
import 'form_image_support.dart';
import 'form_text_helpers.dart';

// ── foto's ──────────────────────────────────────────────────────────────────

class FormImageAnswer extends StatefulWidget {
  const FormImageAnswer({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    required this.label,
    required this.onAddImages,
    required this.scrubbed,
    required this.preview,
  });

  final FormFieldSpec field;
  final FormAnswerValue value;
  final ValueChanged<FormAnswerValue> onChanged;
  final String label;
  final FormImageAdders? onAddImages;
  final Set<String> scrubbed;
  final ImageProvider? Function(String path)? preview;

  @override
  State<FormImageAnswer> createState() => _FormImageAnswerState();
}

class _FormImageAnswerState extends State<FormImageAnswer> {
  final List<TextEditingController> _alts = [];
  final List<TextEditingController> _credits = [];

  @override
  void initState() {
    super.initState();
    _align();
  }

  @override
  void didUpdateWidget(FormImageAnswer old) {
    super.didUpdateWidget(old);
    _align();
  }

  void _align() {
    final images = widget.value.images;
    while (_alts.length > images.length) {
      _alts.removeLast().dispose();
      _credits.removeLast().dispose();
    }
    while (_alts.length < images.length) {
      _alts.add(TextEditingController());
      _credits.add(TextEditingController());
    }
    for (var i = 0; i < images.length; i++) {
      syncController(_alts[i], images[i].alt);
      syncController(_credits[i], images[i].credit ?? '');
    }
  }

  @override
  void dispose() {
    for (final c in [..._alts, ..._credits]) {
      c.dispose();
    }
    super.dispose();
  }

  void _emit(List<FormImageRef> images) =>
      widget.onChanged(FormAnswerValue(images: images));

  Future<void> _add() async {
    final added = await widget.onAddImages!.pick();
    if (added.isEmpty) return;
    _emit([...widget.value.images, ...added]);
  }

  /// De bytes van één bron (klembord, tekening, stijllogo) door dezelfde
  /// verwerking als een gekozen bestand.
  Future<void> _addReader(Future<Uint8List> Function() reader) async {
    final read = widget.onAddImages?.read;
    if (read == null) return;
    final added = await read([reader]);
    if (added.isEmpty || !mounted) return;
    _emit([...widget.value.images, ...added]);
  }

  Future<void> _paste() => _addReader(() async {
    final bytes = await Pasteboard.image;
    if (bytes == null || bytes.isEmpty) {
      throw StateError('empty clipboard');
    }
    return bytes;
  });

  /// Een vrije streek op de tekentablet: komt terug als `data:`-URI en gaat
  /// als png-bytes door de gewone inname.
  Future<void> _draw() async {
    final uri = await SignatureDrawDialog.show(context);
    if (uri == null || !mounted) return;
    final comma = uri.indexOf(',');
    if (comma < 0) return;
    final bytes = base64Decode(uri.substring(comma + 1));
    await _addReader(() async => bytes);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final images = widget.value.images;
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: widget.label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < images.length; i++) _photoCard(context, i),
          if (widget.onAddImages != null)
            _adders(l10n)
          else
            Text(
              l10n.d('Sla het document eerst op om foto’s toe te voegen.'),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  Widget _photoCard(BuildContext context, int index) {
    final theme = Theme.of(context);
    final images = widget.value.images;
    final image = images[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(6),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _thumbnail(
              image,
              index,
              (constraints.maxWidth * 0.28).clamp(48.0, 112.0),
            ),
            const SizedBox(width: 12),
            Expanded(child: _photoDetails(context, index)),
          ],
        ),
      ),
    );
  }

  Widget _photoDetails(BuildContext context, int index) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final images = widget.value.images;
    final path = images[index].path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(path, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (widget.scrubbed.contains(path))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(
                  Icons.location_off_outlined,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.d('Locatiegegevens zijn uit deze foto verwijderd.'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (widget.field.flag('alt'))
          _metadataField(
            controller: _alts[index],
            label: l10n.d('Wat is er te zien op de foto?'),
            onChanged: (text) => _updateMetadata(index, alt: text),
          ),
        if (widget.field.flag('credit'))
          _metadataField(
            controller: _credits[index],
            label: l10n.d('Van wie is de foto?'),
            onChanged: (text) => _updateMetadata(index, credit: text),
          ),
        TextButton.icon(
          icon: const Icon(Icons.delete_outline, size: 18),
          label: Text(
            l10n.d('Foto {n} verwijderen').replaceAll('{n}', '${index + 1}'),
          ),
          style: TextButton.styleFrom(foregroundColor: scheme.error),
          onPressed: () => _emit([...images]..removeAt(index)),
        ),
      ],
    );
  }

  Widget _metadataField({
    required TextEditingController controller,
    required String label,
    required ValueChanged<String> onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: TextField(
      controller: controller,
      maxLines: 1,
      decoration: InputDecoration(
        isDense: true,
        border: const OutlineInputBorder(),
        labelText: label,
      ),
      onChanged: onChanged,
    ),
  );

  void _updateMetadata(int index, {String? alt, String? credit}) {
    final images = [...widget.value.images];
    final photo = images[index];
    images[index] = FormImageRef(
      photo.path,
      alt ?? photo.alt,
      credit ?? photo.credit,
    );
    _emit(images);
  }

  /// De bronknoppen onder de lijst: kiezen, plakken, tekenen, stijlpresets.
  Widget _adders(AppLocalizations l10n) {
    final adders = widget.onAddImages!;
    return Wrap(
      spacing: 4,
      children: [
        TextButton.icon(
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
          label: Text(l10n.d('Foto toevoegen')),
          onPressed: _add,
        ),
        if (adders.read != null) ...[
          TextButton.icon(
            icon: const Icon(Icons.content_paste, size: 18),
            label: Text(l10n.d('Plakken')),
            onPressed: _paste,
          ),
          TextButton.icon(
            icon: const Icon(Icons.draw_outlined, size: 18),
            label: Text(l10n.d('Tekenen')),
            onPressed: _draw,
          ),
          if (adders.presets.isNotEmpty)
            PopupMenuButton<FormImagePreset>(
              itemBuilder: (context) => [
                for (final preset in adders.presets)
                  PopupMenuItem(value: preset, child: Text(preset.label)),
              ],
              onSelected: (preset) => _addReader(preset.read),
              child: TextButton.icon(
                icon: const Icon(Icons.palette_outlined, size: 18),
                label: Text(l10n.d('Uit een stijl')),
                onPressed: null,
              ),
            ),
        ],
      ],
    );
  }

  Widget _thumbnail(FormImageRef photo, int index, double size) {
    final provider = widget.preview?.call(photo.path);
    final label = context.l10n
        .d('Foto {n} vergroten')
        .replaceAll('{n}', '${index + 1}');
    return SizedBox.square(
      dimension: size,
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: provider == null
            ? const Icon(Icons.image_outlined)
            : Semantics(
                button: true,
                child: Tooltip(
                  message: label,
                  child: InkWell(
                    onTap: () => showImageProviderZoomDialog(
                      context,
                      image: provider,
                      caption: photo.alt.trim().isEmpty
                          ? photo.path
                          : photo.alt,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image(
                          image: ResizeImage(provider, width: 256),
                          fit: BoxFit.cover,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                        const Positioned(
                          right: 4,
                          bottom: 4,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(3),
                              child: Icon(
                                Icons.zoom_in,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
