import 'dart:async';
import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/app.dart';
import 'package:ocideck/services/recovery_service.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/settings_provider.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/widgets/document_editor_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

class _DelayedRecentOpen extends TabsNotifier {
  _DelayedRecentOpen(Ref ref)
    : super(
        ref,
        ref.read(markdownServiceProvider),
        ref.read(fileServiceProvider),
        ref.read(settingsProvider.notifier),
        ref.read(recoveryServiceProvider),
      );

  final started = Completer<void>();
  final resume = Completer<void>();

  @override
  Future<OpenResult> openFileByPath(String path, {int? selectIndex}) async {
    final result = await super.openFileByPath(path, selectIndex: selectIndex);
    started.complete();
    await resume.future;
    return result;
  }
}

void main() {
  testWidgets('a recent file can replace the welcome screen while opening', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync();
    addTearDown(() => directory.deleteSync(recursive: true));
    final file = File('${directory.path}/recent-document.md')
      ..writeAsStringSync('# Recent document\n\nMarkdown body.\n');
    SharedPreferences.setMockInitialValues({
      'app_consent_accepted': true,
      'recentFiles': [file.path],
    });
    late final _DelayedRecentOpen tabs;
    await tester.binding.setSurfaceSize(const Size(1600, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tabsProvider.overrideWith((ref) => tabs = _DelayedRecentOpen(ref)),
        ],
        child: const OciDeckApp(),
      ),
    );
    final recent = find.text('recent-document');
    await pumpUntil(tester, () => recent.evaluate().isNotEmpty);
    await tester.runAsync(() => tester.tap(recent));
    await pumpUntil(
      tester,
      () =>
          tabs.started.isCompleted &&
          find.byType(DocumentEditorScreen).evaluate().isNotEmpty,
    );
    await tester.runAsync(() async {
      tabs.resume.complete();
      await tabs.resume.future;
    });
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(DocumentEditorScreen), findsOneWidget);
  });
}
