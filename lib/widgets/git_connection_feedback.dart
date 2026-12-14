import '../l10n/app_localizations.dart';
import '../services/git/git_connection_diagnosis.dart';
import '../services/git/git_forge.dart';
import '../utils/user_facing_error.dart';

String gitConnectionFailure(
  AppLocalizations l10n,
  GitForgeError error,
) => switch (error) {
  GitForgeError.notFound => l10n.d(
    'Repository niet gevonden — of je token mag hem niet zien. Controleer eigenaar en repositorynaam.',
  ),
  GitForgeError.forbidden => l10n.d(
    'U hebt geen toegang tot deze bestanden of deze actie.',
  ),
  _ => gitForgeErrorMessage(l10n, GitForgeException(error, '')),
};

String gitDiagnosisMessage(
  AppLocalizations l10n,
  GitConnectionDiagnosis diagnosis,
) {
  final repository = diagnosis.repository;
  final account = diagnosis.account;
  final accountError = diagnosis.accountError;
  final repositoryError = diagnosis.repositoryError;
  final branchError = diagnosis.branchError;
  final lines = [
    if (account != null)
      '${l10n.d('Aanmelden')} · ${l10n.d('Gelukt')} · $account'
    else if (accountError != null)
      '${l10n.d('Aanmelden')} · ${gitConnectionFailure(l10n, accountError)}',
    if (repository != null)
      '${l10n.d('Repository')} · ${l10n.d('Verbinding gelukt')}'
    else if (repositoryError != null)
      '${l10n.d('Repository')} · ${gitConnectionFailure(l10n, repositoryError)}',
    if (branchError != null)
      '${l10n.d('Branch (optioneel)')} · ${gitForgeErrorMessage(l10n, GitForgeException(branchError, ''))}',
    if (repository != null)
      '${l10n.d('de standaardbranch heet')} ${repository.defaultBranch}',
    if (repository?.isEmpty == true)
      l10n.d('de repository is nog leeg; de eerste opslag vult hem'),
    if (repository != null)
      switch (repository.canPush) {
        true => '${l10n.d('Schrijfrechten')} · ${l10n.d('Gelukt')}',
        false => l10n.d(
          'let op: dit token mag alleen lezen, dus opslaan zal mislukken',
        ),
        null => '${l10n.d('Schrijfrechten')} · ${l10n.d('Onbekend')}',
      },
  ];
  return lines.isEmpty
      ? l10n.d('Vul server-URL, eigenaar en repository in')
      : lines.join('\n');
}
