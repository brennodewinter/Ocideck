import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/library_folder.dart';
import '../platform/platform_features.dart';
import '../services/custom_template_library.dart';
import 'settings_provider.dart';

/// De eigen sjablonen uit de `templates/`-map van elke bibliotheek.
///
/// Geen opslag in de instellingen: de map ís de bron, dus elke kiezer leest
/// hem opnieuw. `autoDispose` zorgt dat een kiezer die opengaat een verse scan
/// krijgt — een sjabloon dat de gebruiker net in de map zette staat er dan
/// zonder herstart in. Na een eigen import of "Bewaar als sjabloon" maakt de
/// aanroeper deze provider ongeldig.
///
/// Op web bestaat geen lokale bibliotheek, en eigen sjablonen krijgen daar
/// bewust geen browseropslag: de lijst is daar altijd leeg.
final customTemplatesProvider =
    FutureProvider.autoDispose<List<CustomTemplate>>((ref) async {
      if (!supportsLocalProjectFolders) return const [];
      // Op de gecodeerde vorm: `libraries` is een afgeleide lijst die bij elke
      // instellingenwijziging nieuw is, en zou anders elke keer een scan geven.
      final encoded = ref.watch(
        settingsProvider.select((s) => LibraryFolder.encodeList(s.libraries)),
      );
      return scanCustomTemplates(LibraryFolder.decodeList(encoded));
    });
