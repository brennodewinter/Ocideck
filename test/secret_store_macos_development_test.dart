import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/secret_store.dart';

const _developmentKeychain = bool.fromEnvironment(
  'OCIDECK_DEVELOPMENT_KEYCHAIN',
);
const _developmentService = 'com.dewinter.ocideck.development';
const _productionService = AppleOptions.defaultAccountName;
const _key = SecretStore.privacyOwnIdentityKey;
const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

typedef _StorageCall = ({
  String method,
  String? service,
  String? usesDataProtectionKeychain,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<(String?, String), String> keychain;
  late List<_StorageCall> calls;

  setUp(() {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    keychain = {(_productionService, _key): 'bewaarde identiteit'};
    calls = [];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      final options = arguments['options'] as Map<Object?, Object?>;
      final service = options['accountName'] as String?;
      final slot = (service, arguments['key'] as String);
      calls.add((
        method: call.method,
        service: service,
        usesDataProtectionKeychain:
            options['usesDataProtectionKeychain'] as String?,
      ));
      switch (call.method) {
        case 'read':
          return keychain[slot];
        case 'write':
          keychain[slot] = arguments['value'] as String;
          return null;
        case 'delete':
          keychain.remove(slot);
          return null;
        default:
          throw UnsupportedError(call.method);
      }
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(_channel, null);
      debugDefaultTargetPlatformOverride = previousPlatform;
    });
  });

  test(
    'macOS-ontwikkelbuild deelt geheimen alleen binnen dezelfde opslag',
    () async {
      final first = SecretStore();
      final second = SecretStore();

      expect(await first.readPrivacyOwnIdentity(), isNull);
      expect(await first.writePrivacyOwnIdentity('testidentiteit'), isTrue);
      expect(await second.readPrivacyOwnIdentity(), 'testidentiteit');
      await second.deletePrivacyOwnIdentity();
      expect(await first.readPrivacyOwnIdentity(), isNull);
      expect(keychain, {(_productionService, _key): 'bewaarde identiteit'});

      if (_developmentKeychain) {
        expect(calls.map((call) => call.method), [
          'read',
          'write',
          'read',
          'delete',
          'read',
        ]);
        expect(calls.map((call) => call.service).toSet(), {
          _developmentService,
        });
        expect(calls.map((call) => call.usesDataProtectionKeychain).toSet(), {
          'false',
        });
      } else {
        expect(calls, isEmpty);
      }
    },
  );

  test(
    'expliciet gekozen opslag behoudt haar eigen sleutelbosopties',
    () async {
      const service = 'ocideck.test.explicit';
      final store = SecretStore(
        storage: const FlutterSecureStorage(
          mOptions: MacOsOptions(accountName: service),
        ),
      );

      expect(
        await store.writePrivacyOwnIdentity('expliciete identiteit'),
        isTrue,
      );
      expect(await store.readPrivacyOwnIdentity(), 'expliciete identiteit');
      expect(calls.map((call) => call.service), [service, service]);
      expect(keychain[(service, _key)], 'expliciete identiteit');
      expect(keychain[(_productionService, _key)], 'bewaarde identiteit');
    },
  );

  test('expliciet uitgeschakelde opslag blijft gesloten', () async {
    final store = SecretStore(canStore: false);

    expect(store.canStore, isFalse);
    expect(await store.writePrivacyOwnIdentity('testidentiteit'), isFalse);
    expect(await store.readPrivacyOwnIdentity(), isNull);
    expect(calls, isEmpty);
  });

  test('Linux blijft de gewone platformopslag gebruiken', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    keychain[(null, _key)] = 'Linux-identiteit';

    expect(await SecretStore().readPrivacyOwnIdentity(), 'Linux-identiteit');
    expect(calls.single.service, isNull);
  });
}
