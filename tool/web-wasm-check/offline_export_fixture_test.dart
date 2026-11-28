import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/marp_html_service.dart';

const _pixel =
    'data:image/png;base64,'
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMBAAjRN8sAAAAASUVORK5CYII=';

void main() {
  test('exports standalone slides and a continuous document', () async {
    const markdown = r'''
---
marp: true
backgroundImage: "url('workshop-background.png')"
---

# Offline workshop

![Workshop illustration](workshop.png)

The formula is $x^2$.

```mermaid
flowchart LR
  Collect --> Review
```
''';
    final service = MarpHtmlService(
      loadAsset: (asset) => File(asset).readAsString(),
    );
    for (final continuous in [false, true]) {
      final html = await service.build(
        markdown,
        htmlLang: 'en',
        embedImage: (_) async => _pixel,
        continuous: continuous,
      );
      final mode = continuous ? 'document' : 'slides';
      final target = File('build/html-offline/$mode.html');
      await target.parent.create(recursive: true);
      await target.writeAsString(html);
    }
  });
}
