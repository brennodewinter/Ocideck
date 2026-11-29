import 'transcription_engine.dart' show TranscriptSegment;

const zendkatHandoffSuffix = '.zendkat-handoff.json';

abstract interface class ZendkatTransfer {
  String get id;
  List<ZendkatFragment> get fragments;
  String get audioPath;
  String get documentPath;

  Future<bool> documentExists();
  Future<void> acknowledge({bool documentCreated = false});
  Future<void> saveTranscript(String markdown, {required bool keepAudio});
}

class ZendkatFragment {
  const ZendkatFragment(
    this.kind,
    this.start,
    this.end, {
    this.channel,
    this.callSign,
    this.mixed = false,
  });

  final String kind;
  final Duration start, end;
  final String? channel, callSign;
  final bool mixed;

  static ZendkatFragment read(Object? input) {
    if (input
        case {
          'startMs': final int start,
          'endMs': final int end,
          'kind': final String kind,
        }
        when start >= 0 &&
            end > start &&
            end <= 0x7fffffff &&
            const {'speech', 'atis', 'gap'}.contains(kind)) {
      final value = input;
      final direction = value['direction'];
      final service = value['service'];
      final mixed = value['mixed'];
      if ((direction != null && !const {'rx', 'tx'}.contains(direction)) ||
          (service != null &&
              !const {'maritime', 'inland', 'aviation'}.contains(service)) ||
          (mixed != null && mixed is! bool)) {
        throw const FormatException('invalid Zendkat fragment');
      }
      _label(value['sourceId']);
      final callsign = _label(value['callsign']);
      return ZendkatFragment(
        kind,
        Duration(milliseconds: start),
        Duration(milliseconds: end),
        channel: _label(value['channel']),
        callSign: mixed == true ? null : callsign,
        mixed: mixed == true,
      );
    }
    throw const FormatException('invalid Zendkat fragment');
  }
}

String? _label(Object? value) {
  if (value == null) return null;
  if (value is String &&
      value.trim().isNotEmpty &&
      value.length <= 128 &&
      !RegExp(r'[\x00-\x1f\x7f]').hasMatch(value)) {
    return value;
  }
  throw const FormatException('invalid Zendkat label');
}

ZendkatFragment? zendkatAttributionCandidate(List<ZendkatFragment> overlaps) =>
    overlaps.length == 1 && overlaps.single.kind == 'speech'
    ? overlaps.single
    : null;

List<ZendkatFragment> zendkatOverlaps(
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
