@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/browser_deck_store.dart';
import 'package:ocideck/services/disk_traces.dart';
import 'package:ocideck/services/git/draft_store_web.dart';
import 'package:ocideck/services/git/outbox.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_web/shared_preferences_web.dart';
import 'package:web/web.dart' as web;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const scope = 'proef-3756';
  const other = '${scope}0';
  const pending = PendingCommit(
    deckDir: 'decks/proef',
    branch: 'main',
    message: 'fictief',
    baseSha: 'abc',
  );
  final files = {'deck.md': Uint8List.fromList(utf8.encode('# Voorbeeld'))};

  String? stored(String key) => web.window.localStorage.getItem('flutter.$key');

  setUp(() async {
    SharedPreferencesPlugin.registerWith(null);
    final prefs = await SharedPreferences.getInstance();
    const keys = {
      'git_draft::$scope::decks/proef',
      'git_outbox::$scope::decks/proef',
      'git_draft::$scope::decks/zonder-opdracht',
      'git_draft::$scope::decks/andere-tab',
      'git_draft::$other::decks/proef',
      'git_outbox::$other::decks/proef',
      'git_draft::decks/proef',
      'git_outbox::decks/proef',
      '${BrowserDeckStore.key}proef-3756',
    };
    expect(keys.map(stored), everyElement(isNull));
    addTearDown(() async {
      await prefs.reload();
      for (final key in keys) {
        await prefs.remove(key);
      }
    });
  });

  test(
    'bevestigd weggooien wist de intentie en alle eigen concepten in Chrome',
    () async {
      final prefs = await SharedPreferences.getInstance();
      for (final repo in [scope, other, '']) {
        await PrefsDraftStore(scope: repo).writeDeck(pending.deckDir, files);
        await Outbox(scope: repo).enqueue(pending);
      }
      await PrefsDraftStore(
        scope: scope,
      ).writeDeck('decks/zonder-opdracht', files);
      const separate = '${BrowserDeckStore.key}proef-3756';
      await BrowserDeckStore().save(
        'Losse presentatie',
        files['deck.md']!,
        id: 'proef-3756',
      );
      const protected = [
        'git_draft::$other::decks/proef',
        'git_outbox::$other::decks/proef',
        'git_draft::decks/proef',
        'git_outbox::decks/proef',
        separate,
      ];
      final keep = {for (final key in protected) key: stored(key)};
      expect(keep.values, everyElement(isNotNull));
      const draft = 'git_draft::$scope::decks/proef';
      const orphan = 'git_draft::$scope::decks/zonder-opdracht';
      const intent = 'git_outbox::$scope::decks/proef';
      for (final key in [draft, orphan, intent]) {
        expect(stored(key), isNotNull);
      }

      const lateDraft = 'git_draft::$scope::decks/andere-tab';
      web.window.localStorage.setItem('flutter.$lateDraft', jsonEncode('{}'));
      expect(prefs.containsKey(lateDraft), isFalse);
      final report = await DiskTraces().removeGitTraces(
        scope,
        discardPendingWork: true,
      );
      expect(report.cleanupIncomplete, isFalse);
      await prefs.reload();
      expect(stored(intent), isNull);
      expect(stored(draft), isNull);
      expect(stored(orphan), isNull);
      expect(stored(lateDraft), isNull);
      expect(report.removedDraftKeys, 3);
      expect(report.removedOutboxKeys, 1);
      expect(await PrefsDraftStore(scope: scope).deckDirs(), isEmpty);
      for (final key in protected) {
        expect(stored(key), keep[key]);
      }
    },
  );

  test('los concept blokkeert opruimen zonder bevestiging', () async {
    final drafts = PrefsDraftStore(scope: scope);
    await drafts.writeDeck(pending.deckDir, files);
    final report = await DiskTraces().removeGitTraces(scope);
    expect(report.refused, isTrue);
    expect(stored('git_draft::$scope::decks/proef'), isNotNull);
    expect(await drafts.readDeck(pending.deckDir), files);
  });
}
