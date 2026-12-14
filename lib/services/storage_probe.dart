import '../models/storage_connection.dart';
import 'git/git_connection_diagnosis.dart';
import 'git/git_forge.dart';
import '../utils/log.dart';
import 's3/s3_service.dart';
import 'secret_store.dart';
import 'webdav_service.dart';

/// Eén bereikbaarheidstest per verbindingssoort — dezelfde `probe()` die de
/// testknop op het opslag-tabblad al gebruikte, nu ook aanspreekbaar zonder
/// dat de instellingendialoog open staat. De geheimen komen uit de
/// sleutelhanger via [SecretStore]; er wordt niets extra bewaard.
///
/// Geeft `true` als de verbinding antwoordt, `false` bij elke uitkomst die
/// niet "bereikbaar" is — onbereikbaar, verkeerd wachtwoord, weigering. Het
/// lampje kent maar drie kleuren; de onderscheidende foutteksten blijven
/// waar ze horen: bij de testknop op het tabblad.
Future<bool> probeStorageConnection(
  StorageConnection connection,
  SecretStore secrets,
) => switch (connection) {
  // Lokaal is per afspraak bereikbaar: een map op deze computer hoeft niet
  // "getest" te worden om groen te mogen tonen.
  LocalConnection() => Future.value(true),
  WebdavConnection() => _probeWebdav(connection, secrets),
  S3Connection() => _probeS3(connection, secrets),
  GitConnection() => probeStoredGitConnection(
    connection,
    secrets,
  ).then((result) => result.reachable),
};

Future<bool> _probeWebdav(WebdavConnection c, SecretStore secrets) async {
  try {
    final password = await secrets.readWebdavPassword(
      c.server.baseUrl,
      c.server.username,
    );
    await WebdavService(server: c.server, password: password ?? '').probe();
    return true;
  } catch (e, st) {
    logError('opslagprobe: WebDAV ${c.server.host}', e, st);
    return false;
  }
}

Future<bool> _probeS3(S3Connection c, SecretStore secrets) async {
  try {
    final key = await secrets.readS3SecretKey(
      c.bucket.endpoint,
      c.bucket.accessKeyId,
    );
    await S3Service(bucket: c.bucket, secretAccessKey: key ?? '').probe();
    return true;
  } catch (e, st) {
    logError('opslagprobe: S3 ${c.bucket.endpoint}', e, st);
    return false;
  }
}

Future<GitConnectionDiagnosis> probeStoredGitConnection(
  GitConnection connection,
  SecretStore secrets,
) async {
  final repo = connection.repo;
  try {
    final token = await secrets.readGitToken(repo.baseUrl, repo.owner);
    return await diagnoseGitConnection(
      repo,
      token: token ?? '',
      branch: repo.defaultBranch,
    );
  } on Exception catch (error, stack) {
    logError('opslagprobe: Git-sleutelhanger of server', error, stack);
    return const GitConnectionDiagnosis(accountError: GitForgeError.auth);
  }
}
