@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/git_settings.dart';
import 'package:ocideck/models/storage_connection.dart';
import 'package:ocideck/services/browser_deck_store.dart';
import 'package:ocideck/services/disk_traces.dart';
import 'package:ocideck/services/git/draft_store_web.dart';
import 'package:ocideck/services/git/outbox.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_web/shared_preferences_web.dart';
import 'package:web/web.dart' as web;

// De andere tab schrijft rechtstreeks in de browseropslag, buiten de
// voorkeurencache, nadat Instellingen de opruiming heeft vrijgegeven.
class _ConcurrentEdit extends DiskTraces {
  _ConcurrentEdit(this.edit);

  final void Function() edit;

  @override
  Future<TraceRemoval> removeTracesOf(
    StorageConnection connection, {
    bool discardPendingWork = false,
    PendingGitWork? confirmedGitWork,
  }) {
    edit();
    return super.removeTracesOf(
      connection,
      discardPendingWork: discardPendingWork,
      confirmedGitWork: confirmedGitWork,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const repo = GitRepoConfig(
    baseUrl: 'https://git.invalid',
    owner: 'team',
    repo: 'proef-3756',
  );
  final slug = repo.storageSlug;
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
    final keys = {
      'storageConnections',
      'git_draft::$slug::decks/proef',
      'git_draft::$slug::decks/andere-tab',
      'git_outbox::$slug::decks/proef',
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

  for (final dir in ['decks/proef', 'decks/andere-tab']) {
    test(
      'late wijziging van $dir vraagt opnieuw toestemming in Chrome',
      () async {
        final draftKey = 'git_draft::$slug::$dir';
        final intentKey = 'git_outbox::$slug::${pending.deckDir}';
        final next = jsonEncode(jsonEncode({'deck.md': '# Andere tab'}));
        final traces = _ConcurrentEdit(() {
          web.window.localStorage.setItem('flutter.$draftKey', next);
        });
        final notifier = SettingsNotifier(diskTraces: traces);
        addTearDown(notifier.dispose);
        await notifier.ready;
        await notifier.addConnection(
          const GitConnection(id: 'een', name: 'Git', repo: repo),
        );
        await PrefsDraftStore(scope: slug).writeDeck(pending.deckDir, files);
        await Outbox(scope: slug).enqueue(pending);
        final confirmed = await traces.pendingGitWorkFor(slug);
        final intent = stored(intentKey);
        expect(intent, isNotNull);
        final removed = await notifier.setConnections(
          const [],
          confirmedGitWork: {slug: confirmed},
        );
        expect(stored(draftKey), next);
        expect(stored(intentKey), intent);
        expect(removed, isFalse);
        expect(notifier.currentState.connections.single.id, 'een');
      },
    );
  }

  test('los concept blokkeert opruimen zonder bevestiging', () async {
    final drafts = PrefsDraftStore(scope: scope);
    await drafts.writeDeck(pending.deckDir, files);
    final report = await DiskTraces().removeGitTraces(scope);
    expect(report.refused, isTrue);
    expect(stored('git_draft::$scope::decks/proef'), isNotNull);
    expect(await drafts.readDeck(pending.deckDir), files);
  });
}
