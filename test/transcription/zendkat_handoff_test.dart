import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/services/transcription/transcript_marker.dart';
import 'package:ocideck/services/transcription/transcription_engine.dart';
import 'package:ocideck/services/transcription/zendkat_handoff.dart';
import 'package:ocideck/services/transcription/zendkat_handoff_stub.dart'
    as without_desktop_files;
import 'package:ocideck/services/transcription/zendkat_transcript.dart';
import 'package:ocideck/services/transcription/zendkat_transcript_silence_stub.dart'
    as without_local_silence;

void main() {
  const id = '39e10265-f389-46ea-ae6f-b4cf489e87a5';
  late Directory sandbox, sender, receiver;
  late File manifest, wav, receipt;
  late Map<String, Object?> input;
  late ZendkatInbox inbox;
  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('ocideck-zendkat-test-');
    sender = await Directory('${sandbox.path}/sender').create();
    receiver = await Directory('${sandbox.path}/receiver').create();
    inbox = ZendkatInbox(supportDirectory: () async => receiver.path);
    wav = await File(
      'integration_test/fixtures/audio_formats/wav-pcm16.wav',
    ).copy('${sender.path}/source.wav');
    manifest = File('${sender.path}/recording$zendkatHandoffSuffix');
    receipt = File('${sender.path}/receipt.json');
    input = {
      'schemaVersion': 1,
      'transferId': id,
      'audio': 'source.wav',
      'audioSha256': (await sha256.bind(wav.openRead()).first).toString(),
    };
  });
  tearDown(() => sandbox.delete(recursive: true));

  test(
    'zonder desktopbestanden is lokale overdracht niet beschikbaar',
    () async {
      final browserInbox = without_desktop_files.ZendkatInbox();
      await expectLater(
        browserInbox.receive(manifest.path),
        throwsUnsupportedError,
      );
      expect(await receipt.exists(), isFalse);
    },
  );

  Future<ZendkatTransfer> receive() async {
    await manifest.writeAsString(jsonEncode(input));
    return inbox.receive(manifest.path);
  }

  Future<Object?> receiptState() async =>
      (jsonDecode(await receipt.readAsString()) as Map)['state'];

  test(
    'acknowledges only durable input and reopens edits with the same ID after restart',
    () async {
      final transfer = await receive();
      expect(transfer.id, id);
      expect(transfer.fragments, isEmpty);
      expect(
        await File(transfer.audioPath).readAsBytes(),
        await wav.readAsBytes(),
      );
      expect(await receiptState(), 'received');
      const generated = '<!-- transcript version=1 -->\n# Test\n\n---\n\nHallo';
      await transfer.saveTranscript(generated, keepAudio: false);
      expect(await File(transfer.audioPath).exists(), isFalse);
      expect(await wav.exists(), isTrue);
      await transfer.acknowledge(documentCreated: true);
      expect(await receiptState(), 'documentCreated');
      await File(
        transfer.documentPath,
      ).writeAsString('$generated\nHandmatige wijziging');
      await wav.delete();
      inbox = ZendkatInbox(supportDirectory: () async => receiver.path);
      final retry = await receive();
      await retry.saveTranscript(
        'mag bestaande tekst nooit vervangen',
        keepAudio: false,
      );
      expect(
        await File(retry.documentPath).readAsString(),
        '$generated\nHandmatige wijziging',
      );
      expect(await receiptState(), 'documentCreated');
      input['audioSha256'] = 'b' * 64;
      await expectLater(receive(), throwsFormatException);
    },
  );

  test(
    'retains optional audio through the regular transcript attachment',
    () async {
      final transfer = await receive();
      await transfer.saveTranscript(
        '<!-- transcript version=1 -->\n# Test\n\n---\n\nHoi',
        keepAudio: true,
      );
      final marker =
          detectTranscript(await File(transfer.documentPath).readAsString())
              as ValidTranscript;
      expect(marker.marker.audioPath, startsWith('media/'));
      final attached = File.fromUri(
        File(
          transfer.documentPath,
        ).parent.uri.resolve(marker.marker.audioPath!),
      );
      expect(await attached.readAsBytes(), await wav.readAsBytes());
      expect(await File(transfer.audioPath).exists(), isFalse);
    },
  );

  test(
    'rejects ambiguous paths, links, unsupported schema, bad hashes and out-of-wave spans',
    () async {
      for (final bad in <Map<String, Object?>>[
        {'schemaVersion': 2},
        {'audio': '../source.wav'},
        if (!Platform.isWindows) {'audio': 'link.wav'},
        {'audioSha256': '9' * 64},
        {
          'fragments': [
            {'kind': 'speech', 'startMs': 400, 'endMs': 2000},
          ],
        },
        {
          'fragments': [
            {'kind': 'speech', 'startMs': 20, 'endMs': 5},
          ],
        },
      ]) {
        if (bad['audio'] == 'link.wav') {
          await Link('${sender.path}/link.wav').create(wav.path);
        }
        await manifest.writeAsString(jsonEncode({...input, ...bad}));
        await expectLater(inbox.receive(manifest.path), throwsFormatException);
        expect(await receipt.exists(), isFalse);
      }
    },
  );

  test('attributes rounded bounds only when the extra PCM is silent', () async {
    const fragments = [
      ZendkatFragment(
        'speech',
        Duration(milliseconds: 100),
        Duration(milliseconds: 400),
        channel: '77',
        callSign: 'Alpha',
      ),
      ZendkatFragment(
        'speech',
        Duration(milliseconds: 600),
        Duration(milliseconds: 1000),
        channel: '78',
        mixed: true,
      ),
    ];
    const padded = TranscriptSegment(
      text: 'Oproep',
      start: Duration(milliseconds: 90),
      end: Duration(milliseconds: 460),
    );
    const ambiguous = TranscriptSegment(
      text: 'Onzeker',
      start: Duration(milliseconds: 390),
      end: Duration(milliseconds: 610),
    );
    const beyondEof = TranscriptSegment(
      text: 'Antwoord',
      start: Duration(milliseconds: 600),
      end: Duration(milliseconds: 1500),
    );
    const segments = [padded, ambiguous, beyondEof];
    final audio = ByteData(44 + 8000 * 2);
    void word(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        audio.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    word(0, 'RIFF');
    audio.setUint32(4, audio.lengthInBytes - 8, Endian.little);
    word(8, 'WAVE');
    word(12, 'fmt ');
    audio.setUint32(16, 16, Endian.little);
    audio.setUint16(20, 1, Endian.little);
    audio.setUint16(22, 1, Endian.little);
    audio.setUint32(24, 8000, Endian.little);
    audio.setUint32(28, 16000, Endian.little);
    audio.setUint16(32, 2, Endian.little);
    audio.setUint16(34, 16, Endian.little);
    word(36, 'data');
    audio.setUint32(40, audio.lengthInBytes - 44, Endian.little);
    for (final ms in [200, 800]) {
      audio.setInt16(44 + ms * 16, 10, Endian.little);
    }
    await wav.writeAsBytes(audio.buffer.asUint8List());
    final verified = await verifyZendkatTranscriptSilence(
      wav.path,
      segments,
      fragments,
    );
    expect(verified, {padded, beyondEof});
    expect(
      await without_local_silence.verifyZendkatTranscriptSilence(
        wav.path,
        segments,
        fragments,
      ),
      isEmpty,
    );
    final markdown = formatZendkatTranscript(
      segments,
      fragments,
      unknown: 'Onbekend',
      missing: 'Audio ontbreekt',
      withVerifiedSilence: verified,
    );
    expect(markdown, contains('77 · Alpha** Oproep'));
    expect(markdown, contains('Onbekend** Onzeker'));
    expect(markdown, contains('78 · Onbekend** Antwoord'));
    audio.setInt16(44 + 420 * 16, 10, Endian.little);
    await wav.writeAsBytes(audio.buffer.asUint8List());
    expect(
      await verifyZendkatTranscriptSilence(wav.path, segments, fragments),
      {beyondEof},
    );
  });

  test(
    'only ties a known callsign to a fully supported, unmixed segment',
    () async {
      input['fragments'] = [
        {
          'kind': 'speech',
          'startMs': 0,
          'endMs': 100,
          'channel': '77',
          'callsign': 'PC1234',
        },
        {'kind': 'atis', 'startMs': 100, 'endMs': 150, 'channel': '77'},
        {
          'kind': 'speech',
          'startMs': 150,
          'endMs': 220,
          'channel': '78',
          'mixed': true,
          'callsign': 'GOK',
        },
        {'kind': 'gap', 'startMs': 220, 'endMs': 280, 'channel': '78'},
      ];
      final transfer = await receive();
      TranscriptSegment row(String text, int start, int end) =>
          TranscriptSegment(
            text: text,
            start: Duration(milliseconds: start),
            end: Duration(milliseconds: end),
          );
      final markdown = formatZendkatTranscript(
        [
          row('Oproep', 5, 50),
          row('herkenningsruis', 105, 140),
          row('Antwoord', 153, 208),
          const TranscriptSegment(text: 'Vervolg'),
        ],
        transfer.fragments,
        unknown: 'Onbekend',
        missing: 'Audio ontbreekt',
      );
      expect(markdown, contains('77 · PC1234** Oproep'));
      expect(markdown, contains('77 · ATIS'));
      expect(markdown, contains('78 · Onbekend** Antwoord'));
      expect(markdown, contains('Onbekend** Vervolg'));
      expect(markdown, contains('78 · Audio ontbreekt'));
      expect(markdown, isNot(contains('GOK')));
      expect(markdown, isNot(contains('herkenningsruis')));
      expect(
        markdown.indexOf('Oproep'),
        lessThan(markdown.indexOf('Antwoord')),
      );
    },
  );
}
