import 'dart:io';
import 'dart:math';

import 'media_sniff.dart';
import 'transcription_engine.dart';
import 'wav_reader_io.dart';
import 'zendkat_handoff_types.dart';

const _maximumPadding = Duration(seconds: 2);

/// Whisper can extend a segment into padding. Allow attribution only if every
/// sample outside the sole overlapping source is silent digital PCM.
Future<Set<TranscriptSegment>> verifyZendkatTranscriptSilence(
  String path,
  List<TranscriptSegment> segments,
  List<ZendkatFragment> fragments,
) async {
  if (fragments.isEmpty) return const {};
  try {
    final file = File(path);
    final input = await file.open();
    try {
      final wave = await readWavInfo(input, await file.length());
      if (wave == null ||
          wave.formatTag != 1 ||
          wave.bitsPerSample != 16 ||
          wave.sampleRate > 96000 ||
          wave.channels > 2) {
        return const {};
      }
      final verified = <TranscriptSegment>{};
      for (final segment in segments) {
        final candidate = zendkatAttributionCandidate(
          zendkatOverlaps(segment, fragments),
        );
        if (candidate == null) continue;
        final start = segment.start!, end = segment.end!;
        if (start >= candidate.start && end <= candidate.end) continue;
        if (candidate.start - start > _maximumPadding ||
            end - candidate.end > _maximumPadding) {
          continue;
        }
        if (await _isSilent(input, wave, start, candidate.start) &&
            await _isSilent(input, wave, candidate.end, end)) {
          verified.add(segment);
        }
      }
      return verified;
    } finally {
      await input.close();
    }
  } on FileSystemException {
    return const {};
  }
}

Future<bool> _isSilent(
  RandomAccessFile input,
  WavInfo wave,
  Duration from,
  Duration until,
) async {
  if (until <= from) return true;
  if (from < Duration.zero) return false;
  final frameBytes = wave.channels * 2;
  final first = (from.inMicroseconds * wave.sampleRate + 999999) ~/ 1000000;
  final last = until.inMicroseconds * wave.sampleRate ~/ 1000000;
  final start = first * frameBytes;
  final end = min(last * frameBytes, wave.dataBytes);
  // A timestamp just beyond EOF has no extra audio to assign.
  if (start >= end) return true;
  await input.setPosition(wave.dataOffset + start);
  final samples = await input.read(end - start);
  return samples.length == end - start &&
      samples.every((sample) => sample == 0);
}
