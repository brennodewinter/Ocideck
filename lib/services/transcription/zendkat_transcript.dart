import 'transcription_engine.dart';
import 'zendkat_handoff_types.dart';

export 'zendkat_transcript_silence_stub.dart'
    if (dart.library.io) 'zendkat_transcript_silence_io.dart';

String formatZendkatTranscript(
  List<TranscriptSegment> segments,
  List<ZendkatFragment> fragments, {
  required String unknown,
  required String missing,
  Set<TranscriptSegment> withVerifiedSilence = const {},
}) {
  final lines = <String>[];
  final signals = fragments
      .where((fragment) => fragment.kind != 'speech')
      .iterator;
  var hasSignal = signals.moveNext();
  for (final segment in segments) {
    final start = segment.start;
    while (start != null && hasSignal && signals.current.start <= start) {
      lines.add(_signal(signals.current, missing));
      hasSignal = signals.moveNext();
    }
    final words = segment.text.trim();
    if (words.isEmpty) continue;
    final matches = zendkatOverlaps(segment, fragments);
    if (matches.isNotEmpty &&
        !matches.any((fragment) => fragment.kind == 'speech')) {
      continue;
    }
    final candidate = zendkatAttributionCandidate(matches);
    final proven =
        candidate != null &&
            (_contains(candidate, segment) ||
                withVerifiedSilence.contains(segment))
        ? candidate
        : null;
    final name = proven?.mixed == true ? unknown : proven?.callSign ?? unknown;
    final label = [
      ?_time(start),
      ?proven?.channel,
      name,
    ].map(_inline).join(' · ');
    lines.add('**$label** $words');
  }
  while (hasSignal) {
    lines.add(_signal(signals.current, missing));
    hasSignal = signals.moveNext();
  }
  return lines.join('\n\n');
}

String _signal(ZendkatFragment fragment, String missing) {
  final label = [
    ?_time(fragment.start),
    ?fragment.channel,
    fragment.kind == 'atis' ? 'ATIS' : missing,
  ].map(_inline).join(' · ');
  return '**$label**';
}

bool _contains(ZendkatFragment fragment, TranscriptSegment segment) =>
    segment.start! >= fragment.start && segment.end! <= fragment.end;

String? _time(Duration? time) => time == null
    ? null
    : '[${time.inHours}:${time.inMinutes.remainder(60).toString().padLeft(2, '0')}:${time.inSeconds.remainder(60).toString().padLeft(2, '0')}.${time.inMilliseconds.remainder(1000).toString().padLeft(3, '0')}]';

String _inline(String value) => value.replaceAllMapped(
  RegExp(r'[\\`*_\[\]<>]'),
  (match) => '\\${match[0]}',
);
