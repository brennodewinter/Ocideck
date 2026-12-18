import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/file/ociserve_assets.dart';
import 'package:ocideck/services/file/ociserve_outcome.dart';

const _share = '12345678-90ab-cdef-0123-456789abcdef';
const _file = 'abcdefab-cdef-0123-4567-89abcdef0123';
const _dir = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee';
const _image = 'bbbbbbbb-cccc-dddd-eeee-ffffffffffff';

void main() {
  test('een verloren antwoord wordt alleen bevestigd bij gelijke bytes', () {
    expect(
      reconcileDecision(
        pending: true,
        status: 200,
        bytesMatch: true,
        etagMatchesSent: false,
        etagUsable: true,
        identityOk: true,
      ),
      OciServeReconcile.confirmed,
    );
    expect(
      reconcileDecision(
        pending: true,
        status: 200,
        bytesMatch: false,
        etagMatchesSent: true,
        etagUsable: true,
        identityOk: true,
      ),
      OciServeReconcile.unchanged,
    );
    expect(
      reconcileDecision(
        pending: true,
        status: 200,
        bytesMatch: false,
        etagMatchesSent: false,
        etagUsable: true,
        identityOk: true,
      ),
      OciServeReconcile.conflict,
    );
    expect(
      reconcileDecision(
        pending: true,
        status: 200,
        bytesMatch: true,
        etagMatchesSent: false,
        etagUsable: true,
        identityOk: false,
      ),
      OciServeReconcile.unavailable,
    );
    expect(
      reconcileDecision(
        pending: false,
        status: 200,
        bytesMatch: true,
        etagMatchesSent: true,
        etagUsable: true,
        identityOk: true,
      ),
      OciServeReconcile.unavailable,
    );
  });

  test('een ander subject mag het tabblad niet overnemen', () {
    expect(
      sameOciServeAccount(
        boundSubject: 'user-a',
        boundIssuer: 'https://idp.example',
        subject: 'user-a',
        issuer: 'https://idp.example',
      ),
      isTrue,
    );
    expect(
      sameOciServeAccount(
        boundSubject: 'user-a',
        boundIssuer: 'https://idp.example',
        subject: 'user-b',
        issuer: 'https://idp.example',
      ),
      isFalse,
    );
    expect(
      sameOciServeAccount(
        boundSubject: null,
        boundIssuer: null,
        subject: 'user-a',
        issuer: 'https://idp.example',
      ),
      isFalse,
    );
  });

  test('het postvak bewijst alleen het oorspronkelijke deel', () {
    final body =
        '{"expires_at":"2099-01-01T00:00:00Z","items":[{"share_id":"$_share"}]}';
    expect(mailboxListsShare(body, _share), isTrue);
    expect(
      mailboxListsShare(body, '00000000-0000-0000-0000-000000000000'),
      isFalse,
    );
    expect(mailboxListsShare('niet-json', _share), isFalse);
  });

  test('tekstverschil blijft begrensd', () {
    expect(boundedLineDiff('a\nb', 'a\nc'), [' a', '-b', '+c']);
    expect(boundedLineDiff('x\n' * 401, 'y'), isNull);
  });

  test('relatieve bijlagen blijven in de listing van de deling', () {
    const origin = 'https://files.test:4040';
    final nodes = [
      OciServeListedNode(
        id: _file,
        name: 'verhaal.md',
        parentId: _dir,
        directory: false,
      ),
      OciServeListedNode(
        id: _image,
        name: 'café.png',
        parentId: _dir,
        directory: false,
      ),
      const OciServeListedNode(
        id: 'cccccccc-dddd-eeee-ffff-000000000001',
        name: 'plaatjes',
        parentId: _dir,
        directory: true,
      ),
      const OciServeListedNode(
        id: 'cccccccc-dddd-eeee-ffff-000000000002',
        name: 'merk.svg',
        parentId: 'cccccccc-dddd-eeee-ffff-000000000001',
        directory: false,
      ),
    ];
    final urls = assetUrlsFromListing(
      origin: origin,
      contentPrefix: '/files/shared/$_share/nodes/',
      fileId: _file,
      nodes: nodes,
    );
    expect(
      urls['café.png'],
      '$origin/files/shared/$_share/nodes/$_image/content',
    );
    expect(
      urls['plaatjes/merk.svg'],
      '$origin/files/shared/$_share/nodes/cccccccc-dddd-eeee-ffff-000000000002/content',
    );
    expect(safeRelativeSegments('../café.png'), isNull);
    expect(safeRelativeSegments('plaatjes/%2Fmerk.svg'), isNull);
    expect(safeRelativeSegments('https://evil.test/a.png'), isNull);
    OciServeAssetIndex.bind('https://files.test:4040/deck', urls);
    expect(
      OciServeAssetIndex.lookup(
        'https://files.test:4040/deck',
        'plaatjes/merk.svg',
      ),
      urls['plaatjes/merk.svg'],
    );
    expect(
      OciServeAssetIndex.lookup('https://files.test:4040/deck', '../merk.svg'),
      isNull,
    );
    expect(
      isOciServeContentUrl('$origin/files/shared/$_share/nodes/$_file/content'),
      isTrue,
    );
    expect(isOciServeContentUrl('$origin/files/shared/$_share'), isFalse);
  });

  test('een dubbele naam in dezelfde map levert niets op', () {
    final urls = assetUrlsFromListing(
      origin: 'https://files.test',
      contentPrefix: '/files/shared/$_share/nodes/',
      fileId: _file,
      nodes: [
        OciServeListedNode(
          id: _file,
          name: 'verhaal.md',
          parentId: _dir,
          directory: false,
        ),
        OciServeListedNode(
          id: _image,
          name: 'plaat.png',
          parentId: _dir,
          directory: false,
        ),
        const OciServeListedNode(
          id: 'cccccccc-dddd-eeee-ffff-000000000003',
          name: 'plaat.png',
          parentId: _dir,
          directory: false,
        ),
      ],
    );
    expect(urls, isEmpty);
  });
}
