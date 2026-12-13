// `chmod` is één aanroep op één plek (lib/utils/chmod.dart): wat erdoor komt, en wat niet.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/utils/chmod.dart';
import 'package:ocideck/utils/private_file_system.dart' as native;
import 'package:ocideck/utils/private_file_system_stub.dart' as browser;
import 'package:path/path.dart' as p;

import 'support/temp_dir.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ocideck_chmod_'));
  tearDown(() => deleteTempDir(dir));

  int mode(String path) => FileStat.statSync(path).mode & 0x1ff;

  test('de webstub weigert elke native bestandsbewerking', () async {
    final file = File(p.join(dir.path, 'geheim'));
    expect(await browser.chmodPath('0700', dir.path), isFalse);
    expect(browser.isLinuxOwnerWritableDirectory(dir.path), isFalse);
    expect(browser.isLinuxPrivateDirectory(dir.path), isFalse);
    expect(await browser.restrictLinuxDirectory(dir), isFalse);
    expect(
      () => browser.writeWindowsPrivateFile(file, Uint8List(1)),
      throwsUnsupportedError,
    );
    expect(
      () => browser.replaceWindowsPrivateFile(file, file),
      throwsUnsupportedError,
    );
    expect(file.existsSync(), isFalse);
  });

  test('Linux maakt een eigen directory privé', () async {
    expect(await chmodPath('0755', dir.path), isTrue);
    expect(native.isLinuxPrivateDirectory(dir.path), isFalse);
    expect(native.isLinuxOwnerWritableDirectory(dir.path), isTrue);

    expect(await native.restrictLinuxDirectory(dir), isTrue);
    expect(mode(dir.path), 0x1c0);
    expect(native.isLinuxPrivateDirectory(dir.path), isTrue);
  }, skip: !Platform.isLinux);

  test('zet de rechten en zegt dat het gelukt is', () async {
    if (Platform.isWindows) return;
    final file = File(p.join(dir.path, 'a'))..writeAsStringSync('x');
    expect(await chmodPath('600', file.path), isTrue);
    expect(mode(file.path), 0x180);
    expect(await chmodPath('644', file.path), isTrue);
    expect(mode(file.path), 0x1a4);
  });

  test('een map werkt ook, met een modus van vier cijfers', () async {
    if (Platform.isWindows) return;
    expect(await chmodPath('0700', dir.path), isTrue);
    expect(mode(dir.path), 0x1c0);
  });

  test('een pad dat er niet is: false, geen uitzondering', () async {
    if (Platform.isWindows) return;
    expect(await chmodPath('600', p.join(dir.path, 'bestaat-niet')), isFalse);
  });

  test(
    'alleen een octale modus komt door: nooit een optie of een uitdrukking',
    () async {
      final file = File(p.join(dir.path, 'a'))..writeAsStringSync('x');
      for (final bad in [
        '',
        '60',
        '66666',
        '8',
        '-R',
        '600;',
        'u+rwx',
        '600 ',
        ' 600',
        '+x',
      ]) {
        await expectLater(
          chmodPath(bad, file.path),
          throwsA(isA<ArgumentError>()),
          reason: '"$bad"',
        );
      }
    },
  );
}
