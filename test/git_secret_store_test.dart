import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/secret_store.dart';

void main() {
  test(
    'macOS development storage never reads or writes the login keychain',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      const server = 'https://git.example.org';
      const owner = 'librekat';
      const nativeStorage = FlutterSecureStorage();
      final key = SecretStore.gitTokenKey(server, owner);
      FlutterSecureStorage.setMockInitialValues({key: 'native-token'});

      SecretStore.configureDevelopmentStorage();
      expect(SecretStore().isEphemeral, isTrue);
      expect(SecretStore(storage: nativeStorage).isEphemeral, isFalse);
      expect(await SecretStore().readGitToken(server, owner), isNull);
      await SecretStore().writeGitToken(server, owner, 'development-token');
      expect(
        await SecretStore().readGitToken(server, owner),
        'development-token',
      );
      expect(await nativeStorage.read(key: key), 'native-token');
      await SecretStore().deleteGitToken(server, owner);
      expect(await SecretStore().readGitToken(server, owner), isNull);
      expect(await nativeStorage.read(key: key), 'native-token');
    },
    skip: const bool.fromEnvironment('OCIDECK_USE_NATIVE_KEYCHAIN'),
  );

  group('SecretStore.gitTokenKey', () {
    test('normalises trailing slashes so one repo owner is one entry', () {
      expect(
        SecretStore.gitTokenKey('https://git.example.org/', 'librekat'),
        SecretStore.gitTokenKey('https://git.example.org', 'librekat'),
      );
    });

    test('normalises surrounding whitespace', () {
      expect(
        SecretStore.gitTokenKey('  https://git.example.org  ', ' librekat '),
        SecretStore.gitTokenKey('https://git.example.org', 'librekat'),
      );
    });

    test('a different owner or forge yields a different key', () {
      final a = SecretStore.gitTokenKey('https://git.example.org', 'librekat');
      final b = SecretStore.gitTokenKey('https://git.example.org', 'someone');
      final c = SecretStore.gitTokenKey('https://github.com', 'librekat');
      expect(a, isNot(b));
      expect(a, isNot(c));
    });

    test('does not collide with the webdav or ai key namespaces', () {
      // Same server, same name: the namespaces must still keep them apart, or
      // configuring WebDAV would clobber a git token on the same host.
      expect(
        SecretStore.gitTokenKey('https://x.example', 'alice'),
        isNot(SecretStore.webdavKey('https://x.example', 'alice')),
      );
      expect(
        SecretStore.gitTokenKey('https://x.example', 'alice'),
        isNot(SecretStore.aiApiKeyKey('https://x.example')),
      );
    });
  });
}
