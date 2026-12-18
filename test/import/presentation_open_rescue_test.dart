import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/widgets/shell/presentation_import_action.dart';

/// Regressie voor #1175: wie een `.odp` (of `.pptx`/`.key`) via "Openen" koos,
/// liep dood op "OciDeck opent Markdown" en vond de importroute niet. De
/// herkenning hieronder is de kern van de uitweg: een presentatie krijgt een
/// importdialoog, Markdown en andere bestanden blijven met rust.
void main() {
  group('isImportablePresentationName', () {
    test('herkent de importformaten, hoofdletters inbegrepen', () {
      expect(isImportablePresentationName('talk.odp'), isTrue);
      expect(isImportablePresentationName('deck.pptx'), isTrue);
      expect(isImportablePresentationName('merk.POTX'), isTrue);
      expect(isImportablePresentationName('keynote.key'), isTrue);
      expect(isImportablePresentationName('LUID.ODP'), isTrue);
      expect(isImportablePresentationName('/home/kwoot/verhaal.odp'), isTrue);
    });

    test('laat Markdown en andere bestanden met rust', () {
      expect(isImportablePresentationName('notities.md'), isFalse);
      expect(isImportablePresentationName('deck.ocideck'), isFalse);
      expect(isImportablePresentationName('plaatje.png'), isFalse);
      expect(isImportablePresentationName('README'), isFalse);
      // Punt zit alleen in een map, het bestand zelf heeft geen extensie.
      expect(isImportablePresentationName('map.v2/losbestand'), isFalse);
    });
  });
}
