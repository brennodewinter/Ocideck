@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/git_settings.dart';
import 'package:ocideck/models/storage_connection.dart';
import 'package:ocideck/services/disk_traces.dart';
import 'package:ocideck/services/git/draft_store_io.dart';
import 'package:ocideck/services/git/draft_store_web.dart';
import 'package:ocideck/services/git/outbox.dart';
import 'package:ocideck/services/secret_store.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

final class _FailingPreferences extends InMemorySharedPreferencesStore {
  _FailingPreferences(this.prefix, this.throwOnDelete) : super.withData({});

  String prefix;
  final bool throwOnDelete;

  @override
  Future<bool> remove(String key) async {
    if (key.startsWith('flutter.$prefix::')) {
      if (throwOnDelete) throw StateError('wissen geweigerd');
      return false;
    }
    return super.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const repo = GitRepoConfig(
    baseUrl: 'https://git.invalid',
    owner: 'team',
    repo: 'proef',
  );
  final scope = repo.storageSlug;
  const connection = GitConnection(id: 'een', name: 'Eerste', repo: repo);
  const commit = PendingCommit(
    deckDir: 'decks/plan',
    branch: 'main',
    message: 'voorbeeld',
    baseSha: 'abc',
  );
  final files = {
    'deck.md': Uint8List.fromList([65]),
  };
  late Directory support;
  late DiskTraces traces;
  late SecretStore secrets;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    secrets = SecretStore(canStore: true);
    support = Directory.systemTemp.createTempSync('ocideck_discard_');
    traces = DiskTraces(supportDir: support, tempDir: support);
  });
  tearDown(() => support.deleteSync(recursive: true));

  Future<SettingsNotifier> configure() async {
    final notifier = SettingsNotifier(diskTraces: traces, secretStore: secrets);
    addTearDown(notifier.dispose);
    await notifier.ready;
    await notifier.addConnection(connection);
    return notifier;
  }

  const localPath = 'decks/plan/deck.md';
  const assetPath = 'decks/plan/images/nieuw.png';
  Future<File> writeLocal(
    String slug, {
    String text = 'A',
    bool withAsset = false,
  }) async {
    final root = Directory('${support.path}/git_mirror/$slug');
    await FileDraftStore(baseDir: root).writeDeck(commit.deckDir, {
      localPath: Uint8List.fromList(text.codeUnits),
      if (withAsset) assetPath: Uint8List.fromList([0, 255, 17]),
    });
    return File('${root.path}/$localPath');
  }

  test(
    'een lokaal concept zonder opdracht vereist eigen toestemming',
    () async {
      final notifier = await configure();
      // De app stopte na het schrijven van de tekst maar vóór het inplannen.
      final draft = await writeLocal(scope);
      final other = await writeLocal('${scope}0', text: 'Andere repo');
      final work = await traces.pendingGitWorkFor(scope);
      expect(await notifier.setConnections(const []), isFalse);
      expect(notifier.state.connections.single.id, connection.id);
      expect(await draft.readAsString(), 'A');
      expect(work.commits, isEmpty);
      expect(work.otherDecks, {commit.deckDir});

      expect(
        await notifier.setConnections(
          const [],
          confirmedGitWork: {scope: work},
        ),
        isTrue,
      );
      expect(notifier.state.connections, isEmpty);
      expect(await draft.exists(), isFalse);
      expect(await other.readAsString(), 'Andere repo');
    },
  );

  for (final change in [
    'een nieuwe afbeelding',
    'een verwijderde afbeelding',
    'gewijzigde tekst',
  ]) {
    final asset = change == 'een nieuwe afbeelding';
    test('bestaande opdracht geeft geen toestemming voor $change', () async {
      final notifier = await configure();
      final draft = await writeLocal(
        scope,
        withAsset: change == 'een verwijderde afbeelding',
      );
      final stamp = await draft.lastModified();
      final queue = Outbox(scope: scope);
      await queue.enqueue(commit);
      final approved = await traces.pendingGitWorkFor(scope);
      expect(approved.commits.single.deckDir, commit.deckDir);
      expect(approved.otherDecks, isEmpty);

      // De opdracht blijft gelijk, evenals de lengte en tijd van deck.md.
      final text = change == 'gewijzigde tekst' ? 'B' : 'A';
      await writeLocal(scope, text: text, withAsset: asset);
      await draft.setLastModified(stamp);
      expect(
        await notifier.setConnections(
          const [],
          confirmedGitWork: {scope: approved},
        ),
        isFalse,
      );
      expect(notifier.state.connections.single.id, connection.id);
      expect((await queue.pending()).single.message, commit.message);
      expect(await draft.readAsString(), text);
      if (asset) {
        final image = File('${support.path}/git_mirror/$scope/$assetPath');
        expect(await image.readAsBytes(), [0, 255, 17]);
      }

      final current = await traces.pendingGitWorkFor(scope);
      expect(
        await notifier.setConnections(
          const [],
          confirmedGitWork: {scope: current},
        ),
        isTrue,
      );
      expect(await queue.isEmpty, isTrue);
      expect(await draft.parent.exists(), isFalse);
    });
  }

  test(
    'de laatste verwijzing bepaalt of de gedeelde werkkopie weg mag',
    () async {
      final notifier = await configure();
      await notifier.addConnection(
        const GitConnection(id: 'twee', name: 'Tweede', repo: repo),
      );
      await secrets.writeGitToken(repo.baseUrl, repo.owner, 'fictief');
      final drafts = PrefsDraftStore(scope: scope);
      await drafts.writeDeck(commit.deckDir, files);
      await Outbox(scope: scope).enqueue(commit);
      final clone = Directory('${support.path}/git_clone/$scope')
        ..createSync(recursive: true);
      final local = await writeLocal(scope);
      final mirror = Directory('${support.path}/git_mirror/$scope');
      final userData = File('${support.path}/mijn-eigen-deck.md')..createSync();
      await notifier.removeConnection('een', discardPendingWork: true);
      expect(await drafts.hasDeck(commit.deckDir), isTrue);
      expect(await traces.pendingCommitCount(), 1);
      expect(clone.existsSync(), isTrue);
      expect(mirror.existsSync(), isTrue);
      expect(await local.readAsString(), 'A');

      await notifier.removeConnection('twee', discardPendingWork: true);
      expect(await drafts.hasDeck(commit.deckDir), isFalse);
      expect(await traces.pendingCommitCount(), 0);
      expect(clone.existsSync(), isFalse);
      expect(mirror.existsSync(), isFalse);
      expect(userData.existsSync(), isTrue);
      expect(await secrets.readGitToken(repo.baseUrl, repo.owner), 'fictief');
    },
  );

  test(
    'een los concept of onleesbare opdracht telt mee vóór wissen en reset',
    () async {
      final notifier = await configure();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('git_draft::$scope::decks/los', 'kapot');
      await prefs.setString('git_outbox::$scope::decks/ander', 'kapot');
      final work = await traces.pendingGitWorkFor(scope);
      expect(work.commits, isEmpty);
      expect(work.otherDecks, {'decks/los', 'decks/ander'});
      expect((await traces.removeGitTraces(scope)).refused, isTrue);
      expect(await traces.pendingCommitCount(), 2);
      expect(await notifier.resetToInitialState(), isFalse);
      expect(await traces.pendingCommitCount(), 2);
      final removed = await traces.removeGitTraces(
        scope,
        discardPendingWork: true,
      );
      expect(removed.removedDraftKeys, 1);
      expect(removed.removedOutboxKeys, 1);
      expect(await traces.pendingCommitCount(), 0);
    },
  );

  for (final prefix in ['git_draft', 'git_outbox']) {
    for (final throwsError in [false, true]) {
      test(
        'mislukte verwijdering van $prefix blijft zichtbaar en herstelbaar (exceptie $throwsError)',
        () async {
          final store = _FailingPreferences(prefix, throwsError);
          SharedPreferencesStorePlatform.instance = store;
          final notifier = await configure();
          await PrefsDraftStore(scope: scope).writeDeck(commit.deckDir, files);
          await Outbox(scope: scope).enqueue(commit);
          await expectLater(
            notifier.removeConnection('een', discardPendingWork: true),
            throwsStateError,
          );
          expect(notifier.state.connections.single.id, 'een');
          expect(await traces.pendingCommitCount(), 1);
          final prefs = await SharedPreferences.getInstance();
          expect(
            prefs.containsKey('$prefix::$scope::${commit.deckDir}'),
            isTrue,
          );
          store.prefix = 'voorbij';
          await notifier.removeConnection('een', discardPendingWork: true);
          expect(notifier.state.connections, isEmpty);
          expect(await traces.pendingCommitCount(), 0);
        },
      );
    }
  }

  test('een ongeldige scope verwijdert nooit een bovenliggende map', () async {
    final dir = Directory('${support.path}/git_mirror/$scope')
      ..createSync(recursive: true);
    final drafts = PrefsDraftStore(scope: scope);
    await drafts.writeDeck(commit.deckDir, files);
    for (final value in ['', '.', '..', '../git_mirror', '$scope::decks']) {
      await traces.removeGitTraces(value, discardPendingWork: true);
      expect(dir.existsSync(), isTrue);
      expect(await drafts.hasDeck(commit.deckDir), isTrue);
    }
  });
}
