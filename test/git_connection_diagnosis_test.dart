import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/git_settings.dart';
import 'package:ocideck/services/git/git_connection_diagnosis.dart';
import 'package:ocideck/services/git/git_forge.dart';
import 'package:ocideck/services/git/git_transport.dart';
import 'package:ocideck/services/git/gitea_forge.dart';
import 'package:ocideck/services/git/github_forge.dart';
import 'package:ocideck/services/git/gitlab_forge.dart';

void main() {
  for (final provider in GitProvider.values) {
    group(provider.name, () {
      final config = GitRepoConfig(
        baseUrl: provider == GitProvider.github
            ? 'https://github.com'
            : 'https://forge.example.org',
        provider: provider,
        owner: '',
        repo: '',
      );
      final userPath = switch (provider) {
        GitProvider.github => '/user',
        GitProvider.gitea => '/api/v1/user',
        GitProvider.gitlab => '/api/v4/user',
      };
      final listPath = switch (provider) {
        GitProvider.github => '/user/repos',
        GitProvider.gitea => '/api/v1/user/repos',
        GitProvider.gitlab => '/api/v4/projects',
      };
      final namespace = provider == GitProvider.gitlab
          ? 'groep/subgroep'
          : 'org';
      final slugKey = provider == GitProvider.gitlab
          ? 'path_with_namespace'
          : 'full_name';

      test(
        'finds account and paginated repositories before one is selected',
        () async {
          final traffic = _Transport((uri) {
            expect(
              uri.host,
              provider == GitProvider.github
                  ? 'api.github.com'
                  : 'forge.example.org',
            );
            if (uri.path == userPath) {
              return _json(200, {
                (provider == GitProvider.gitlab ? 'username' : 'login'):
                    'viewer',
              });
            }
            expect(uri.path, listPath);
            final page = int.parse(uri.queryParameters['page']!);
            if (provider == GitProvider.gitlab) {
              expect(uri.queryParameters['membership'], 'true');
            }
            return _json(200, [
              if (page < 3)
                {slugKey: '$namespace/deck$page', 'default_branch': 'master'},
            ]);
          });
          final forge = _forge(config, traffic) as GitForgeAccount;
          expect(await forge.authenticate(), 'viewer');
          final first = await forge.listRepositories(1);
          expect(first.repositories.single.slug, '$namespace/deck1');
          expect(first.repositories.single.defaultBranch, 'master');
          expect(first.hasNext, isTrue);
          expect(
            (await forge.listRepositories(2)).repositories.single.owner,
            namespace,
          );
          expect((await forge.listRepositories(3)).hasNext, isFalse);
        },
      );

      test(
        'preserves a confirmed account when a repository returns 404',
        () async {
          final configured = config.copyWith(owner: namespace, repo: 'deck');
          final traffic = _Transport(
            (uri) => uri.path == userPath
                ? _json(200, {
                    (provider == GitProvider.gitlab ? 'username' : 'login'):
                        'viewer',
                  })
                : _json(404, {}),
          );
          final result = await diagnoseGitConnection(
            configured,
            token: 'test',
            branch: 'main',
            adapter: _forge(configured, traffic),
          );
          expect(result.account, 'viewer');
          expect(result.repositoryError, GitForgeError.notFound);
          expect(result.reachable, isFalse);
          expect(traffic.closed, isTrue);
        },
      );
    });
  }

  test(
    'a rejected account and an explicit invalid branch remain distinct',
    () async {
      const config = GitRepoConfig(
        baseUrl: 'https://forge.example.org',
        owner: 'org',
        repo: 'decks',
      );
      final traffic = _Transport(
        (uri) => switch (uri.path) {
          '/api/v1/user' => _json(401, {}),
          '/api/v1/repos/org/decks' => _json(200, {
            'default_branch': 'main',
            'permissions': {'push': false},
          }),
          '/api/v1/repos/org/decks/branches/gone' => _json(404, {}),
          _ => fail('Unexpected GET: $uri'),
        },
      );
      final result = await diagnoseGitConnection(
        config,
        token: 'test',
        branch: 'gone',
        adapter: _forge(config, traffic),
      );
      expect(result.accountError, GitForgeError.auth);
      expect(result.repository?.canPush, isFalse);
      expect(result.branchError, GitForgeError.notFound);
      expect(result.reachable, isFalse);
    },
  );
}

GitForge _forge(GitRepoConfig config, _Transport transport) =>
    switch (config.provider) {
      GitProvider.gitea => GiteaForge(
        config: config,
        token: 'test',
        transport: transport,
      ),
      GitProvider.github => GitHubForge(
        config: config,
        token: 'test',
        transport: transport,
      ),
      GitProvider.gitlab => GitLabForge(
        config: config,
        token: 'test',
        transport: transport,
      ),
    };

GitResponse _json(int status, Object json) =>
    GitResponse(status, Uint8List.fromList(utf8.encode(jsonEncode(json))));

final class _Transport implements GitTransport {
  _Transport(this.reply);

  final GitResponse Function(Uri) reply;
  bool closed = false;

  @override
  Future<GitResponse> get(
    Uri uri, {
    required Map<String, String> headers,
    required int maxBytes,
  }) async => reply(uri);

  @override
  Future<GitResponse> send(
    String method,
    Uri uri, {
    required Map<String, String> headers,
    required List<int> body,
    required int maxBytes,
  }) async => fail('Unexpected mutation');

  @override
  void close() => closed = true;
}
