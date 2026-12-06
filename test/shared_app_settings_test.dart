import 'dart:async';
import 'dart:convert';

import 'package:app_settings/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/settings.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SharedStore implements SharedSettingsStore {
  _SharedStore(this.value);

  SharedAppSettings value;
  final writes = <SharedAppSettings>[];
  SharedAppSettings? offeredLegacy;

  SharedAppSettings _prefer(
    SharedAppSettings first,
    SharedAppSettings second,
  ) => SharedAppSettings(
    languageCode: first.languageCode ?? second.languageCode,
    appearance: first.appearance ?? second.appearance,
  );

  @override
  Future<SharedAppSettings> load({
    SharedAppSettings legacy = const SharedAppSettings(),
  }) async {
    offeredLegacy = legacy;
    return value = _prefer(value, legacy);
  }

  @override
  Future<SharedAppSettings> save(SharedAppSettings changes) async {
    writes.add(changes);
    return value = _prefer(changes, value);
  }
}

class _DelayedRead extends _SharedStore {
  _DelayedRead() : super(const SharedAppSettings(languageCode: 'de'));

  final started = Completer<void>();
  final firstResult = Completer<SharedAppSettings>();

  @override
  Future<SharedAppSettings> load({
    SharedAppSettings legacy = const SharedAppSettings(),
  }) {
    if (started.isCompleted) return super.load(legacy: legacy);
    started.complete();
    return firstResult.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'een taalkeuze tijdens het opstarten wint van de oude leesactie',
    () async {
      SharedPreferences.setMockInitialValues({'languageCode': 'de'});
      final store = _DelayedRead();
      final notifier = SettingsNotifier(sharedSettings: store);
      addTearDown(notifier.dispose);
      final languages = <String>[];
      notifier.addListener((settings) => languages.add(settings.languageCode));
      await store.started.future;

      await notifier.setLanguageCode('fy');
      store.firstResult.complete(const SharedAppSettings(languageCode: 'de'));
      await notifier.refreshSharedAppSettings();

      expect(languages, isNot(contains('de')));
      expect(notifier.currentState.languageCode, 'fy');
      expect(store.writes.single.languageCode, 'fy');
    },
  );

  test(
    'migreert alleen bestaande keuzes en herleest gedeelde wijzigingen',
    () async {
      SharedPreferences.setMockInitialValues({
        'languageCode': 'fy',
        'selectedAppAppearanceProfileName': 'Basic',
        'exportDirectory': '/voorbeeld',
      });
      final store = _SharedStore(
        const SharedAppSettings(appearance: SharedAppearance.dark),
      );
      final notifier = SettingsNotifier(sharedSettings: store);
      addTearDown(notifier.dispose);
      await notifier.refreshSharedAppSettings();

      expect(store.offeredLegacy?.languageCode, 'fy');
      expect(store.offeredLegacy?.appearance, SharedAppearance.basic);
      expect(notifier.currentState.languageCode, 'fy');
      expect(notifier.currentState.selectedAppAppearanceProfileName, 'Donker');
      expect(notifier.currentState.exportDirectory, '/voorbeeld');
      final local = await SharedPreferences.getInstance();
      expect(local.getString('selectedAppAppearanceProfileName'), 'Basic');

      store.value = const SharedAppSettings(
        languageCode: 'de',
        appearance: SharedAppearance.europa,
      );
      await notifier.refreshSharedAppSettings();
      expect(notifier.currentState.languageCode, 'de');
      expect(notifier.currentState.selectedAppAppearanceProfileName, 'Europa');
      expect(local.getString('languageCode'), 'fy');
      expect(store.writes, isEmpty);
    },
  );

  test(
    'een actief eigen profiel en een geannuleerde taal blijven lokaal',
    () async {
      final custom = AppAppearanceProfile.europa.copyWith(
        name: 'Eigen',
        isBuiltIn: false,
        accentColor: '#FFE000',
        fontFamily: 'Lora',
      );
      final rawProfiles = jsonEncode([custom.toJson()]);
      SharedPreferences.setMockInitialValues({
        'selectedAppAppearanceProfileName': 'Eigen',
        'appAppearanceProfiles': rawProfiles,
      });
      final store = _SharedStore(
        const SharedAppSettings(
          languageCode: 'fy',
          appearance: SharedAppearance.dark,
        ),
      );
      final notifier = SettingsNotifier(sharedSettings: store);
      addTearDown(notifier.dispose);
      await notifier.refreshSharedAppSettings();

      expect(store.offeredLegacy?.languageCode, isNull);
      expect(store.offeredLegacy?.appearance, isNull);
      expect(notifier.currentState.appAppearanceProfile.name, 'Eigen');
      expect(notifier.currentState.appAppearanceProfile.fontFamily, 'Lora');
      final local = await SharedPreferences.getInstance();
      expect(local.getString('appAppearanceProfiles'), rawProfiles);

      notifier.previewLanguageCode('en');
      await notifier.refreshSharedAppSettings();
      expect(notifier.currentState.languageCode, 'en');
      notifier.discardLanguagePreview('fy');
      expect(notifier.currentState.languageCode, 'fy');
      expect(store.writes, isEmpty);
      expect(local.getString('languageCode'), isNull);

      await notifier.setAppAppearanceProfiles(
        AppAppearanceProfile.builtIns,
        selectedName: notifier.sharedAppAppearanceFallback,
        shareSelection: false,
      );
      expect(notifier.currentState.selectedAppAppearanceProfileName, 'Donker');
      expect(store.writes, isEmpty);
      expect(local.getString('selectedAppAppearanceProfileName'), isNull);

      await notifier.setAppAppearanceProfiles([
        ...notifier.currentState.appAppearanceProfiles,
        custom,
      ], selectedName: 'Basic');
      expect(store.writes.single.appearance, SharedAppearance.basic);
      expect(store.writes.single.languageCode, isNull);
      expect(local.getString('selectedAppAppearanceProfileName'), 'Basic');
      expect(
        notifier.currentState.appAppearanceProfiles.any(
          (p) => p.name == 'Eigen',
        ),
        isTrue,
      );
    },
  );
}
