import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/l10n/app_localizations.dart';
import 'package:ocideck/services/recovery_service.dart';
import 'package:ocideck/services/transcription/zendkat_handoff.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/state/transcription_provider.dart';
import 'package:ocideck/widgets/dialogs/transcribe_file_dialog.dart';
import 'package:ocideck/widgets/shell/zendkat_handoff_action.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pump_until.dart';

class _SupportPath extends PathProviderPlatform {
  _SupportPath(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}

Future<({BuildContext context, WidgetRef ref})> _showHost(
  WidgetTester tester,
  Directory support,
) async {
  late BuildContext hostContext;
  late WidgetRef hostRef;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        recoveryServiceProvider.overrideWithValue(
          RecoveryService(baseDir: support),
        ),
        transcriptionEngineProvider.overrideWithValue(null),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) {
              hostContext = context;
              hostRef = ref;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (context: hostContext, ref: hostRef);
}

void main() {
  late Directory sandbox, support, sender;
  late File manifest;

  setUp(() async {
    AppLocalizations.setActiveLanguageCode('nl');
    SharedPreferences.setMockInitialValues({});
    sandbox = await Directory.systemTemp.createTemp('ocideck-handoff-action-');
    support = await Directory(p.join(sandbox.path, 'support')).create();
    sender = await Directory(p.join(sandbox.path, 'sender')).create();
    manifest = File(p.join(sender.path, 'opname$zendkatHandoffSuffix'));
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _SupportPath(support.path);
    addTearDown(() => PathProviderPlatform.instance = previous);
  });

  tearDown(() => sandbox.delete(recursive: true));

  testWidgets(
    'Zendkat opent eenmaal de transcriptiedialoog en heropent een bestaand document',
    (tester) async {
      await tester.runAsync(() async {
        final wav = await File(
          'integration_test/fixtures/audio_formats/wav-pcm16.wav',
        ).copy(p.join(sender.path, 'opname.wav'));
        await manifest.writeAsString(
          jsonEncode({
            'schemaVersion': 1,
            'transferId': '39e10265-f389-46ea-ae6f-b4cf489e87a5',
            'audio': 'opname.wav',
            'audioSha256': (await sha256.bind(wav.openRead()).first).toString(),
          }),
        );
      });
      final host = await _showHost(tester, support);
      bool? first;
      await tester.runAsync(() async {
        unawaited(
          openHandoffOrMedia(host.context, host.ref, manifest.path).then<void>((
            handled,
          ) {
            first = handled;
          }),
        );
      });
      final dialog = find.byType(TranscribeFileDialog);
      await pumpUntil(
        tester,
        () => dialog.evaluate().isNotEmpty,
        reason: 'Zendkat opent de bestaande transcriptiedialoog',
      );
      expect(dialog, findsOneWidget);
      expect(
        tester.widget<TranscribeFileDialog>(dialog).displayName,
        'Zendkat.wav',
      );
      expect(
        await tester.runAsync(
          () => openHandoffOrMedia(host.context, host.ref, manifest.path),
        ),
        isTrue,
      );
      await tester.pump();
      expect(dialog, findsOneWidget);
      expect(first, isNull);
      Navigator.of(host.context).pop();
      await pumpUntil(
        tester,
        () => first != null,
        reason: 'Annuleren rondt de openactie af',
      );
      expect(first, isTrue);
      expect(dialog, findsNothing);

      final transfer = await tester.runAsync(() async {
        final inbox = ZendkatInbox(supportDirectory: () async => support.path);
        final accepted = await inbox.receive(manifest.path);
        await accepted.saveTranscript(
          '# Bestaand gesprek\n\nHandmatige wijziging',
          keepAudio: false,
        );
        return accepted;
      });
      expect(
        await tester.runAsync(
          () => openHandoffOrMedia(host.context, host.ref, manifest.path),
        ),
        isTrue,
      );
      await tester.pumpAndSettle();
      final document = host.ref
          .read(tabsProvider)
          .current
          ?.documentNotifier
          ?.currentState;
      expect(document?.filePath, transfer!.documentPath);
      expect(document?.document?.source, contains('Handmatige wijziging'));
      expect(dialog, findsNothing);
    },
  );

  testWidgets(
    'een ongeldig Zendkat-manifest toont een melding en laat gewone Markdown door',
    (tester) async {
      final ordinary = File(p.join(sender.path, 'document.md'));
      await tester.runAsync(() async {
        await manifest.writeAsString('{ongeldig');
        await ordinary.writeAsString('# Gewoon document');
      });
      final host = await _showHost(tester, support);
      expect(
        await tester.runAsync(
          () => openHandoffOrMedia(host.context, host.ref, ordinary.path),
        ),
        isFalse,
      );
      await tester.pumpAndSettle();
      expect(find.text('Kon dit bestand niet openen.'), findsNothing);
      expect(
        await tester.runAsync(
          () => openHandoffOrMedia(host.context, host.ref, manifest.path),
        ),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(find.text('Kon dit bestand niet openen.'), findsOneWidget);
      expect(find.byType(TranscribeFileDialog), findsNothing);
      expect(host.ref.read(tabsProvider).current?.documentNotifier, isNull);
      expect(
        await tester.runAsync(
          () => File(p.join(sender.path, 'receipt.json')).exists(),
        ),
        isFalse,
      );
    },
  );
}
