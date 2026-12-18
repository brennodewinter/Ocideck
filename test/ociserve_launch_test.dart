import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocideck/app.dart';
import 'package:ocideck/platform/launch_files.dart';
import 'package:ocideck/state/consent_provider.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/widgets/app_shell.dart';
import 'package:ocideck/widgets/dialogs/consent_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pump_until.dart';

void main() {
  const id = '12345678-90ab-cdef-0123-456789abcdef';
  const file = 'https://files.test/files/shared/$id/nodes/$id/content';
  final page = Uri.https('files.test', '/ocideck/', {'deck': file});

  test('een bestandslink is eenmalig en alleen voor het eigen tabblad', () {
    expect(PendingWebDeck.capture(null), isNull);
    expect(PendingWebDeck.capture(withoutDeckParam(page)), isNull);
    final first = PendingWebDeck.capture(page)!;
    final second = PendingWebDeck.capture(page)!;
    expect(first.take(), page);
    expect(first.pending, isFalse);
    expect(first.take(), isNull);
    expect(second.take(), page);
  });

  for (final accepted in [false, true]) {
    testWidgets(
      'open de vastgelegde koppeling één keer, vooraf akkoord: $accepted',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'app_consent_accepted': accepted,
          'languageCode': 'nl',
        });
        await tester.binding.setSurfaceSize(const Size(1300, 980));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final container = ProviderContainer();
        addTearDown(container.dispose);
        final launch = PendingWebDeck.capture(page)!;
        final requests = <Uri>[];
        final client = MockClient((req) async {
          requests.add(req.url);
          return http.Response.bytes(
            utf8.encode('# Zicht op zee'),
            200,
            headers: {'content-disposition': 'attachment; filename=kust.md'},
          );
        });
        await http.runWithClient(() async {
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: OciDeckApp(webDeck: launch),
            ),
          );
          if (!accepted) {
            await tester.pumpAndSettle();
            expect(find.byType(ConsentDialog), findsOneWidget);
            expect(launch.pending, isTrue);
            expect(requests, isEmpty);
            await tester.tap(find.byType(Checkbox));
            await tester.pumpAndSettle();
            expect(requests, isEmpty);
            await tester.tap(
              find.widgetWithText(ElevatedButton, 'Akkoord gaan'),
            );
          }
          await pumpUntil(
            tester,
            () =>
                container.read(tabsProvider).current?.documentNotifier != null,
            reason: 'Het gekozen bestand is na het akkoord niet geopend.',
          );
          expect(find.byType(AppShell), findsOneWidget);
          expect(launch.pending, isFalse);
          // De inhoud één keer, daarna de listing van dezelfde deling voor
          // relatieve bijlagen. Dat is geen tweede keer het document.
          expect(requests, [
            Uri.parse(file),
            Uri.parse('https://files.test/files/shared/$id'),
          ]);
          expect(
            container.read(tabsProvider).current?.documentNotifier,
            isNotNull,
          );
          await container.read(consentProvider.notifier).revokeConsent();
          await tester.pumpAndSettle();
          await container.read(consentProvider.notifier).acceptConsent();
          await tester.pump();
          await tester.pump();
          expect(requests, hasLength(2));
          await tester.pumpWidget(const SizedBox.shrink());
        }, () => client);
      },
    );
  }
}
