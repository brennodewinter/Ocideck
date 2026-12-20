import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ocideck/services/file/ociserve_assets.dart';
import 'package:ocideck/services/file_service.dart';

void main() {
  const org = '12345678-90ab-cdef-0123-456789abcdef';
  const file = 'abcdefab-cdef-0123-4567-89abcdef0123';
  const dir = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
  const image = 'bbbbbbbb-cccc-dddd-eeee-ffffffffffff';
  const base = 'https://test.example/api/v1/organizations/$org/files';
  const url = '$base/$file/content';
  final page = Uri.parse('https://test.example/ocideck/');
  tearDown(OciServeAssetIndex.clear);

  test(
    'account koppelt geneste bijlagen opnieuw en wist de index bij intrekking',
    () async {
      final source = OciServeFileSource.from(page, url)!;
      var revoked = false;
      final client = MockClient((r) async {
        expect(r.followRedirects, isFalse);
        expect(r.url.origin, page.origin);
        if (revoked) return http.Response('', 403);
        final body = switch (r.url.toString()) {
          '$base/$file' => {'id': file, 'kind': 'file', 'parent_id': 'root'},
          '$base?folder_id=root' => {
            'folder': {'id': 'root', 'kind': 'directory'},
            'items': [
              {'id': file, 'kind': 'file', 'name': 'a.md'},
              {'id': dir, 'kind': 'directory', 'name': 'Bij lagen'},
            ],
          },
          '$base?folder_id=$dir' => {
            'folder': {'id': dir, 'kind': 'directory'},
            'items': [
              {'id': image, 'kind': 'file', 'name': 'café.png'},
            ],
          },
          _ => fail('Onverwacht pad'),
        };
        return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
      });
      for (final denied in [false, false, true]) {
        revoked = denied;
        await source.indexRelativeAssets(client: client);
        expect(
          OciServeAssetIndex.lookup(url, 'Bij%20lagen/caf%C3%A9.png'),
          denied ? null : '$base/$image/content',
        );
        expect(OciServeAssetIndex.lookup(url, '../café.png'), isNull);
      }
    },
  );

  test(
    'verkeerd bestand, omleiding of ontbrekende ouder geeft geen lijst',
    () async {
      for (final response in [
        http.Response('{"id":"$dir","kind":"file","parent_id":"root"}', 200),
        http.Response('{}', 200),
        http.Response('', 302, headers: {'location': 'https://example.net/'}),
      ]) {
        await OciServeFileSource.from(page, url)!.indexRelativeAssets(
          client: MockClient((r) async {
            expect(r.url.toString(), '$base/$file');
            return response;
          }),
        );
        expect(OciServeAssetIndex.lookup(url, 'a.png'), isNull);
      }
    },
  );
}
