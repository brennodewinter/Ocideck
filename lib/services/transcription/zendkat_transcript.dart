import 'transcription_engine.dart';
import 'zendkat_handoff.dart';

String formatZendkatTranscript(
  List<TranscriptSegment> segments,
  List<ZendkatFragment> fragments, {
  required String unknown,
  required String missing,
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
    final matches = _overlaps(segment, fragments);
    final speech = matches
        .where((fragment) => fragment.kind == 'speech')
        .toList();
    if (matches.isNotEmpty && speech.isEmpty) continue;
    final proven = speech.length == 1 && _contains(speech.single, segment)
        ? speech.single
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

List<ZendkatFragment> _overlaps(
  TranscriptSegment segment,
  List<ZendkatFragment> fragments,
) {
  final start = segment.start;
  final end = segment.end;
  if (start == null || end == null || start >= end) return const [];
  return fragments
      .where((fragment) => start < fragment.end && end > fragment.start)
      .toList();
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
