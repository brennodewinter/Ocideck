part of 'import_slides_dialog.dart';

class _ImportSlidesPanes extends StatelessWidget {
  const _ImportSlidesPanes({
    required this.presentations,
    required this.active,
    required this.onActivate,
    required this.thumbnailWidth,
    required this.cardBuilder,
    required this.allSelected,
    required this.onToggleAll,
  });

  final List<_PresentationResult> presentations;
  final _PresentationResult active;
  final ValueChanged<String> onActivate;
  final double thumbnailWidth;
  final Widget Function(_Occ, double) cardBuilder;
  final bool allSelected;
  final ValueChanged<bool> onToggleAll;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact =
          constraints.maxWidth < 620 ||
          MediaQuery.textScalerOf(context).scale(1) >= 1.5;
      final detail = _slidePane(context);
      if (compact) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _picker(context),
            Expanded(child: detail),
          ],
        );
      }

      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: (constraints.maxWidth * 0.32).clamp(220.0, 320.0),
            child: _presentationList(context),
          ),
          const VerticalDivider(width: 24),
          Expanded(child: detail),
        ],
      );
    },
  );

  Widget _presentationList(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 12, 12, 8),
          child: Text(
            context.l10n.d('Presentaties'),
            style: theme.textTheme.titleSmall,
          ),
        ),
        Expanded(
          child: ListView.builder(
            primary: false,
            padding: EdgeInsets.zero,
            itemCount: presentations.length,
            itemBuilder: (context, index) {
              final result = presentations[index];
              final path = result.presentation.path;
              return Tooltip(
                message: path,
                child: ListTile(
                  key: ValueKey('import-presentation-$path'),
                  title: _title(result),
                  subtitle: _details(context, result),
                  selected: path == active.presentation.path,
                  selectedTileColor: colors.secondaryContainer,
                  selectedColor: colors.onSecondaryContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  minTileHeight: 52,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  onTap: () => onActivate(path),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _picker(BuildContext context) => Semantics(
    label: context.l10n.d('Presentatie'),
    child: DropdownButton<String>(
      key: const Key('import-presentation-picker'),
      value: active.presentation.path,
      isExpanded: true,
      itemHeight: null,
      items: [
        for (final result in presentations)
          DropdownMenuItem(
            value: result.presentation.path,
            child: Padding(
              key: ValueKey('import-presentation-${result.presentation.path}'),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_title(result), _details(context, result)],
              ),
            ),
          ),
      ],
      onChanged: (path) {
        if (path != null) onActivate(path);
      },
    ),
  );

  Widget _title(_PresentationResult result) {
    final presentation = result.presentation;
    final title = presentation.deck.title.trim();
    return Text(
      title.isEmpty ? presentation.fileName : title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _details(BuildContext context, _PresentationResult result) {
    final l10n = context.l10n;
    final presentation = result.presentation;
    final title = presentation.deck.title.trim().toLowerCase();
    final fileName = presentation.fileName;
    final date = formatModifiedDate(presentation.modified);
    final count = result.slides.length;
    final slideLabel = count == 1 ? l10n.d('slide') : l10n.d('dia’s');
    final details = [
      '$count $slideLabel',
      if (date.isNotEmpty) date,
      if (title.isNotEmpty &&
          title != fileName.toLowerCase() &&
          title != p.basenameWithoutExtension(fileName).toLowerCase())
        fileName,
    ];
    return Text(
      details.join(' · '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }

  Widget _slidePane(BuildContext context) {
    final l10n = context.l10n;
    if (active.slides.isEmpty) {
      return Center(child: Text(l10n.d('Geen slides gevonden.')));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: () => onToggleAll(!allSelected),
            child: Text(
              allSelected
                  ? l10n.d('Deselecteer alles')
                  : l10n.d('Selecteer alles'),
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => _slideRows(constraints.maxWidth),
          ),
        ),
      ],
    );
  }

  Widget _slideRows(double availableWidth) {
    const gap = 10.0;
    final width = thumbnailWidth.clamp(0.0, availableWidth);
    final columns = ((availableWidth + gap) / (width + gap)).floor();
    final slides = active.slides;
    return ListView.builder(
      key: ObjectKey(slides),
      primary: false,
      padding: EdgeInsets.zero,
      itemCount: (slides.length + columns - 1) ~/ columns,
      itemBuilder: (context, row) {
        final start = row * columns;
        final end = (start + columns).clamp(0, slides.length);
        return Padding(
          padding: const EdgeInsets.only(bottom: gap),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = start; index < end; index++) ...[
                if (index > start) const SizedBox(width: gap),
                cardBuilder(slides[index], width),
              ],
            ],
          ),
        );
      },
    );
  }
}
