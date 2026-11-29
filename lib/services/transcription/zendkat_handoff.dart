import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../utils/atomic_file.dart';
import '../transcript_audio_copy.dart';
import 'transcript_marker.dart';
import 'wav_reader_io.dart';

const zendkatHandoffSuffix = '.zendkat-handoff.json';
const _maxManifestBytes = 1024 * 1024;
const _maxWaveBytes = 0xffffffff + 8;
final _idPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);
final _hashPattern = RegExp(r'^[0-9a-f]{64}$');
final _waveName = RegExp(
  r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,251}\.wav$',
  caseSensitive: false,
);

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

class _Manifest {
  _Manifest(this.id, this.hash, this.audio, this.fragments, this.json);
  final String id, hash, audio;
  final List<ZendkatFragment> fragments;
  final String json;

  static Future<_Manifest> read(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > _maxManifestBytes) {
      throw const FormatException('invalid Zendkat manifest file');
    }
    final json = await file.readAsString();
    final input = jsonDecode(json);
    if (input
        case {
          'schemaVersion': 1,
          'transferId': final String id,
          'audioSha256': final String hash,
          'audio': final String audio,
        }
        when _idPattern.hasMatch(id) &&
            _hashPattern.hasMatch(hash) &&
            _waveName.hasMatch(audio)) {
      final raw = input['fragments'];
      if (raw != null && raw is! List) {
        throw const FormatException('invalid Zendkat fragments');
      }
      return _Manifest(id, hash, audio, _readFragments(raw as List?), json);
    }
    throw const FormatException('invalid Zendkat manifest');
  }

  static List<ZendkatFragment> _readFragments(List<dynamic>? raw) {
    if (raw == null) return const [];
    final fragments = raw.map(ZendkatFragment.read).toList();
    for (var i = 1; i < fragments.length; i++) {
      if (fragments[i].start < fragments[i - 1].start) {
        throw const FormatException('invalid Zendkat fragment order');
      }
    }
    return List.unmodifiable(fragments);
  }
}

class ZendkatTransfer {
  ZendkatTransfer._(this._manifest, this._folder, this._receipt);

  final _Manifest _manifest;
  final Directory _folder;
  final File _receipt;
  String get id => _manifest.id;
  List<ZendkatFragment> get fragments => _manifest.fragments;
  File get audio => File(p.join(_folder.path, 'Zendkat.wav'));
  File get document => File(p.join(_folder.path, 'Zendkat.md'));

  static final _acknowledgements = <String, Future<void>>{};

  Future<void> acknowledge({bool documentCreated = false}) async {
    final path = _receipt.absolute.path;
    final previous = _acknowledgements[path];
    final write = _afterAcknowledgement(previous, documentCreated);
    _acknowledgements[path] = write;
    try {
      await write;
    } finally {
      if (identical(_acknowledgements[path], write)) {
        final _ = _acknowledgements.remove(path);
      }
    }
  }

  Future<void> _afterAcknowledgement(
    Future<void>? previous,
    bool documentCreated,
  ) async {
    try {
      await previous;
    } on Object {
      // A new attempt can recover an earlier transient I/O failure.
    }
    await _writeAcknowledgement(documentCreated);
  }

  Future<void> _writeAcknowledgement(bool documentCreated) async {
    final type = await FileSystemEntity.type(_receipt.path, followLinks: false);
    if (type != FileSystemEntityType.notFound) {
      if (type != FileSystemEntityType.file || await _receipt.length() > 8192) {
        throw const FormatException('invalid Zendkat receipt');
      }
      final existing = jsonDecode(await _receipt.readAsString());
      if (existing is! Map ||
          existing['transferId'] != id ||
          existing['audioSha256'] != _manifest.hash) {
        throw const FormatException('invalid Zendkat receipt');
      }
      if (existing['state'] == 'documentCreated') return;
    }
    await writeStringAtomic(
      _receipt,
      jsonEncode({
        'schemaVersion': 1,
        'transferId': id,
        'audioSha256': _manifest.hash,
        'state': documentCreated ? 'documentCreated' : 'received',
      }),
    );
  }

  Future<void> saveTranscript(
    String markdown, {
    required bool keepAudio,
  }) async {
    if (await document.exists()) return;
    var source = markdown;
    if (keepAudio) {
      final relative = await copyTranscriptAudioToMedia(
        audio.path,
        _folder.path,
      );
      final linked = relative == null
          ? null
          : withTranscriptAudioLink(source, relative);
      if (linked == null) throw const FileSystemException('Zendkat audio');
      source = linked;
    }
    await writeStringAtomic(document, source);
    await audio.delete();
  }
}

class ZendkatInbox {
  ZendkatInbox({Future<Directory> Function()? supportDirectory})
    : supportDirectory = supportDirectory ?? getApplicationSupportDirectory;

  final Future<Directory> Function() supportDirectory;
  final _pending = <String, Future<_Manifest>>{};

  Future<ZendkatTransfer> receive(File file) async {
    if (!file.path.toLowerCase().endsWith(zendkatHandoffSuffix)) {
      throw const FormatException('invalid Zendkat manifest name');
    }
    final manifest = await _Manifest.read(file);
    final support = await supportDirectory();
    final folder = Directory(p.join(support.path, 'zendkat', manifest.id));
    final original = await _pending.putIfAbsent(manifest.id, () async {
      try {
        return await _publish(manifest, file.parent, folder);
      } finally {
        final _ = _pending.remove(manifest.id);
      }
    });
    if (manifest.hash != original.hash) {
      throw const FormatException(
        'Zendkat transfer ID already used for different audio',
      );
    }
    final result = ZendkatTransfer._(
      original,
      folder,
      File(p.join(file.parent.path, 'receipt.json')),
    );
    await result.acknowledge(documentCreated: await result.document.exists());
    return result;
  }

  Future<_Manifest> _publish(
    _Manifest manifest,
    Directory source,
    Directory folder,
  ) async {
    final saved = File(p.join(folder.path, 'handoff.json'));
    if (await saved.exists()) {
      final original = await _Manifest.read(saved);
      if (original.hash != manifest.hash ||
          await File(p.join(folder.path, 'Zendkat.md')).exists()) {
        return original;
      }
      final storedAudio = File(p.join(folder.path, 'Zendkat.wav'));
      if (await storedAudio.exists()) {
        await _validateWave(storedAudio, original);
        return original;
      }
      manifest = original;
    }
    final wav = File(p.join(source.path, manifest.audio));
    await _validateFile(wav);
    await folder.create(recursive: true);
    final staging = await folder.createTemp('receive-');
    try {
      final copy = await wav.copy(p.join(staging.path, 'audio.wav'));
      await _validateWave(copy, manifest);
      await copy.rename(p.join(folder.path, 'Zendkat.wav'));
      await writeStringAtomic(saved, manifest.json);
      return manifest;
    } finally {
      await staging.delete(recursive: true);
    }
  }
}

Future<int> _validateFile(File file) async {
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    throw const FormatException('invalid Zendkat audio file');
  }
  final size = await file.length();
  if (size <= 44 || size > _maxWaveBytes) {
    throw const FormatException('invalid Zendkat audio length');
  }
  return size;
}

Future<void> _validateWave(File file, _Manifest manifest) async {
  final size = await _validateFile(file);
  final hash = await sha256.bind(file.openRead()).first;
  if (hash.toString() != manifest.hash) {
    throw const FormatException('invalid Zendkat audio hash');
  }
  final stream = await file.open();
  try {
    final wave = await readWavInfo(stream, size);
    if (wave == null || wave.dataBytes == 0 || wave.duration <= Duration.zero) {
      throw const FormatException('invalid Zendkat WAV');
    }
    final roundedDuration = Duration(
      milliseconds: (wave.duration.inMicroseconds + 999) ~/ 1000,
    );
    if (manifest.fragments.any((fragment) => fragment.end > roundedDuration)) {
      throw const FormatException('Zendkat fragment exceeds audio length');
    }
  } finally {
    await stream.close();
  }
}
