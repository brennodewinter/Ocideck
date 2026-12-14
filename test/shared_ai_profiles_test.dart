import 'dart:io';

import 'package:app_settings/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/models/ai_settings.dart';
import 'package:ocideck/models/laya_settings.dart';
import 'package:ocideck/state/shared_ai_profiles.dart';

void main() {
  test(
    'linked chat preferences read the latest model without mirroring it',
    () async {
      final directory = Directory.systemTemp.createTempSync('ocideck-ai-');
      addTearDown(() => directory.deleteSync(recursive: true));
      final store = SharedAiProfileStore.file(
        '${directory.path}/settings.json',
      );
      const remote = SharedAiProfile(
        role: SharedAiRole.chat,
        mode: SharedAiMode.local,
        baseUrl: 'http://127.0.0.1:11434/v1',
        model: 'first',
      );
      final published = await store.save(remote, expectedRevision: 0);
      final local = AiSettings(
        enabled: true,
        sharedProfile: true,
        sharedDestinationId: published.destinationId,
      );
      expect(local.toJson(), isNot(contains('baseUrl')));
      expect(local.toJson(), isNot(contains('model')));
      expect((await effectiveChatSettings(local, () => store)).model, 'first');

      await store.save(
        const SharedAiProfile(
          role: SharedAiRole.chat,
          mode: SharedAiMode.local,
          baseUrl: 'http://127.0.0.1:11434/v1',
          model: 'second',
        ),
        expectedRevision: published.revision,
      );
      expect((await effectiveChatSettings(local, () => store)).model, 'second');

      const decision = LayaSettings(
        baseUrl: 'http://127.0.0.1:11435',
        model: 'laya:en',
        sharedProfile: true,
      );
      expect(decision.encode(), '{"sharedProfile":true}');
      expect(LayaSettings.tryDecode(decision.encode())?.sharedProfile, isTrue);
    },
  );

  test('a different shared external destination needs app approval', () async {
    final directory = Directory.systemTemp.createTempSync('ocideck-ai-');
    addTearDown(() => directory.deleteSync(recursive: true));
    final store = SharedAiProfileStore.file('${directory.path}/settings.json');
    await store.save(
      const SharedAiProfile(
        role: SharedAiRole.chat,
        mode: SharedAiMode.cloud,
        baseUrl: 'https://other.example.org/v1',
      ),
      expectedRevision: 0,
    );
    const local = AiSettings(
      enabled: true,
      sharedProfile: true,
      sharedDestinationId: 'earlier-approval',
      cloudConfirmed: true,
    );
    expect((await effectiveChatSettings(local, () => store)).enabled, false);
  });
}
