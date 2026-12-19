import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/markdown_document.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/services/image_service.dart';
import 'package:ocideck/services/markdown_service.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/document_provider.dart';
import 'package:ocideck/state/ociserve_edit.dart';

DeckNotifier _deckNotifier() {
  final md = MarkdownService();
  final file = FileService(md, ImageService(), () => const ThemeProfile());
  return DeckNotifier(md, file);
}

void main() {
  group('OciServeEdit.readOnly (#3711)', () {
    test('zonder schrijver is het bestand alleen-lezen', () {
      final f = OciServeEdit.open('a.md', Uint8List(0));
      expect(f.canWrite, isFalse);
      expect(f.readOnly, isTrue);
    });

    test('met schrijver is het bestand bewerkbaar', () {
      final f = OciServeEdit.open(
        'a.md',
        Uint8List(0),
        write: (_) async => 204,
      );
      expect(f.canWrite, isTrue);
      expect(f.readOnly, isFalse);
    });

    test('formaatbeperking blijft lokaal bewerkbaar, niet alleen-lezen', () {
      final f = OciServeEdit.open(
        'a.bin',
        Uint8List(0),
        write: (_) async => 204,
      );
      expect(f.canWrite, isFalse);
      expect(f.unsupported, isTrue);
      expect(f.readOnly, isFalse);
    });

    test(
      'ingetrokken schrijfrecht (403) maakt het bestand alleen-lezen',
      () async {
        final f = OciServeEdit.open(
          'a.md',
          Uint8List(0),
          write: (_) async => 403,
        );
        expect(f.readOnly, isFalse);
        await f.replace(Uint8List(0));
        expect(f.canWrite, isFalse);
        expect(f.readOnly, isTrue);
      },
    );
  });

  group('DocumentNotifier bij alleen-lezen (#3711)', () {
    DocumentNotifier open({bool readOnly = true, OciServeWriter? write}) {
      final n = DocumentNotifier()
        ..loadDocument(MarkdownDocument.parse('# Titel\n'));
      n.serverFile = OciServeEdit.open(
        'a.md',
        Uint8List(0),
        write: write ?? (_) async => 204,
      );
      if (readOnly) {
        n.serverFile = OciServeEdit.open('a.md', Uint8List(0));
      }
      return n;
    }

    test('edit() wordt geweigerd en zet geen dirty-vlag', () {
      final n = open();
      n.edit('# Gewijzigd\n');
      expect(n.currentState.document!.source, '# Titel\n');
      expect(n.currentState.isDirty, isFalse);
      expect(n.canUndo, isFalse);
    });

    test('markDirty wordt geweigerd', () {
      final n = open();
      n.markDirty();
      expect(n.currentState.isDirty, isFalse);
    });

    test(
      'intrekking tijdens bewerken: tekst blijft, verdere edits en undo stoppen',
      () async {
        final n = open(readOnly: false, write: (_) async => 403);
        n.edit('# Versie 2\n');
        expect(n.currentState.document!.source, '# Versie 2\n');
        // Server weigert → schrijver vervalt → readOnly gaat aan.
        await n.serverFile!.replace(Uint8List(0));
        expect(n.serverFile!.readOnly, isTrue);
        n.edit('# Versie 3\n');
        expect(n.currentState.document!.source, '# Versie 2\n');
        n.undo();
        expect(n.currentState.document!.source, '# Versie 2\n');
      },
    );

    test('met schrijfrecht blijft edit() werken', () {
      final n = open(readOnly: false);
      n.edit('# Gewijzigd\n');
      expect(n.currentState.document!.source, '# Gewijzigd\n');
      expect(n.currentState.isDirty, isTrue);
    });
  });

  group('DeckNotifier bij alleen-lezen (#3711)', () {
    DeckNotifier open({OciServeWriter? write}) {
      final n = _deckNotifier()..newDeck('Mijn deck');
      n.serverFile = OciServeEdit.open('a.md', Uint8List(0), write: write);
      return n;
    }

    test('updateSlide en addSlide landen niet', () {
      final n = open();
      final slide = n.currentState.deck!.slides.first;
      n.updateSlide(0, slide.copyWith(title: 'Aangepast'));
      expect(n.currentState.deck!.slides.first.title, slide.title);
      final count = n.currentState.deck!.slides.length;
      n.addSlide(SlideType.bullets);
      expect(n.currentState.deck!.slides.length, count);
      expect(n.currentState.revision, 0);
    });

    test(
      'intrekking tijdens bewerken: deck blijft, edits en undo stoppen',
      () async {
        final n = open(write: (_) async => 403);
        final slide = n.currentState.deck!.slides.first;
        n.updateSlide(0, slide.copyWith(title: 'Versie 2'));
        expect(n.currentState.deck!.slides.first.title, 'Versie 2');
        await n.serverFile!.replace(Uint8List(0));
        expect(n.serverFile!.readOnly, isTrue);
        n.updateSlide(0, slide.copyWith(title: 'Versie 3'));
        expect(n.currentState.deck!.slides.first.title, 'Versie 2');
        n.undo();
        expect(n.currentState.deck!.slides.first.title, 'Versie 2');
      },
    );
  });
}
