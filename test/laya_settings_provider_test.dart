import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app_settings/app_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/laya_settings.dart';
import 'package:ocideck/state/laya_settings_provider.dart';
import 'package:ocideck/state/shared_ai_profiles.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _key = 'flutter.layaSettings';
const _initial = LayaSettings(
  baseUrl: 'http://127.0.0.1:11435',
  model: 'laya:multilingual',
);
const _replacement = LayaSettings(
  baseUrl: 'http://127.0.0.1:12435',
  model: 'local-review:v2',
);

final class _BlockingStore extends InMemorySharedPreferencesStore {
  _BlockingStore() : super.withData({_key: _initial.encode()});

  final firstWrite = Completer<void>();
  final acknowledgeFirst = Completer<bool>();
  int writes = 0;

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (++writes == 1) {
      firstWrite.complete();
      if (!await acknowledgeFirst.future) return false;
    }
    return super.setValue(valueType, key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'saves the trimmed pair and reloads it apart from chat settings',
    () async {
      const chat = '{"enabled":true,"mode":"local","model":"chat-model"}';
      SharedPreferences.setMockInitialValues({'aiSettings': chat});
      final first = ProviderContainer.test();
      expect(await first.read(layaSettingsProvider.future), isNull);

      await first
          .read(layaSettingsProvider.notifier)
          .save(
            const LayaSettings(
              baseUrl: '  http://127.0.0.1:12435  ',
              model: '  local-review:v2  ',
            ),
          );

      expect(first.read(layaSettingsProvider).requireValue, _replacement);
      final fresh = ProviderContainer.test();
      expect(await fresh.read(layaSettingsProvider.future), _replacement);
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('layaSettings')!), {
        'baseUrl': _replacement.baseUrl,
        'model': _replacement.model,
      });
      expect(prefs.getString('aiSettings'), chat);
    },
  );

  test('keeps a linked Laya profile disabled after restart', () async {
    final directory = await Directory.systemTemp.createTemp('ocideck-laya-');
    addTearDown(() => directory.delete(recursive: true));
    final store = SharedAiProfileStore.file('${directory.path}/settings.json');
    await store.save(
      const SharedAiProfile(
        role: SharedAiRole.decision,
        mode: SharedAiMode.local,
        baseUrl: 'http://127.0.0.1:11435',
        model: 'laya:en',
      ),
      expectedRevision: 0,
    );
    final overrides = [sharedAiProfileStoreProvider.overrideWithValue(store)];
    final first = ProviderContainer.test(overrides: overrides);
    await first
        .read(layaSettingsProvider.notifier)
        .save(
          const LayaSettings(
            baseUrl: 'http://127.0.0.1:11435',
            model: 'laya:en',
            sharedProfile: true,
            enabled: false,
          ),
        );
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('layaSettings')!), {
      'sharedProfile': true,
      'enabled': false,
    });
    final fresh = ProviderContainer.test(
      overrides: [sharedAiProfileStoreProvider.overrideWithValue(store)],
    );
    final settings = await fresh.read(layaSettingsProvider.notifier).current();
    expect(settings?.enabled, isFalse);
    expect(settings?.model, 'laya:en');
    expect(settings?.baseUrl, 'http://127.0.0.1:11435');
  });

  for (final (label, raw) in const <(String, Object)>[
    ('wrong preference type', 22),
    ('malformed JSON', '{'),
    ('wrong JSON type', '["http://127.0.0.1:11435","laya:multilingual"]'),
    ('partial settings', '{"baseUrl":"http://127.0.0.1:11435"}'),
    (
      'external address',
      '{"baseUrl":"https://example.invalid","model":"laya"}',
    ),
    ('empty model', '{"baseUrl":"http://127.0.0.1:11435","model":"  "}'),
  ]) {
    test('ignores a saved preference with $label', () async {
      SharedPreferences.setMockInitialValues({'layaSettings': raw});
      final container = ProviderContainer.test();
      expect(await container.read(layaSettingsProvider.future), isNull);
      expect((await SharedPreferences.getInstance()).get('layaSettings'), raw);
    });
  }

  test('a rejected pair leaves the saved preference intact', () async {
    SharedPreferences.setMockInitialValues({'layaSettings': _initial.encode()});
    final container = ProviderContainer.test();
    final notifier = container.read(layaSettingsProvider.notifier);

    for (final (settings, reason) in const [
      (
        LayaSettings(baseUrl: 'https://example.invalid', model: 'laya'),
        LayaSettingsFailure.invalidAddress,
      ),
      (
        LayaSettings(baseUrl: 'http://127.0.0.1:11435', model: '  '),
        LayaSettingsFailure.invalidModel,
      ),
    ]) {
      await expectLater(
        notifier.save(settings),
        throwsA(
          isA<LayaSettingsException>().having(
            (failure) => failure.failure,
            'failure',
            reason,
          ),
        ),
      );
    }
    expect(await container.read(layaSettingsProvider.future), _initial);
    expect(
      (await SharedPreferences.getInstance()).getString('layaSettings'),
      _initial.encode(),
    );
  });

  for (final throwsError in [false, true]) {
    test(
      'keeps the previous value after a write ${throwsError ? 'error' : 'refusal'}',
      () async {
        final store = _BlockingStore();
        SharedPreferencesStorePlatform.instance = store;
        final container = ProviderContainer.test();
        final notifier = container.read(layaSettingsProvider.notifier);
        final failedSave = expectLater(
          notifier.save(_replacement),
          throwsA(
            isA<LayaSettingsException>().having(
              (failure) => failure.failure,
              'failure',
              LayaSettingsFailure.persistence,
            ),
          ),
        );
        await store.firstWrite.future;
        expect(container.read(layaSettingsProvider).requireValue, _initial);
        if (throwsError) {
          store.acknowledgeFirst.completeError(StateError('write interrupted'));
        } else {
          store.acknowledgeFirst.complete(false);
        }
        await failedSave;

        expect(container.read(layaSettingsProvider).requireValue, _initial);
        final fresh = ProviderContainer.test();
        expect(await fresh.read(layaSettingsProvider.future), _initial);

        await notifier.save(_replacement);
        expect(container.read(layaSettingsProvider).requireValue, _replacement);
        expect(store.writes, 2);
      },
    );
  }

  test('explicit saves finish in the order they were requested', () async {
    final store = _BlockingStore();
    SharedPreferencesStorePlatform.instance = store;
    final container = ProviderContainer.test();
    final notifier = container.read(layaSettingsProvider.notifier);
    final first = notifier.save(_replacement);
    await store.firstWrite.future;
    final second = notifier.save(_initial);
    store.acknowledgeFirst.complete(true);

    await Future.wait([first, second]);
    expect(store.writes, 2);
    expect(container.read(layaSettingsProvider).requireValue, _initial);
    final fresh = ProviderContainer.test();
    expect(await fresh.read(layaSettingsProvider.future), _initial);
  });
}
