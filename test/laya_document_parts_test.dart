import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/laya_review_part.dart';
import 'package:ocideck/utils/laya_document_parts.dart';
import 'package:ocideck/utils/visible_markdown_search.dart';

List<LayaReviewPart> partsOf(String source) => buildLayaDocumentParts(
  source,
  VisibleMarkdownText(source),
  documentLabel: 'Document',
  introductionLabel: 'Inleiding',
  sectionLabel: 'Sectie',
);

void main() {
  test('een documenttitel en inleiding staan vóór de genummerde H2-koppen', () {
    final parts = partsOf('''
---
theme: verborgen
---
# Rapport

Dit is het voorwoord.

## Werkwijze

Een **eerste** stap.

### Details

Blijven in hetzelfde deel.

## Werkwijze

Een [tweede](https://example.invalid/intern) stap.
''');

    expect(parts.map((part) => part.label), [
      'Inleiding',
      '1. Werkwijze',
      '2. Werkwijze',
    ]);
    expect(parts.map((part) => part.text), [
      'Rapport\n\nDit is het voorwoord.',
      'Werkwijze\n\nEen eerste stap.\n\nDetails\n\nBlijven in hetzelfde deel.',
      'Werkwijze\n\nEen tweede stap.',
    ]);
  });

  test('een H1 na de inleiding blijft een hoofdstuk', () {
    final parts = partsOf('''
Inleidende tekst.

# **Hoofdstuk**

## Subkop

Tekst onder hoofdstuk.
''');

    expect(parts.map((part) => part.label), ['Inleiding', '1. Hoofdstuk']);
    expect(parts.map((part) => part.text), [
      'Inleidende tekst.',
      'Hoofdstuk\n\nSubkop\n\nTekst onder hoofdstuk.',
    ]);
  });

  test('zichtbare hoogste koppen winnen van schijnkoppen en verborgen hek', () {
    final parts = partsOf('''
<!-- niet zichtbaar
# Geen hoofdstuk
```markdown
-->
### Eerste

Zichtbare tekst.

#### Detail

Ook zichtbaar.

### Tweede

Laatste zin.
''');

    expect(parts.map((part) => part.label), ['1. Eerste', '2. Tweede']);
    expect(parts.map((part) => part.text), [
      'Eerste\n\nZichtbare tekst.\n\nDetail\n\nOok zichtbaar.',
      'Tweede\n\nLaatste zin.',
    ]);
  });

  test('document zonder koppen is één leesprojectie, ook als het leeg is', () {
    final part = partsOf('Een **korte** tekst. <!-- intern -->').single;
    expect(part.label, 'Document');
    expect(part.text, 'Een korte tekst.');
    expect(partsOf('<!-- intern -->').single.text, isEmpty);
  });
}
