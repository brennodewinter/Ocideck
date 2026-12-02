import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/widgets/markdown_editor/retro_document_codes.dart';

void main() {
  QuillController controllerFor(Delta delta, {int offset = 0}) {
    final controller = QuillController(
      document: Document.fromDelta(delta),
      selection: TextSelection.collapsed(offset: offset),
    );
    addTearDown(controller.dispose);
    return controller;
  }

  Iterable<RetroDocumentCode> codesOf(QuillController controller) =>
      retroDocumentCodeLines(
            controller,
            caretOffset: controller.selection.start,
          )
          .expand((line) => line.parts)
          .map((part) => part.code)
          .whereType<RetroDocumentCode>();

  test(
    'paired codes follow adjacent Delta operations without touching text',
    () {
      final controller = controllerFor(
        Delta()
          ..insert('x ')
          ..insert('a', {'bold': true})
          ..insert('😊', {'bold': true, 'italic': true})
          ..insert('c', {'bold': true})
          ..insert(' y\n'),
        offset: 4,
      );
      final line = retroDocumentCodeLines(controller, caretOffset: 4).single;
      expect(
        line.parts.map((part) => part.text).join(),
        'x [B]a[I]😊[/I]c[/B] y[¶]',
      );
      final bold = codesOf(
        controller,
      ).where((code) => code.attribute == 'bold').toList();
      expect(bold.map((code) => (code.start, code.end)), [(2, 6), (2, 6)]);
      final original = controller.document.toDelta();
      var commits = 0;
      expect(
        removeRetroDocumentCode(
          controller,
          bold.last,
          beforeRemoval: () => commits++,
        ),
        isTrue,
      );
      expect(controller.document.toPlainText(), 'x a😊c y\n');
      expect(controller.selection.baseOffset, 4);
      expect(
        controller.document.toDelta(),
        Delta()
          ..insert('x a')
          ..insert('😊', {'italic': true})
          ..insert('c y\n'),
      );
      expect(
        removeRetroDocumentCode(
          controller,
          bold.first,
          beforeRemoval: () => commits++,
        ),
        isFalse,
      );
      expect(commits, 1);
      controller.undo();
      expect(controller.document.toDelta(), original);
      controller.redo();
      expect(
        codesOf(controller).map((code) => code.attribute),
        isNot(contains('bold')),
      );
    },
  );

  test('removing a link keeps its text and an adjacent different link', () {
    final controller = controllerFor(
      Delta()
        ..insert('one', {'link': 'https://example.com/one'})
        ..insert('two', {'link': 'https://example.com/two'})
        ..insert('\n'),
    );
    final links = codesOf(
      controller,
    ).where((code) => code.attribute == 'link' && !code.isClosing).toList();
    expect(links.map((code) => (code.start, code.end)), [(0, 3), (3, 6)]);
    expect(removeRetroDocumentCode(controller, links.first), isTrue);
    expect(
      controller.document.toDelta(),
      Delta()
        ..insert('one')
        ..insert('two', {'link': 'https://example.com/two'})
        ..insert('\n'),
    );
  });

  test('only the selected list item loses its list formatting and indent', () {
    final original = Delta()
      ..insert('first')
      ..insert('\n', {'list': 'bullet'})
      ..insert('nested')
      ..insert('\n', {'list': 'bullet', 'indent': 1})
      ..insert('last')
      ..insert('\n', {'list': 'bullet'});
    final controller = controllerFor(original, offset: 8);
    final listCode = codesOf(
      controller,
    ).singleWhere((code) => code.attribute == 'list' && code.start == 6);
    expect((listCode.start, listCode.end), (6, 12));
    expect(removeRetroDocumentCode(controller, listCode), isTrue);
    expect(
      controller.document.toDelta(),
      Delta()
        ..insert('first')
        ..insert('\n', {'list': 'bullet'})
        ..insert('nested\nlast')
        ..insert('\n', {'list': 'bullet'}),
    );
    controller.undo();
    expect(controller.document.toDelta(), original);
  });

  test(
    'code blocks retain surrounding lines and lose the fence language together',
    () {
      final original = Delta()
        ..insert('before')
        ..insert('\n', {'code-block': true, 'x-md-codeblock-lang': 'dart'})
        ..insert('current')
        ..insert('\n', {'code-block': true, 'x-md-codeblock-lang': 'dart'})
        ..insert('after')
        ..insert('\n', {'code-block': true, 'x-md-codeblock-lang': 'dart'});
      final controller = controllerFor(original, offset: 8);
      final code = codesOf(controller).singleWhere(
        (code) => code.attribute == 'code-block' && code.start == 7,
      );
      expect(removeRetroDocumentCode(controller, code), isTrue);
      expect(
        controller.document.toDelta(),
        Delta()
          ..insert('before')
          ..insert('\n', {'code-block': true, 'x-md-codeblock-lang': 'dart'})
          ..insert('current\nafter')
          ..insert('\n', {'code-block': true, 'x-md-codeblock-lang': 'dart'}),
      );
      controller.undo();
      expect(controller.document.toDelta(), original);
    },
  );

  test('a heading stays intact when its last line code is removed', () {
    final controller = controllerFor(
      Delta()
        ..insert('heading')
        ..insert('\n', {'header': 4}),
    );
    final heading = codesOf(
      controller,
    ).singleWhere((code) => code.attribute == 'header');
    expect((heading.start, heading.end), (0, 7));
    expect(removeRetroDocumentCode(controller, heading), isTrue);
    expect(controller.document.toDelta(), Delta()..insert('heading\n'));
  });

  test(
    'window includes caret and follows lines across Quill block boundaries',
    () {
      final controller = controllerFor(
        Delta()
          ..insert('a\nb')
          ..insert('\n', {'list': 'bullet'})
          ..insert('c')
          ..insert('\n', {'list': 'bullet'})
          ..insert('d\ne\n'),
      );
      expect(
        retroDocumentCodeLines(
          controller,
          caretOffset: 4,
          contextLines: 3,
        ).map((line) => line.start),
        [2, 4, 6],
      );
      expect(
        retroDocumentCodeLines(
          controller,
          caretOffset: 100,
          contextLines: 3,
        ).map((line) => line.start),
        [4, 6, 8],
      );
    },
  );

  test(
    'transparent document objects and paragraph markers cannot be removed',
    () {
      final source = Delta()
        ..insert('before ')
        ..insert({'x-embed-image': '![alt](image.png)'})
        ..insert(' after\n');
      final controller = controllerFor(source);
      final codes = codesOf(controller).toList();
      expect(codes.map((code) => code.attribute), ['embed', 'paragraph-break']);
      for (final code in codes) {
        expect(
          removeRetroDocumentCode(
            controller,
            code,
            beforeRemoval: () => fail('unexpected edit'),
          ),
          isFalse,
        );
      }
      expect(controller.document.toDelta(), source);
    },
  );
}
