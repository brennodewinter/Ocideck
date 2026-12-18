import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ocideck/services/file/ociserve_outcome.dart';
import 'package:ocideck/services/file_service.dart';
import 'package:ocideck/services/import/document_import_service.dart';
import 'package:ocideck/services/transcription/media_sniff.dart';
import 'package:ocideck/widgets/shell/dropped_files.dart';
import 'package:ocideck/widgets/shell/presentation_import_action.dart';

void main() {
  const host = 'https://files.test:4040';
  const id = '12345678-90ab-cdef-0123-456789abcdef';
  const shared = '$host/files/shared/$id/nodes/$id/content';
  const account = '$host/api/v1/organizations/$id/files/$id/content';
  final page = Uri.parse('$host/ocideck/');
  final initial = '"${'a' * 64}"';
  final updated = '"${'b' * 64}"';
  final edits = Uint8List.fromList(utf8.encode('# Getij'));
  for (final url in [shared, account]) {
    test(
      'Opslaan gebruikt de juiste sessie en actuele versie voor $url',
      () async {
        final source = OciServeFileSource.from(page, url)!;
        var puts = 0;
        final client = MockClient((req) async {
          expect(req.followRedirects, isFalse);
          if (req.url.path == '/api/v1/auth/web/me') {
            expect(url, account);
            expect(req.headers['X-OciServe-Client'], 'files');
            return http.Response('{"csrf_token":"test-session"}', 200);
          }
          expect(req.url.toString(), url);
          if (req.method == 'GET') {
            return http.Response(
              '# Zee',
              200,
              headers: {
                'content-disposition': 'attachment; filename=test.md',
                'x-ociserve-can-write': 'true',
                'etag': initial,
              },
            );
          }
          expect(req.method, 'PUT');
          expect(
            req.headers['X-CSRF-Token'],
            url == account ? 'test-session' : null,
          );
          expect(req.headers['If-Match'], puts == 0 ? initial : updated);
          expect(req.bodyBytes, edits);
          puts++;
          if (puts == 1) {
            return http.Response('', 204, headers: {'etag': updated});
          }
          return http.Response('', puts == 2 ? 412 : 403);
        });
        expect(await source.save(edits, client: client), 403);
        await source.read(client: client);
        expect(source.canWrite, isTrue);
        expect(source.name, 'test.md');
        expect(await source.save(edits, client: client), 204);
        expect(await source.save(edits, client: client), 412);
        expect(await source.save(edits, client: client), 403);
        expect(source.canWrite, isFalse);
        expect(await source.save(edits, client: client), 403);
        expect(puts, 3);
      },
    );
  }

  test(
    'een oudere server zonder expliciet schrijfrecht blijft alleen-lezen',
    () async {
      final source = OciServeFileSource.from(page, account)!;
      var puts = 0;
      final client = MockClient((req) async {
        if (req.method == 'PUT') puts++;
        if (req.url.path.endsWith('/me')) {
          return http.Response('{"csrf_token":"test-session"}', 200);
        }
        return http.Response(
          '# Zee',
          200,
          headers: {
            'content-disposition': 'attachment; filename=test.md',
            'etag': initial,
          },
        );
      });
      expect(await source.read(client: client), isNotNull);
      expect(source.canWrite, isFalse);
      expect(await source.save(edits, client: client), 403);
      expect(puts, 0);
    },
  );

  test(
    'Zonder expliciet schrijfrecht, versie en zo nodig CSRF volgt geen PUT',
    () async {
      for (final headers in [
        <String, String>{},
        {'etag': initial, 'x-ociserve-can-write': 'false'},
        {'etag': '*', 'x-ociserve-can-write': 'true'},
        {'etag': initial, 'x-ociserve-can-write': 'true'},
      ]) {
        final source = OciServeFileSource.from(page, account)!;
        final client = MockClient((req) async {
          expect(req.method, 'GET');
          if (req.url.path.endsWith('/me')) return http.Response('{}', 200);
          return http.Response(
            '# Zee',
            200,
            headers: {
              'content-disposition': 'attachment; filename=test.md',
              ...headers,
            },
          );
        });
        expect(await source.read(client: client), isNotNull);
        expect(source.canWrite, isFalse);
        expect(await source.save(edits, client: client), 403);
      }
    },
  );

  test('OciServe kan alleen eigen bestandsroutes zonder geheimen openen', () {
    for (final url in [shared, account]) {
      expect(OciServeFileSource.from(page, url)?.uri, Uri.parse(url));
      for (final other in [
        '$url?token=x',
        '$url#x',
        '$url/other',
        '$url/../content',
        url.replaceFirst('files.test', 'files.test.evil'),
        url.replaceFirst('4040', '4041'),
        url.replaceFirst('files.test', 'guest@files.test'),
        url.replaceFirst(id, 'test'),
        url.replaceFirst(id, '%2f$id'),
      ]) {
        expect(OciServeFileSource.from(page, other), isNull, reason: other);
      }
      expect(OciServeFileSource.from(page.resolve('/'), url), isNull);
      expect(
        OciServeFileSource.from(
          page.replace(scheme: 'http'),
          url.replaceFirst('https:', 'http:'),
        ),
        isNull,
      );
    }
  });

  final source = OciServeFileSource.from(page, shared)!;
  test('de naam komt uit de attachment en de bytes blijven intact', () async {
    for (final entry in {
      'filename=DEMO.DOCX': 'DEMO.DOCX',
      'filename="Werk #2; kopie.csv"': 'Werk #2; kopie.csv',
      r'filename="A \"B\".pdf"': 'A "B".pdf',
      "filename*=utf-8''Caf%C3%A9%20+%20kopie.ods": 'Café + kopie.ods',
    }.entries) {
      final requests = <http.Request>[];
      final client = MockClient((req) async {
        requests.add(req);
        // MockClient neemt de headers letterlijk over. De echte http.Client
        // levert alle sleutels in kleine letters.
        return http.Response.bytes(
          [0, 1, 200, 255],
          200,
          headers: {'content-disposition': 'attachment; ${entry.key}'},
        );
      });
      final file = await source.read(client: client);
      expect(requests.single.url, Uri.parse(shared));
      expect(requests.single.followRedirects, isFalse);
      expect(file?.name, entry.value);
      expect(file?.bytes, [0, 1, 200, 255]);
    }
  });

  test(
    'geen omleiding of proxy na fout, verlopen sessie of onveilige naam',
    () async {
      for (final status in [200, 302, 401, 403, 404, 500]) {
        for (final disposition
            in status == 200
                ? [
                    '',
                    'inline; filename=demo.pdf',
                    'attachment; filename=../demo.pdf',
                    'attachment; filename=x; filename=y',
                    "attachment; filename*=utf-8''%2Fetc%2Ffoo.txt",
                    "attachment; filename*=utf-8''%00demo.csv",
                    "attachment; filename*=utf-8''%zz",
                  ]
                : ['attachment; filename=demo.pdf']) {
          var count = 0;
          final client = MockClient((req) async {
            count++;
            return http.Response(
              'content',
              status,
              headers: {'content-disposition': disposition},
            );
          });
          expect(
            await source.read(client: client),
            isNull,
            reason: disposition,
          );
          expect(count, 1);
        }
      }
    },
  );

  test('het webmanifest volgt de ondersteunde lezers en importeurs', () {
    final manifest =
        jsonDecode(File('web/ociserve-formats.json').readAsStringSync())
            as Map<String, dynamic>;
    expect(manifest['version'], 1);
    // De webversie valideert rasterbeelden via imageMimeFromBytes. TIFF en
    // HEIC staan in de platformkiezer maar hebben daar geen handtekening.
    final images = droppedImageExtensions.difference({
      '.heic',
      '.tiff',
      '.tif',
    });
    expect(
      manifest['extensions'],
      unorderedEquals([
        'md',
        'markdown',
        'txt',
        'pdf',
        'ocideck',
        documentPackageExtension,
        'zip',
        ...images.map((ext) => ext.substring(1)),
        ...documentImportExtensions,
        ...presentationImportExtensions,
        ...mediaFileExtensions,
      ]),
    );
    for (final ext in (manifest['extensions'] as List).cast<String>()) {
      if (!{'markdown', 'txt', 'pdf'}.contains(ext)) {
        expect(
          droppedKind('Voorbeeld.${ext.toUpperCase()}'),
          isNotNull,
          reason: ext,
        );
      }
    }
  });

  test('een verloren antwoord wordt niet stil opnieuw verzonden', () async {
    final source = OciServeFileSource.from(page, account)!;
    var puts = 0;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/me')) {
        return http.Response(
          '{"csrf_token":"test-session","subject":"user-a","issuer":"https://idp.example"}',
          200,
        );
      }
      if (req.method == 'GET' && req.url.toString() == account) {
        return http.Response(
          '# Zee',
          200,
          headers: {
            'content-disposition': 'attachment; filename=test.md',
            'x-ociserve-can-write': 'true',
            'etag': initial,
          },
        );
      }
      if (req.method == 'PUT') {
        puts++;
        if (puts == 1) throw Exception('verbinding weg');
        return http.Response('', 204, headers: {'etag': updated});
      }
      return http.Response('{}', 404);
    });
    await source.read(client: client);
    expect(await source.save(edits, client: client), 0);
    expect(source.saveUnconfirmed, isTrue);
    expect(await source.save(edits, client: client), 0);
    expect(puts, 1);
    expect(await source.reconcile(client: client), OciServeReconcile.unchanged);
    expect(await source.save(edits, client: client, confirmRetry: true), 204);
    expect(source.saveUnconfirmed, isFalse);
    expect(puts, 2);
  });

  test('een ander account houdt geen schrijfrecht op het open tabblad', () async {
    final source = OciServeFileSource.from(page, account)!;
    var subject = 'user-a';
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/me')) {
        return http.Response(
          '{"csrf_token":"test-session","subject":"$subject","issuer":"https://idp.example"}',
          200,
        );
      }
      return http.Response(
        '# Zee',
        200,
        headers: {
          'content-disposition': 'attachment; filename=test.md',
          'x-ociserve-can-write': 'true',
          'etag': initial,
        },
      );
    });
    await source.read(client: client);
    expect(source.canWrite, isTrue);
    subject = 'user-b';
    await source.read(client: client);
    expect(source.canWrite, isFalse);
    expect(await source.save(edits, client: client), 403);
  });

  test(
    'een verlopen sessie schrijft pas opnieuw na een bevestigde identiteit',
    () async {
      final source = OciServeFileSource.from(page, account)!;
      var puts = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/me')) {
          return http.Response(
            '{"csrf_token":"test-session","subject":"user-a","issuer":"https://idp.example"}',
            200,
          );
        }
        if (req.method == 'PUT') {
          puts++;
          if (puts == 1) return http.Response('', 401);
          return http.Response('', 204, headers: {'etag': updated});
        }
        return http.Response(
          '# Zee',
          200,
          headers: {
            'content-disposition': 'attachment; filename=test.md',
            'x-ociserve-can-write': 'true',
            'etag': puts == 0 ? initial : updated,
          },
        );
      });
      await source.read(client: client);
      expect(await source.save(edits, client: client), 401);
      expect(source.canWrite, isTrue);
      expect(await source.save(edits, client: client), 401);
      expect(puts, 1);
      final snap = await source.inspect(client: client);
      expect(await source.identityMatches(snap, client: client), isTrue);
      expect(source.adoptSnapshot(snap, identityConfirmed: true), isTrue);
      expect(await source.save(edits, client: client, confirmRetry: true), 204);
      expect(puts, 2);
    },
  );
}
