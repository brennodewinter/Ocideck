import 'package:flutter_riverpod/flutter_riverpod.dart' show WidgetRef;
import 'package:material_ui/material_ui.dart' show BuildContext;

import '../../l10n/app_localizations.dart';
import '../../models/laya_review_part.dart';
import '../../models/markdown_outline.dart';
import '../../platform/platform_features.dart';
import '../../state/deck_provider.dart';
import '../../state/editor_provider.dart';
import '../../utils/markdown_blocks.dart' show markdownFenceOpen;
import '../../utils/visible_markdown_search.dart' show visibleMarkdownText;
import '../dialogs/laya_review_dialog.dart';

/// Opens the active excerpt and the visible slide-by-slide review snapshots.
Future<void> reviewSlideWithLaya(BuildContext context, WidgetRef ref) async {
  final deck = ref.read(deckProvider).deck;
  if (!isDesktopNative || deck == null || deck.slides.isEmpty) return;
  final editor = ref.read(editorProvider);
  final markdown = ref.read(markdownServiceProvider);
  final activeIndex = editor.selectedIndex.clamp(0, deck.slides.length - 1);
  var activeSlide = deck.slides[activeIndex];
  if (editor.markdownScope == MarkdownScope.slide &&
      editor.hasMarkdownDraft &&
      editor.markdownDraftSlideId == activeSlide.id) {
    final draft = markdown.parseDeck(editor.markdownBuffer);
    if (draft != null && draft.slides.length == 1) {
      activeSlide = draft.slides.single;
    }
  }

  final l10n = AppLocalizations.of(context);
  final parts = <LayaReviewPart>[];
  var activeText = '';
  for (var index = 0; index < deck.slides.length; index++) {
    final slide = index == activeIndex ? activeSlide : deck.slides[index];
    final visibleSource = _stripHiddenLayaSlideMarkup(
      markdown.generateSlide(
        slide.copyWith(
          notes: '',
          audioPath: '',
          videoPath: '',
          videoCaptions: '',
        ),
        forExport: true,
      ),
    );
    final text = visibleMarkdownText(visibleSource).trim();
    if (index == activeIndex) activeText = text;
    final titleSource = slide.title.isEmpty
        ? buildMarkdownOutline(
            visibleSource,
          ).where((entry) => entry.level == 1).firstOrNull?.title
        : _stripHiddenLayaSlideMarkup(slide.title);
    final title = visibleMarkdownText(titleSource ?? '').trim();
    final number = '${l10n.d('Dia')} ${index + 1}';
    parts.add(
      LayaReviewPart(
        label: title.isEmpty ? number : '$number: $title',
        text: text,
      ),
    );
  }
  await showLayaReviewDialog(context, text: activeText, parts: parts);
}

const _layaHtmlAttributes = r'''(?:[^>"']|"[^"]*"|'[^']*')*''';
final _layaSlideMarkup = RegExp(
  r'(?<fence>^[ \t]*(?:`{3,}|~{3,})[^\r\n]*(?:\r?\n|$))|'
  r'<!--[\s\S]*?(?:-->|(?![\s\S]))|'
  '<(?<player>audio|video|iframe)\\b$_layaHtmlAttributes>'
  r'[\s\S]*?</\k<player>\s*>|'
  '</?(?:audio|video|iframe|source|track)\\b$_layaHtmlAttributes>',
  caseSensitive: false,
  multiLine: true,
);

/// A raw Marp body can retain speaker comments and HTML players. Keep code
/// examples literal, while dropping comments and player markup outside them.
String _stripHiddenLayaSlideMarkup(String source) {
  final visible = StringBuffer();
  var offset = 0;
  while (offset < source.length) {
    final markup = _layaSlideMarkup.allMatches(source, offset).firstOrNull;
    if (markup == null) break;
    visible.write(source.substring(offset, markup.start));
    offset = markup.end;
    final fenceStart = markup.namedGroup('fence');
    if (fenceStart == null) {
      visible.write(' ');
      continue;
    }
    final fence = markdownFenceOpen(fenceStart.trim())!;
    while (offset < source.length) {
      final newline = source.indexOf('\n', offset);
      final end = newline == -1 ? source.length : newline + 1;
      final closed = fence.closes(source.substring(offset, end).trim());
      offset = end;
      if (closed) break;
    }
    visible.write(source.substring(markup.start, offset));
  }
  return (visible..write(source.substring(offset))).toString();
}
