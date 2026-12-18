import 'package:ociserve_file_contract/ociserve_file_contract.dart';
import 'package:test/test.dart';

const id = '12345678-1234-4234-8234-123456789abc';
const invitation = <String, Object?>{
  'id': id,
  'root_id': '22345678-1234-4234-8234-123456789abc',
  'expires_at': '2026-12-01T18:00:00+01:00',
  'status': 'active',
  'password_protected': false,
  'email_share': true,
  'can_write': true,
  'can_share': true,
  'revision': 7,
};

void main() {
  test('Deelrecht en schrijfrecht worden onafhankelijk ingelezen', () {
    for (final kind in ['file', 'directory']) {
      for (final flag in [true, false, 'true', null]) {
        final data = <String, Object?>{
          'id': id,
          'name': 'demo',
          'kind': kind,
          'size': 0,
          'can_write': ?flag,
          'can_share': false,
        };
        final entry = CatalogEntry.fromJson(data);
        expect(entry.canWrite, flag == true);
        expect(entry.canShare, isFalse);
        data['can_share'] = true;
        final owned = CatalogEntry.fromJson(data);
        expect(owned.canWrite, flag == true);
        expect(owned.canShare, isTrue);
        for (final hidden in [
          CatalogEntry.fromJson(data, public: true),
          CatalogEntry.fromJson({...data, 'id': 'root'}),
        ]) {
          expect(hidden.canWrite, isFalse);
          expect(hidden.canShare, isFalse);
        }
      }
    }
  });

  test('Alleen actieve e-maildelingen kunnen schrijfrecht geven', () {
    final active = ManagedFileShare.fromJson(invitation);
    expect(active.emailShare, isTrue);
    expect(active.canWrite, isTrue);
    expect(active.canShare, isTrue);
    expect(active.link, isNull);
    expect(active.etag, '"7"');
    for (final status in ['revoked', 'expired', 'unknown']) {
      final inactive = ManagedFileShare.fromJson({
        ...invitation,
        'status': status,
      });
      expect(inactive.canWrite, isFalse);
      expect(inactive.canShare, isFalse);
    }
    for (final override in [
      {'email_share': false},
      {'can_write': false},
      {'can_write': 'true'},
    ]) {
      expect(
        ManagedFileShare.fromJson({...invitation, ...override}).canWrite,
        isFalse,
      );
    }
    expect(
      () => ManagedFileShare.fromJson({
        ...invitation,
        'password_protected': true,
      }),
      throwsFormatException,
    );
    final legacy = ManagedFileShare.fromJson(
      {...invitation}..removeWhere(
        (key, _) => {'can_share', 'can_write', 'email_share'}.contains(key),
      ),
    );
    expect(legacy.canShare, isFalse);
    expect(legacy.canWrite, isFalse);
    expect(legacy.emailShare, isFalse);
  });

  test('Deellijst bewaart geen aanmeldadres of ontvanger', () {
    const recipient = 'recipient@example.test';
    for (final link in [
      null,
      'https://files.example/files/',
      'https://other.example/#secret',
    ]) {
      final page = ManagedSharePage.fromJson({
        'items': [
          {
            ...invitation,
            'recipient_email': recipient,
            'link': ?link,
            'can_share': false,
          },
        ],
      });
      final visible = page.items.single;
      expect(visible.emailShare, isTrue);
      expect(visible.canShare, isFalse);
      expect(visible.canWrite, isTrue);
      expect(visible.link, isNull);
      expect(visible.toString(), isNot(contains(recipient)));
      expect(visible.toString(), isNot(contains('secret')));
    }
  });

  test('Ontvanger is één kaal adres van maximaal 254 UTF-8 bytes', () {
    const recipient = 'Naam+doc@example.test';
    expect(validateShareRecipient('  $recipient  '), recipient);
    final limit = '${'é' * 120}a@example.test';
    expect(validateShareRecipient(limit), limit);
    for (final invalid in [
      '',
      '   ',
      'name',
      '@host',
      'name@',
      'x@@host',
      'x..y@host',
      'x@host..test',
      'x@host\r\nBcc: other@host',
      '$recipient\n',
      'name <$recipient>',
      '$recipient, other@host',
      'a$limit',
    ]) {
      expect(() => validateShareRecipient(invalid), throwsFormatException);
    }
  });
}
