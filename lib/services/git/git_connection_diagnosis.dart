import 'dart:async';

import '../../models/git_settings.dart';
import 'git_forge.dart';
import 'git_forge_factory.dart';

/// Authentication, repository access and branch reachability can fail independently.
final class GitConnectionDiagnosis {
  const GitConnectionDiagnosis({
    this.account,
    this.accountError,
    this.repository,
    this.repositoryError,
    this.branchError,
  });

  final String? account;
  final GitForgeError? accountError;
  final RepoProbe? repository;
  final GitForgeError? repositoryError;
  final GitForgeError? branchError;

  bool get reachable => repository != null && branchError == null;
  bool get warning => accountError != null || repository?.canPush == false;
  bool get certificateRejected =>
      accountError == GitForgeError.tls || repositoryError == GitForgeError.tls;
}

Future<GitConnectionDiagnosis> diagnoseGitConnection(
  GitRepoConfig config, {
  required String token,
  required String? branch,
  GitForge? adapter,
}) async {
  final forge = adapter ?? createGitForge(config: config, token: token);
  try {
    final account = token.trim().isNotEmpty && forge is GitForgeAccount
        ? await _attempt((forge as GitForgeAccount).authenticate)
        : null;
    final repository = config.isConfigured ? await _attempt(forge.probe) : null;
    final probe = repository?.value;
    final branchResult =
        probe != null &&
            !probe.isEmpty &&
            branch != null &&
            branch != probe.defaultBranch
        ? await _attempt(() => forge.headSha(branch))
        : null;
    return GitConnectionDiagnosis(
      account: account?.value,
      accountError: account?.error,
      repository: probe,
      repositoryError: repository?.error,
      branchError: branchResult?.error,
    );
  } finally {
    forge.close();
  }
}

Future<({T? value, GitForgeError? error})> _attempt<T>(
  Future<T> Function() operation,
) async {
  try {
    return (value: await operation(), error: null);
  } on GitForgeException catch (error) {
    return (value: null, error: error.kind);
  } on TimeoutException {
    return (value: null, error: GitForgeError.timeout);
  } on Exception {
    return (value: null, error: GitForgeError.network);
  }
}
