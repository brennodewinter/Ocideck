import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:secret_storage/secret_storage.dart' as foundation;

import '../models/storage_connection.dart';
import '../utils/log.dart';

/// Of dit platform een sleutelbos heeft waar een geheim werkelijk veilig in kan.
///
/// **Op het web is dat er niet, en dat is geen detail.** De webkant van
/// `flutter_secure_storage` versleutelt met AES-GCM, maar bewaart de sleutel —
/// zonder `WebOptions.wrapKey` — met `exportKey('raw')` in diezelfde
/// `localStorage` als de cijfertekst. Sleutel en slot in één la: elk script op
/// die pagina leest het geheim terug. Een git-token, een S3-secret, een
/// WebDAV-wachtwoord of een AI-sleutel is daar dus niet beschermd, hoe het ook
/// heet.
///
/// Daarom slaat OciDeck op het web geen enkel geheim op. Weigeren is hier de
/// eerlijke uitkomst: het alternatief is een belofte die de opslag niet waar
/// kan maken, en `docs/PRIVACY.md` doet die belofte met zoveel woorden.
bool get platformCanStoreSecrets => foundation.platformCanStoreSecrets;

/// Wordt geworpen wanneer er een geheim weggeschreven wordt op een platform
/// zonder sleutelbos. Draagt geen geheim mee — alleen wélk geheim het betrof.
class SecretStoreUnsupported implements Exception {
  const SecretStoreUnsupported(this.label);

  /// De aanroep die geweigerd is, bijvoorbeeld `writeGitToken`. Nooit de waarde.
  final String label;

  @override
  String toString() =>
      'SecretStoreUnsupported: $label — dit platform heeft geen sleutelbos';
}

/// Eén plek voor app-geheimen in de OS-keychain (macOS/iOS Keychain, op andere
/// platforms de veilige backend van `flutter_secure_storage`). De rest van de
/// app hoeft zo niets van de keychain te weten en er belandt nooit een geheim
/// in het onversleutelde prefs-domein.
///
/// De generieke opslagoperaties komen uit AppFoundation; deze facade houdt de
/// OciDeck-sleutelcatalogus en de foutsemantiek per soort geheim bij elkaar.
/// Waar een geheim bij een externe dienst hoort, is zijn sleutel afgeleid van
/// de genormaliseerde server-URL plus de identiteit erbinnen, zodat meerdere
/// accounts en servers naast elkaar kunnen bestaan zonder elkaar te
/// overschrijven.
///
/// **Fail-closed zonder sleutelbos** (zie [platformCanStoreSecrets]). Deze
/// klasse is de enige plek waar dat hoeft te worden afgedwongen, want ze is de
/// enige weg naar de opslag:
///
///   * schrijven werpt [SecretStoreUnsupported] — nooit stilzwijgend elders
///     neerzetten;
///   * lezen geeft `null`, want er staat werkelijk niets;
///   * wissen doet niets en slaagt, want er valt niets te wissen.
///
/// De interface vraagt [platformCanStoreSecrets] zélf op en zegt het vooraf;
/// deze laag is het vangnet, niet de melding.
class SecretStore {
  SecretStore({FlutterSecureStorage? storage, bool? canStore})
    : _backend =
          storage == null && canStore == null && _developmentStore != null
          ? _developmentStore!
          : foundation.FlutterSecretStore(
              storage:
                  storage ??
                  const FlutterSecureStorage(
                    // OciDeck is deliberately not sandboxed and release artefacts are
                    // signed only after Flutter builds them. The data-protection
                    // keychain requires a provisioning entitlement at build time and
                    // otherwise fails with errSecMissingEntitlement (-34018). The
                    // login keychain still encrypts and access-controls these items.
                    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
                  ),
              canStore: canStore,
            );

  static foundation.MemorySecretStore? _developmentStore;

  /// Keep an unsigned macOS development session away from the login keychain.
  /// Use the native keychain only when explicitly testing its integration.
  static void configureDevelopmentStorage() {
    const useNativeKeychain = bool.fromEnvironment(
      'OCIDECK_USE_NATIVE_KEYCHAIN',
    );
    if (!kReleaseMode &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.macOS &&
        !useNativeKeychain) {
      _developmentStore ??= foundation.MemorySecretStore();
    }
  }

  final foundation.SecretStore _backend;

  /// Of geheimen op dit platform bewaard kunnen worden.
  bool get canStore => _backend.canStore;

  /// Whether this backend discards its values when the process exits.
  bool get isEphemeral => _backend is foundation.MemorySecretStore;

  /// De poort vóór elke schrijfactie.
  void _requireStorage(String label) {
    if (!canStore) throw SecretStoreUnsupported(label);
  }

  /// Keychain-sleutel voor het WebDAV-wachtwoord van [username] op [baseUrl].
  /// Beide worden genormaliseerd zodat een triviale variatie (trailing slash,
  /// hoofdletters in de host) niet stilletjes een tweede entry maakt.
  static String webdavKey(String baseUrl, String username) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'webdav_pw::$normalized::${username.trim()}';
  }

  Future<void> writeWebdavPassword(
    String baseUrl,
    String username,
    String password,
  ) async {
    _requireStorage('writeWebdavPassword');
    try {
      await _backend.write(webdavKey(baseUrl, username), password);
    } catch (e) {
      logError('SecretStore.writeWebdavPassword: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readWebdavPassword(String baseUrl, String username) async {
    if (!canStore) return null;
    try {
      return await _backend.read(webdavKey(baseUrl, username));
    } catch (e) {
      logError('SecretStore.readWebdavPassword: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteWebdavPassword(String baseUrl, String username) async {
    if (!canStore) return;
    try {
      await _backend.delete(webdavKey(baseUrl, username));
    } catch (e) {
      // Wissen mag nooit fataal zijn: log en ga door.
      logWarning('SecretStore.deleteWebdavPassword: keychain delete failed', e);
    }
  }

  /// Keychain-sleutel voor de optionele API-sleutel van een AI-backend, gekeyd
  /// op de genormaliseerde basis-URL zodat verschillende backends naast elkaar
  /// kunnen bestaan.
  static String aiApiKeyKey(String baseUrl) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'ai_api_key::$normalized';
  }

  Future<void> writeAiApiKey(String baseUrl, String apiKey) async {
    _requireStorage('writeAiApiKey');
    try {
      await _backend.write(aiApiKeyKey(baseUrl), apiKey);
    } catch (e) {
      logError('SecretStore.writeAiApiKey: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readAiApiKey(String baseUrl) async {
    if (!canStore) return null;
    try {
      return await _backend.read(aiApiKeyKey(baseUrl));
    } catch (e) {
      logError('SecretStore.readAiApiKey: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteAiApiKey(String baseUrl) async {
    if (!canStore) return;
    try {
      await _backend.delete(aiApiKeyKey(baseUrl));
    } catch (e) {
      logWarning('SecretStore.deleteAiApiKey: keychain delete failed', e);
    }
  }

  /// Keychain-sleutel voor de API-sleutel van een ASR-serverprofiel
  /// (#2524), gekeyd op de genormaliseerde basis-URL — een eigen prefix zodat
  /// een AI-sleutel nooit per ongeluk meereist naar een transcriptieserver.
  static String asrApiKeyKey(String baseUrl) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'asr_api_key::$normalized';
  }

  Future<void> writeAsrApiKey(String baseUrl, String apiKey) async {
    _requireStorage('writeAsrApiKey');
    try {
      await _backend.write(asrApiKeyKey(baseUrl), apiKey);
    } catch (e) {
      logError('SecretStore.writeAsrApiKey: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readAsrApiKey(String baseUrl) async {
    if (!canStore) return null;
    try {
      return await _backend.read(asrApiKeyKey(baseUrl));
    } catch (e) {
      logError('SecretStore.readAsrApiKey: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteAsrApiKey(String baseUrl) async {
    if (!canStore) return;
    try {
      await _backend.delete(asrApiKeyKey(baseUrl));
    } catch (e) {
      logWarning('SecretStore.deleteAsrApiKey: keychain delete failed', e);
    }
  }

  /// Keychain-sleutel voor de secret access key van een S3-bron, gekeyd op het
  /// genormaliseerde endpoint plus de access key id. Twee buckets op hetzelfde
  /// endpoint met dezelfde sleutel delen daardoor één entry, wat klopt: het ís
  /// dezelfde sleutel.
  static String s3SecretKeyKey(String endpoint, String accessKeyId) {
    final normalized = endpoint.trim().replaceAll(RegExp(r'/+$'), '');
    return 's3_secret::$normalized::${accessKeyId.trim()}';
  }

  Future<void> writeS3SecretKey(
    String endpoint,
    String accessKeyId,
    String secretKey,
  ) async {
    _requireStorage('writeS3SecretKey');
    try {
      await _backend.write(s3SecretKeyKey(endpoint, accessKeyId), secretKey);
    } catch (e) {
      logError('SecretStore.writeS3SecretKey: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readS3SecretKey(String endpoint, String accessKeyId) async {
    if (!canStore) return null;
    try {
      return await _backend.read(s3SecretKeyKey(endpoint, accessKeyId));
    } catch (e) {
      logError('SecretStore.readS3SecretKey: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteS3SecretKey(String endpoint, String accessKeyId) async {
    if (!canStore) return;
    try {
      await _backend.delete(s3SecretKeyKey(endpoint, accessKeyId));
    } catch (e) {
      // Wissen mag nooit fataal zijn: log en ga door.
      logWarning('SecretStore.deleteS3SecretKey: keychain delete failed', e);
    }
  }

  /// Keychain-sleutel voor het personal access token van een git-forge, gekeyd
  /// op genormaliseerde basis-URL + eigenaar. Eén token per repo-eigenaar, zodat
  /// een account op twee forges — of twee organisaties op één forge — naast
  /// elkaar kunnen bestaan.
  static String gitTokenKey(String baseUrl, String owner) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'git_pat::$normalized::${owner.trim()}';
  }

  Future<void> writeGitToken(String baseUrl, String owner, String token) async {
    _requireStorage('writeGitToken');
    try {
      await _backend.write(gitTokenKey(baseUrl, owner), token);
    } catch (e) {
      logError('SecretStore.writeGitToken: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readGitToken(String baseUrl, String owner) async {
    if (!canStore) return null;
    try {
      return await _backend.read(gitTokenKey(baseUrl, owner));
    } catch (e) {
      logError('SecretStore.readGitToken: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteGitToken(String baseUrl, String owner) async {
    if (!canStore) return;
    try {
      await _backend.delete(gitTokenKey(baseUrl, owner));
    } catch (e) {
      // Wissen mag nooit fataal zijn: log en ga door.
      logWarning('SecretStore.deleteGitToken: keychain delete failed', e);
    }
  }

  /// Keychain key for an XMPP account password, keyed on the WebSocket endpoint +
  /// bare JID so two accounts/servers never collide (F2, `NATIVE_CALLS.md` §5).
  /// The password authenticates the XMPP stream (SASL); it never touches prefs.
  static String xmppPasswordKey(String serverUrl, String jid) {
    final normalized = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'xmpp_password::$normalized::${jid.trim()}';
  }

  Future<void> writeXmppPassword(
    String serverUrl,
    String jid,
    String password,
  ) async {
    _requireStorage('writeXmppPassword');
    try {
      await _backend.write(xmppPasswordKey(serverUrl, jid), password);
    } catch (e) {
      logError('SecretStore.writeXmppPassword: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readXmppPassword(String serverUrl, String jid) async {
    if (!canStore) return null;
    try {
      return await _backend.read(xmppPasswordKey(serverUrl, jid));
    } catch (e) {
      logError('SecretStore.readXmppPassword: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteXmppPassword(String serverUrl, String jid) async {
    if (!canStore) return;
    try {
      await _backend.delete(xmppPasswordKey(serverUrl, jid));
    } catch (e) {
      logWarning('SecretStore.deleteXmppPassword: keychain delete failed', e);
    }
  }

  /// Keychain key for the collaboration **device key material** (the Ed25519
  /// identity + X25519 agreement seeds), keyed on the homeserver + user id. These
  /// private seeds must never touch the prefs domain (§4.3); losing them only
  /// costs a device its identity, which re-onboarding regenerates.
  static String collabDeviceSeedsKey(String homeserver, String userId) {
    final normalized = homeserver.trim().replaceAll(RegExp(r'/+$'), '');
    return 'collab_devseeds::$normalized::${userId.trim()}';
  }

  Future<void> writeCollabDeviceSeeds(
    String homeserver,
    String userId,
    String seeds,
  ) async {
    _requireStorage('writeCollabDeviceSeeds');
    try {
      await _backend.write(collabDeviceSeedsKey(homeserver, userId), seeds);
    } catch (e) {
      logError('SecretStore.writeCollabDeviceSeeds: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readCollabDeviceSeeds(
    String homeserver,
    String userId,
  ) async {
    if (!canStore) return null;
    try {
      return await _backend.read(collabDeviceSeedsKey(homeserver, userId));
    } catch (e) {
      logError('SecretStore.readCollabDeviceSeeds: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteCollabDeviceSeeds(String homeserver, String userId) async {
    if (!canStore) return;
    try {
      await _backend.delete(collabDeviceSeedsKey(homeserver, userId));
    } catch (e) {
      logWarning(
        'SecretStore.deleteCollabDeviceSeeds: keychain delete failed',
        e,
      );
    }
  }

  /// Keychain key for the collaboration **device trust store**: the peer
  /// identity keys this local account has pinned as verified (trust-on-first-use,
  /// SELF_ENCRYPTED_RELAY §5.3, COLLABORATION Phase 2 Blok A). Keyed on the local
  /// homeserver + user id, so each account keeps its own pins.
  ///
  /// Unlike the device seeds these values are **public** keys, not secrets — but
  /// they are co-located in the keychain so the collaboration layer has one
  /// persistence mechanism rather than two, and so a pin cannot be silently
  /// rewritten from the plain prefs domain.
  static String collabTrustKey(String homeserver, String userId) {
    final normalized = homeserver.trim().replaceAll(RegExp(r'/+$'), '');
    return 'collab_trust::$normalized::${userId.trim()}';
  }

  Future<void> writeCollabTrust(
    String homeserver,
    String userId,
    String trust,
  ) async {
    _requireStorage('writeCollabTrust');
    try {
      await _backend.write(collabTrustKey(homeserver, userId), trust);
    } catch (e) {
      logError('SecretStore.writeCollabTrust: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readCollabTrust(String homeserver, String userId) async {
    if (!canStore) return null;
    try {
      return await _backend.read(collabTrustKey(homeserver, userId));
    } catch (e) {
      logError('SecretStore.readCollabTrust: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteCollabTrust(String homeserver, String userId) async {
    if (!canStore) return;
    try {
      await _backend.delete(collabTrustKey(homeserver, userId));
    } catch (e) {
      logWarning('SecretStore.deleteCollabTrust: keychain delete failed', e);
    }
  }

  /// Keychain key for the organiser's **editorial key** (FORM_INTAKE.md §5.9): the age
  /// identity that opens sealed submissions and the Ed25519 seed that signs bundles, as one
  /// JSON text (`form_keys.dart` reads and writes it). One per installation. Never in the
  /// prefs domain, never on a platform without a keychain: losing it loses every submission
  /// that was sealed only to it, and leaking it opens them all.
  static const String formEditorialKeyKey = 'form_editorial_key';

  Future<void> writeFormEditorialKey(String json) async {
    _requireStorage('writeFormEditorialKey');
    try {
      await _backend.write(formEditorialKeyKey, json);
    } catch (e) {
      logError('SecretStore.writeFormEditorialKey: keychain write failed', e);
      rethrow;
    }
  }

  /// The editorial key's JSON, or `null` if the keychain holds none (or this platform has
  /// no keychain). **A failing keychain throws**, unlike every other read in this class:
  /// those can say "nothing configured" and let a person type a token again, but this key
  /// cannot be typed again, and a read that failed and was taken for "there is none" would be
  /// followed by a *new* key written over the one that could not be read.
  Future<String?> readFormEditorialKey() async {
    if (!canStore) return null;
    try {
      return await _backend.read(formEditorialKeyKey);
    } catch (e) {
      logError('SecretStore.readFormEditorialKey: keychain read failed', e);
      rethrow;
    }
  }

  Future<void> deleteFormEditorialKey() async {
    if (!canStore) return;
    try {
      await _backend.delete(formEditorialKeyKey);
    } catch (e) {
      logWarning(
        'SecretStore.deleteFormEditorialKey: keychain delete failed',
        e,
      );
    }
  }

  /// Keychain-sleutel voor het LibrePlan-wachtwoord van [username] op [baseUrl].
  /// Beide worden genormaliseerd zodat een triviale variatie (trailing slash,
  /// hoofdletters in de host) niet stilletjes een tweede entry maakt. Spiegelt
  /// [webdavKey] — hetzelfde patroon, een andere dienst.
  static String libreplanKey(String baseUrl, String username) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'libreplan_pw::$normalized::${username.trim()}';
  }

  Future<void> writeLibreplanPassword(
    String baseUrl,
    String username,
    String password,
  ) async {
    _requireStorage('writeLibreplanPassword');
    try {
      await _backend.write(libreplanKey(baseUrl, username), password);
    } catch (e) {
      logError('SecretStore.writeLibreplanPassword: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readLibreplanPassword(String baseUrl, String username) async {
    if (!canStore) return null;
    try {
      return await _backend.read(libreplanKey(baseUrl, username));
    } catch (e) {
      logError('SecretStore.readLibreplanPassword: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteLibreplanPassword(String baseUrl, String username) async {
    if (!canStore) return;
    try {
      await _backend.delete(libreplanKey(baseUrl, username));
    } catch (e) {
      // Wissen mag nooit fataal zijn: log en ga door.
      logWarning(
        'SecretStore.deleteLibreplanPassword: keychain delete failed',
        e,
      );
    }
  }

  /// Schrijf het LibrePlan-wachtwoord met een reeds samengestelde sleutel
  /// (uit `libreplanKey(baseUrl, username)`). Gebruikt door de settings-dialoog
  /// die de sleutel één keer berekent en voor lezen/schrijven/wissen hergebruikt.
  Future<void> writeLibreplanPasswordByKey(String key, String password) async {
    _requireStorage('writeLibreplanPasswordByKey');
    try {
      await _backend.write(key, password);
    } catch (e) {
      logError(
        'SecretStore.writeLibreplanPasswordByKey: keychain write failed',
        e,
      );
      rethrow;
    }
  }

  Future<String?> readLibreplanPasswordByKey(String key) async {
    if (!canStore) return null;
    try {
      return await _backend.read(key);
    } catch (e) {
      logError(
        'SecretStore.readLibreplanPasswordByKey: keychain read failed',
        e,
      );
      return null;
    }
  }

  Future<void> deleteLibreplanPasswordByKey(String key) async {
    if (!canStore) return;
    try {
      await _backend.delete(key);
    } catch (e) {
      logWarning(
        'SecretStore.deleteLibreplanPasswordByKey: keychain delete failed',
        e,
      );
    }
  }

  /// Keychain-sleutel voor het OpenKAT (Rocky) API-token van installatie [id].
  /// Gekeyd op de stabiele installatie-id — niet op de URL — zodat een
  /// URL-wijziging bij bewerken niet stilletjes een tweede token-entry maakt
  /// en het oude token achterlaat.
  static String openKatTokenKey(String installationId) =>
      'openkat_token::${installationId.trim()}';

  Future<void> writeOpenKatToken(String installationId, String token) async {
    _requireStorage('writeOpenKatToken');
    try {
      await _backend.write(openKatTokenKey(installationId), token);
    } catch (e) {
      logError('SecretStore.writeOpenKatToken: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readOpenKatToken(String installationId) async {
    if (!canStore) return null;
    try {
      return await _backend.read(openKatTokenKey(installationId));
    } catch (e) {
      logError('SecretStore.readOpenKatToken: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteOpenKatToken(String installationId) async {
    if (!canStore) return;
    try {
      await _backend.delete(openKatTokenKey(installationId));
    } catch (e) {
      logWarning('SecretStore.deleteOpenKatToken: keychain delete failed', e);
    }
  }

  /// Stable key for OciServe's OAuth refresh credential. Access and ID tokens
  /// are intentionally memory-only and never pass through this class.
  static String ociServeRefreshTokenKey(String baseUrl) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'ociserve_refresh::$normalized';
  }

  Future<void> writeOciServeRefreshToken(
    String baseUrl,
    String refreshToken,
  ) async {
    _requireStorage('writeOciServeRefreshToken');
    try {
      await _backend.write(ociServeRefreshTokenKey(baseUrl), refreshToken);
    } catch (e) {
      logError(
        'SecretStore.writeOciServeRefreshToken: keychain write failed',
        e,
      );
      rethrow;
    }
  }

  Future<String?> readOciServeRefreshToken(String baseUrl) async {
    if (!canStore) return null;
    try {
      return await _backend.read(ociServeRefreshTokenKey(baseUrl));
    } catch (e) {
      logError('SecretStore.readOciServeRefreshToken: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteOciServeRefreshToken(String baseUrl) async {
    if (!canStore) return;
    try {
      await _backend.delete(ociServeRefreshTokenKey(baseUrl));
    } catch (e) {
      logWarning(
        'SecretStore.deleteOciServeRefreshToken: keychain delete failed',
        e,
      );
      rethrow;
    }
  }

  static String ociServeOutboxKey(String baseUrl) {
    final normalized = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    return 'ociserve_outbox::$normalized';
  }

  Future<void> writeOciServeOutbox(String baseUrl, String encoded) async {
    _requireStorage('writeOciServeOutbox');
    try {
      await _backend.write(ociServeOutboxKey(baseUrl), encoded);
    } catch (e) {
      logError('SecretStore.writeOciServeOutbox: keychain write failed', e);
      rethrow;
    }
  }

  Future<String?> readOciServeOutbox(String baseUrl) async {
    if (!canStore) return null;
    try {
      return await _backend.read(ociServeOutboxKey(baseUrl));
    } catch (e) {
      logError('SecretStore.readOciServeOutbox: keychain read failed', e);
      return null;
    }
  }

  Future<void> deleteOciServeOutbox(String baseUrl) async {
    if (!canStore) return;
    try {
      await _backend.delete(ociServeOutboxKey(baseUrl));
    } catch (e) {
      logWarning('SecretStore.deleteOciServeOutbox: keychain delete failed', e);
      rethrow;
    }
  }

  /// Keychain-sleutel voor "je eigen gegevens" van de privacycontrole.
  ///
  /// Eén entry, want het gaat over de gebruiker van deze installatie en niet
  /// over een server. Geen wachtwoord, maar wel het enige veld in de
  /// instellingen dat naam, e-mailadres en telefoonnummer van een natuurlijke
  /// persoon bevat — en dat hoort niet in het onversleutelde prefs-domein te
  /// staan in een app die er zelf op controleert.
  static const privacyOwnIdentityKey = 'privacy_own_identity';

  /// Schrijf "je eigen gegevens" weg; leeg wist de entry. `false` bij een
  /// mislukte schrijf, zodat de aanroeper de prefs-migratie kan uitstellen in
  /// plaats van de gegevens kwijt te raken.
  Future<bool> writePrivacyOwnIdentity(String value) async {
    if (!canStore) return false;
    try {
      if (value.trim().isEmpty) {
        await _backend.delete(privacyOwnIdentityKey);
      } else {
        await _backend.write(privacyOwnIdentityKey, value);
      }
      return true;
    } catch (e) {
      logError('SecretStore.writePrivacyOwnIdentity: keychain write failed', e);
      return false;
    }
  }

  Future<String?> readPrivacyOwnIdentity() async {
    if (!canStore) return null;
    try {
      return await _backend.read(privacyOwnIdentityKey);
    } catch (e) {
      logError('SecretStore.readPrivacyOwnIdentity: keychain read failed', e);
      return null;
    }
  }

  Future<void> deletePrivacyOwnIdentity() async {
    if (!canStore) return;
    try {
      await _backend.delete(privacyOwnIdentityKey);
    } catch (e) {
      logWarning(
        'SecretStore.deletePrivacyOwnIdentity: keychain delete failed',
        e,
      );
    }
  }

  /// Wis het geheim dat bij elk van [connections] hoort.
  ///
  /// Voor het terugzetten naar de begintoestand. Bewust gekeyd op de
  /// verbindingen die er op dát moment zijn, en niet op "alles in de sleutelbos
  /// met ons voorvoegsel": een sleutelbos is van de gebruiker, en een lijst
  /// waarvan wij denken dat hij van ons is, is precies de lijst waarmee je per
  /// ongeluk het wachtwoord van iets anders wist.
  ///
  /// Best effort per entry: een sleutelbos die weigert mag het terugzetten niet
  /// laten stranden.
  Future<void> deleteSecretsOf(Iterable<StorageConnection> connections) async {
    for (final connection in connections) {
      switch (connection) {
        case WebdavConnection(:final server):
          await deleteWebdavPassword(server.baseUrl, server.username);
        case S3Connection(:final bucket):
          await deleteS3SecretKey(bucket.endpoint, bucket.accessKeyId);
        case GitConnection(:final repo):
          await deleteGitToken(repo.baseUrl, repo.owner);
        case LocalConnection():
          break; // een map heeft geen geheim
      }
    }
  }

  /// Wis alle sleutelbos-items die deze app ooit zelf heeft aangemaakt.
  ///
  /// Een volledige `clearAll` zou ook sleutels van andere apps of oudere
  /// gebruikersdata in dezelfde sleutelbos kunnen wissen. Daarom gebruiken we
  /// de expliciete OciDeck-sleutelcatalogus en verwijderen we alleen bekende
  /// voorvoegsels en vaste sleutels. Dit is de laatste stap van "alles
  /// terugzetten": ook credentials waarvan de instellingen geen verbinding
  /// meer bevatten (bijvoorbeeld XMPP, formulieren en OciServe) verdwijnen.
  Future<void> deleteAllOciDeckSecrets() async {
    if (!canStore) return;
    try {
      final keys = await _backend.keys();
      const prefixes = <String>{
        'webdav_pw::',
        'ai_api_key::',
        's3_secret::',
        'git_pat::',
        'xmpp_password::',
        'collab_devseeds::',
        'collab_trust::',
        'libreplan_pw::',
        'openkat_token::',
        'ociserve_refresh::',
        'ociserve_outbox::',
      };
      const fixed = <String>{formEditorialKeyKey, privacyOwnIdentityKey};
      for (final key in keys) {
        if (fixed.contains(key) || prefixes.any(key.startsWith)) {
          try {
            await _backend.delete(key);
          } catch (e) {
            logWarning('SecretStore.deleteAllOciDeckSecrets: delete failed', e);
          }
        }
      }
    } catch (e) {
      // Reset blijft best effort, maar maakt de storing zichtbaar zonder de
      // rest van het terugzetten te blokkeren.
      logWarning('SecretStore.deleteAllOciDeckSecrets: key listing failed', e);
    }
  }
}
