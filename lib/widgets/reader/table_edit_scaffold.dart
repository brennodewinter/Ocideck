import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../models/slide.dart' show TableAlign;
import '../../services/markdown_table_codec.dart';
import '../markdown_editor/table_sort_actions.dart';
import 'table_edit_controller.dart';

/// Zet de invulbare tabel in zijn omhulsel: hij tekent opnieuw wanneer de
/// structuur wijzigt, en toont een werkbalk zodra de cursor in een cel staat.
///
/// De werkbalk handelt op de cel waar je staat — rij erboven/eronder, kolom
/// links/rechts, weghalen, uitlijnen. Dat is de bediening van een rekenblad:
/// geen aparte dialoog met losse velden, maar knoppen die gaan over de plek
/// waar je op dat moment typt. Staat de cursor niet in de tabel, dan is de
/// werkbalk weg en leest de tabel als een gewone tabel.
class TableEditScaffold extends StatelessWidget {
  const TableEditScaffold({
    super.key,
    required this.editor,
    required this.builder,
    this.onSort,
    this.extraToolbarItems,
    this.allowColumnEdits = true,
    this.allowSort = true,
    this.stationaryToolbar = false,
  });

  final TableEditController editor;

  /// De tabel wordt hier *opnieuw opgebouwd* bij elke wijziging, niet als kant
  /// en klare widget doorgegeven: de kolombreedtes volgen uit de celinhoud, dus
  /// een tabel die niet hertekent zou tijdens het typen op de oude maten
  /// blijven staan.
  final WidgetBuilder builder;
  final void Function(int column, TableSortIntent intent)? onSort;

  /// Extra knoppen ná de uitlijning: dia-specifieke dingen (getalnotatie) die
  /// niet in de GFM-tabel zelf zitten, maar wél bij de actieve kolom horen.
  final List<Widget> Function(BuildContext context, ({int row, int col}) at)?
  extraToolbarItems;

  /// Kolommen bijmaken, weghalen, schuiven en uitlijnen. Uit op een sjabloon
  /// waarvan de kolommen het opslagcontract zijn.
  final bool allowColumnEdits;

  /// Sorteerknoppen en -sneltoetsen. Staat dit aan zonder [onSort], dan sorteert
  /// de scaffold het raster zelf via de gedeelde sorteerhandeling.
  final bool allowSort;

  /// Houdt een documentcel onder de aanwijzer als de werkbalk verschijnt.
  /// De lege plaats kost geen opbouw van knoppen voor inactieve tabellen.
  final bool stationaryToolbar;

  static const _toolbarHeight = 38.0;

  @override
  Widget build(BuildContext context) {
    // De tabelcellen leven binnen een Quill-embed, die ze in de focushiërarchie
    // onder Quills eigen FocusNode plaatst. Quill gebruikt hasFocus (dat true
    // is als een afstammeling de primaire focus heeft) om zijn cursor te tonen
    // — dus blijft de cursor knipperen terwijl je in een cel typt: twee cursors
    // tegelijk. Door deze scope te herouderen naar dezelfde scope waarin Quill
    // leeft (in plaats van onder Quills FocusNode) wordt die afstammingsketen
    // doorbroken. Quills hasFocus retourneert false en zijn cursor verbergt.
    final quillFocus = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    );
    final outerScope = quillFocus?.enclosingScope;
    return FocusScope(
      parentNode: outerScope,
      child: ListenableBuilder(
        listenable: editor,
        builder: (context, _) {
          final active = editor.activeCell;
          _restorePendingFocus();
          return CallbackShortcuts(
            bindings: active == null || !allowSort
                ? const {}
                : {
                    SingleActivator(
                      LogicalKeyboardKey.arrowUp,
                      alt: true,
                      shift: true,
                    ): () => _dispatchSort(
                      context,
                      active.col,
                      TableSortIntent.ascending,
                    ),
                    SingleActivator(
                      LogicalKeyboardKey.arrowDown,
                      alt: true,
                      shift: true,
                    ): () => _dispatchSort(
                      context,
                      active.col,
                      TableSortIntent.descending,
                    ),
                    SingleActivator(
                      LogicalKeyboardKey.keyS,
                      alt: true,
                      shift: true,
                    ): () => _dispatchSort(
                      context,
                      active.col,
                      TableSortIntent.choose,
                    ),
                  },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (stationaryToolbar)
                  SizedBox(
                    height: _toolbarHeight,
                    child: active == null ? null : _toolbar(context, active),
                  )
                else if (active != null)
                  _toolbar(context, active),
                builder(context),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Focus zetten die pas ná deze opbouw kán: de cel die Tab of Enter zojuist
  /// heeft bijgemaakt bestaat nu pas als widget.
  void _restorePendingFocus() {
    final pending = editor.takePendingFocus();
    if (pending == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      editor.focusCell(pending.row, pending.col);
    });
  }

  Widget _toolbar(BuildContext context, ({int row, int col}) at) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      // ExcludeFocus alleen is niet genoeg: de cel-TextField verliest alsnog
      // focus bij een tik buiten het veld, en dan verdwijnt déze werkbalk
      // tijdens pointer-down (#2090). Listener markeert de tik zodat de
      // controller de selectie vasthoudt tot onPressed klaar is.
      child: ExcludeFocus(
        child: Listener(
          behavior: HitTestBehavior.translucent,
          // De hold moet de hele aanraking overleven, niet één frame: op
          // desktop komt pointer-up frames later en vuurt de knop pas dán —
          // was de selectie toen al losgelaten, lag de werkbalk er vóór de
          // klik al uit (#2140). De router volgt de pointer ook wanneer hij
          // buiten de werkbalk wordt losgelaten of afgebroken.
          onPointerDown: (event) {
            editor.holdActiveCell();
            void release(PointerEvent e) {
              if (e is! PointerUpEvent && e is! PointerCancelEvent) return;
              GestureBinding.instance.pointerRouter.removeRoute(
                event.pointer,
                release,
              );
              editor.releaseActiveCell();
            }

            GestureBinding.instance.pointerRouter.addRoute(
              event.pointer,
              release,
            );
          },
          // Zet invoegen vooraan: in een smal documentpaneel zijn
          // verderop liggende acties alleen via horizontaal scrollen bereikbaar.
          child: _toolbarLayout([
            _button(
              context,
              Icons.keyboard_arrow_up,
              l10n.d('Rij erboven'),
              editor.lockHeader && at.row == 0
                  ? null
                  : () => editor.insertRowAt(at.row),
            ),
            _button(
              context,
              Icons.keyboard_arrow_down,
              l10n.d('Rij eronder'),
              () => editor.insertRowAt(at.row + 1),
            ),
            if (stationaryToolbar && allowColumnEdits) ...[
              ..._columnInsertButtons(context, at.col),
              _divider(theme),
            ],
            _button(
              context,
              Icons.remove,
              l10n.d('Rij weghalen'),
              // De koprij blijft staan: een GFM-tabel zonder kop bestaat niet.
              at.row == 0 ? null : () => editor.removeRowAt(at.row),
            ),
            // Verplaatsen hoort hier thuis, niet alleen in de tabel-editor:
            // een rij een plek omhoog schuiven is bij het schrijven net zo
            // gewoon als er een bijmaken.
            _button(
              context,
              Icons.arrow_upward,
              l10n.d('Rij omhoog'),
              // De koprij blijft boven; een body-rij komt er niet overheen.
              at.row <= 1 ? null : () => editor.moveRow(at.row, -1),
            ),
            _button(
              context,
              Icons.arrow_downward,
              l10n.d('Rij omlaag'),
              at.row == 0 || at.row >= editor.rowCount - 1
                  ? null
                  : () => editor.moveRow(at.row, 1),
            ),
            _divider(theme),
            _button(
              context,
              Icons.sort_by_alpha,
              l10n.d('Kolom oplopend sorteren'),
              allowSort
                  ? () => _dispatchSort(
                      context,
                      at.col,
                      TableSortIntent.ascending,
                    )
                  : null,
            ),
            _button(
              context,
              Icons.sort_by_alpha,
              l10n.d('Kolom aflopend sorteren'),
              allowSort
                  ? () => _dispatchSort(
                      context,
                      at.col,
                      TableSortIntent.descending,
                    )
                  : null,
              descending: true,
            ),
            _button(
              context,
              Icons.tune,
              l10n.d('Sorteren als…'),
              allowSort
                  ? () => _dispatchSort(context, at.col, TableSortIntent.choose)
                  : null,
            ),
            if (allowColumnEdits) ..._columnButtons(context, at),
            if (extraToolbarItems != null) ...[
              _divider(theme),
              ...extraToolbarItems!(context, at),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _toolbarLayout(List<Widget> buttons) => stationaryToolbar
      ? SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
        )
      : Wrap(
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: buttons,
        );

  List<Widget> _columnInsertButtons(BuildContext context, int column) {
    final l10n = context.l10n;
    return [
      _button(
        context,
        Icons.keyboard_arrow_left,
        l10n.d('Kolom links'),
        () => editor.insertColumnAt(column),
      ),
      _button(
        context,
        Icons.keyboard_arrow_right,
        l10n.d('Kolom rechts'),
        () => editor.insertColumnAt(column + 1),
      ),
    ];
  }

  List<Widget> _columnButtons(BuildContext context, ({int row, int col}) at) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return [
      _divider(theme),
      if (!stationaryToolbar) ..._columnInsertButtons(context, at.col),
      _button(
        context,
        Icons.remove,
        l10n.d('Kolom weghalen'),
        editor.colCount <= 1 ? null : () => editor.removeColumnAt(at.col),
      ),
      _button(
        context,
        Icons.arrow_back,
        l10n.d('Kolom naar links'),
        at.col == 0 ? null : () => editor.moveColumn(at.col, -1),
      ),
      _button(
        context,
        Icons.arrow_forward,
        l10n.d('Kolom naar rechts'),
        at.col >= editor.colCount - 1
            ? null
            : () => editor.moveColumn(at.col, 1),
      ),
      _divider(theme),
      _alignButton(
        context,
        at.col,
        TableAlign.left,
        Icons.format_align_left,
        l10n.d('Links uitlijnen'),
      ),
      _alignButton(
        context,
        at.col,
        TableAlign.center,
        Icons.format_align_center,
        l10n.d('Centreren'),
      ),
      _alignButton(
        context,
        at.col,
        TableAlign.right,
        Icons.format_align_right,
        l10n.d('Rechts uitlijnen'),
      ),
    ];
  }

  Widget _divider(ThemeData theme) => Container(
    width: 1,
    height: 18,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: theme.colorScheme.outlineVariant,
  );

  Widget _alignButton(
    BuildContext context,
    int column,
    TableAlign align,
    IconData icon,
    String tooltip,
  ) {
    final current = column < editor.alignments.length
        ? editor.alignments[column]
        : TableAlign.left;
    return _button(
      context,
      icon,
      tooltip,
      () => editor.setAlignment(column, align),
      selected: current == align,
    );
  }

  Widget _button(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback? onPressed, {
    bool selected = false,
    bool descending = false,
  }) => IconButton(
    onPressed: onPressed,
    icon: Transform.flip(flipY: descending, child: Icon(icon, size: 16)),
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.all(4),
    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
    color: selected ? Theme.of(context).colorScheme.primary : null,
  );

  /// [onSort] wint: de visuele embed moet Quill-atomair schrijven. Anders
  /// sorteert het raster in zichzelf — Bron-preview en de dia-editor delen die
  /// val.
  void _dispatchSort(BuildContext context, int column, TableSortIntent intent) {
    if (onSort != null) {
      onSort!(column, intent);
      return;
    }
    unawaited(_applyDefaultTableSort(context, editor, column, intent));
  }
}

/// Sorteert [editor] met dezelfde dialogen als de visuele tabel. De aanroeper
/// krijgt het resultaat via [TableEditController.replaceRows] → onChanged.
Future<void> _applyDefaultTableSort(
  BuildContext context,
  TableEditController editor,
  int column,
  TableSortIntent intent,
) async {
  final gfm = encodeMarkdownTable(editor.rows, alignments: editor.alignments);
  final sorted = await sortTableForIntent(
    context,
    gfm,
    column: column,
    intent: intent,
  );
  if (!context.mounted || sorted == null) return;
  final decoded = decodeMarkdownTableWithAlignment(sorted.split('\n'));
  editor.replaceRows(decoded.rows, decoded.alignments);
}
