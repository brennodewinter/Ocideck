import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../models/git_settings.dart';
import '../../utils/log.dart';
import 'draft_store.dart';

/// De werkkopie op web: de sleutel/waarde-opslag van de browser.
///
/// §8.3 wilde hier eerst een IndexedDB-concept. Dat was het zwaarste mechanisme
/// kiezen zonder naar de lading te kijken, want **een deck-werkkopie is tekst,
/// alles ervan**: `deck.md` is markdown, en `AnnotationCodec.encode` en
/// `UserNotesCodec.encode` geven allebei een `String` (JSON). Er is geen binair
/// lid. Een objectdatabase om markdown te bewaren is niet gratis: via interop
/// zou hij bovendien het enige ongeteste stuk van dit backend zijn geweest, want
/// deze repo draait élke test op de VM en heeft geen browser-target.
/// `shared_preferences` heeft dat probleem niet — die wordt hier al overal
/// gemockt.
///
/// Assetbytes horen hier niet: een gepoolde asset staat op de forge, en een nog
/// niet gepushte nieuwe afbeelding leeft in de `WebAssetStore`, die al expliciet
/// vluchtig is. Deze store erft die beperking, hij voegt er geen toe — en is nog
/// altijd beter dan vandaag, waar op web niets een herlaad overleeft.
DraftStore createDraftStore({String scope = ''}) =>
    PrefsDraftStore(scope: scope);

class PrefsDraftStore implements DraftStore {
  PrefsDraftStore({SharedPreferences? prefs, this.scope = ''})
    : _injected = prefs;

  /// De repo waar deze werkkopie bij hoort (`GitRepoConfig.storageSlug`). Zonder
  /// scope deelden twee repo's met een gelijknamig deck één sleutel, en won
  /// simpelweg wie het laatst opsloeg.
  final String scope;

  final SharedPreferences? _injected;
  SharedPreferences? _cached;

  static const String _prefix = 'git_draft::';

  /// Cap per deck. De browser geeft grofweg 5 MB per origin, gedeeld met álle
  /// andere instellingen — vandaar ruim eronder. Een `deck.md` van deze orde
  /// bestaat in de praktijk niet; `FileService.maxDeckMarkdownBytes` (32 MiB) is
  /// een grens tegen vijandige invoer, geen maat voor een presentatie. Wie er
  /// tóch overheen gaat krijgt een eerlijke melding in plaats van een stille
  /// afkap.
  static const int maxDraftBytes = 2 * 1024 * 1024;

  @override
  bool get isDurable => true;

  Future<SharedPreferences> _prefs() async =>
      _injected ?? (_cached ??= await SharedPreferences.getInstance());

  String get _scopedPrefix => scope.isEmpty ? _prefix : '$_prefix$scope::';

  String _keyFor(String deckDir) => '$_scopedPrefix$deckDir';

  @override
  Future<int> adoptLegacyEntries() async {
    if (scope.isEmpty) return 0;
    final prefs = await _prefs();
    var moved = 0;
    for (final key in prefs.getKeys().toList()) {
      if (!key.startsWith(_prefix)) continue;
      final rest = key.substring(_prefix.length);
      if (rest.contains('::')) continue; // hoort al bij een repo
      final raw = prefs.getString(key);
      if (raw == null) continue;
      final target = _keyFor(rest);
      // Staat er al iets onder de nieuwe sleutel, dan is dát het actuele werk.
      if (!prefs.containsKey(target)) {
        await prefs.setString(target, raw);
        moved++;
      }
      await prefs.remove(key);
    }
    return moved;
  }

  @override
  Future<void> writeDeck(String deckDir, Map<String, Uint8List> files) async {
    // De aanname "alles is tekst" wordt hier gecontroleerd in plaats van
    // aangenomen. Komt er ooit een binair lid bij, dan zegt deze fout dat — in
    // plaats van dat het stil als kapotte UTF-8 wordt weggeschreven.
    final text = <String, String>{};
    for (final entry in files.entries) {
      try {
        text[entry.key] = utf8.decode(entry.value);
      } on FormatException {
        throw DraftStoreUnsupported(
          'Dit lid is geen tekst en past niet in de webwerkkopie: ${entry.key}',
        );
      }
    }

    final encoded = jsonEncode(text);
    final size = utf8.encode(encoded).length;
    if (size > maxDraftBytes) {
      throw DraftStoreUnsupported(
        'Deze presentatie is te groot voor de webversie ($size bytes). '
        'Gebruik de desktopversie.',
      );
    }
    await (await _prefs()).setString(_keyFor(deckDir), encoded);
  }

  @override
  Future<Map<String, Uint8List>> readDeck(String deckDir) async {
    final raw = (await _prefs()).getString(_keyFor(deckDir));
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      return {
        for (final entry in decoded.entries)
          entry.key: Uint8List.fromList(utf8.encode(entry.value! as String)),
      };
    } catch (e) {
      // Een onleesbaar concept mag niet als een leeg (verworpen) deck lezen:
      // dan haalt de sync-motor de wachtende commit stil weg en meldt "niets te
      // synchroniseren", terwijl er juist offline werk verloren dreigt te gaan.
      // Meld corruptie apart, zodat de aanroeper er een échte fout van maakt.
      logError('PrefsDraftStore: concept onleesbaar (${logName(deckDir)})', e);
      throw DraftStoreCorrupt(deckDir, e);
    }
  }

  @override
  Future<bool> hasDeck(String deckDir) async =>
      (await _prefs()).containsKey(_keyFor(deckDir));

  @override
  Future<void> discardDeck(String deckDir) async {
    // Wist alléén deze sleutel, nooit het hele domein: hier staan ook de
    // instellingen van de gebruiker.
    if (!await (await _prefs()).remove(_keyFor(deckDir))) {
      throw StateError('Git-concept niet verwijderd');
    }
  }

  /// Ook achtergebleven en onleesbare concepten horen bij de werkkopie.
  /// Lees voor het opruimen alleen de sleutels, zonder de inhoud te openen.
  Future<List<String>> storedDeckDirs() async {
    final prefs = await _prefs();
    return <String>[
      for (final key in prefs.getKeys())
        if (key.startsWith(_scopedPrefix) &&
            // Ongescoped mag de sleutels van andere repo's niet oppikken.
            !(scope.isEmpty &&
                key.substring(_scopedPrefix.length).contains('::')))
          key.substring(_scopedPrefix.length),
    ]..sort();
  }

  @override
  Future<List<String>> deckDirs() async {
    final dirs = await storedDeckDirs();
    // Alleen wat de layout volgt: een sleutel die iets anders is geworden is
    // geen deck.
    return dirs.where((d) => GitRepoLayout.deckNameOf(d) != null).toList();
  }
}
