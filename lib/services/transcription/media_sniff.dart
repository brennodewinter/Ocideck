// Herkenning van mediabestanden voor de bestandstranscriptie (#2515).
//
// Puur bytes in, feiten uit — geen dart:io, geen netwerk. De detectie
// kijkt naar de magische bytes van de container (de bestandsnaam liegt
// even makkelijk als hij klopt) en de extensie is alleen een zwakke
// reserve voor containers zonder herkenbare kop.
//
// De dialoog noemt hiermee de herkende container. De WAV-gegevens voor
// directe transcriptie komen uit de gedeelde parser.
import 'dart:convert';
import 'dart:typed_data';

export 'package:speech_transcription/wave_audio.dart';

/// De herkende container van een mediabestand.
enum MediaContainer {
  /// RIFF/WAVE — met PCM-data de basiscarrier die elke route leest.
  wav,

  /// ISO-BMFF (`ftyp`): `.mp4`, `.m4a`, `.mov` — audio óf video; of er een
  /// audiotrack in zit bewijst alleen de decoder.
  mpeg4,

  /// OggS — `.ogg`/`.opus`/`.oga`.
  ogg,

  /// `fLaC` — ongecomprimeerd-hijzig maar verliesloos, eigen codec.
  flac,

  /// MPEG audio (`ID3` of sync-frame) — `.mp3` e.d.
  mp3,

  /// ADTS-framing van een losse AAC-stroom (geen MP4-container).
  aac,

  /// FORM/AIFF of FORM/AIFC; de codec blijkt pas bij decode.
  aiff,

  /// Core Audio File: container, niet automatisch PCM.
  caf,

  /// EBML — `.webm`/`.mkv`; audio óf video.
  ebml,

  /// RIFF/AVI — oudere videocontainer.
  avi,

  /// Niets herkend: de extensie mag een poging rechtvaardigen, de
  /// decoderuitslag is dan de waarheid.
  unknown,
}

/// Zoveel kopbytes als de sniffer leest. WAV-headers met een `data`-chunk
/// die niet direct volgt (LIST/metadata ertussen) vragen zelden meer —
/// voor alles groters seekt `readWavInfo` er doorheen (#2933).
const sniffHeadBytes = 256;

/// Extensies die een audio- of videobestand kunnen dragen — de snelle
/// aanwijzing van de openroute (#2932). Dezelfde namen als de
/// extensietabel hieronder, plus de varianten die decoders aankunnen;
/// of er écht media in zit beslissen de magische bytes.
const mediaFileExtensions = {
  'wav',
  'wave',
  'mp3',
  'm4a',
  'aac',
  'flac',
  'ogg',
  'oga',
  'opus',
  'mp4',
  'm4v',
  'mov',
  '3gp',
  'aif',
  'aiff',
  'aifc',
  'caf',
  'm4b',
  'webm',
  'mkv',
  'mk3d',
  'avi',
};

/// Wat de openroute met een bestand doet (#2932): media krijgt de
/// transcriptievoorbeschouwing, de rest loopt de bestaande
/// tekst-/pakket-/importroutes.
enum OpenTarget {
  /// Audio/video — de transcriptievoorbeschouwing is de openactie.
  media,

  /// Geen media aangetoond — de gewone openroutes bepalen verder.
  other,
}

/// De centrale classificatie van de openroute, vóór elke tekstlezing:
/// de magische bytes geven de doorslag (een `.mp3`-naam op MP4-inhoud,
/// maar óók media-magic onder een tekstnaam), de extensie is de reserve
/// voor containers zonder herkenbare kop — behalve als de kop gewoon
/// leesbare tekst blijkt.
OpenTarget classifyOpenTarget(Uint8List head, {String? extension}) {
  if (sniffContainer(head) != MediaContainer.unknown) {
    return OpenTarget.media;
  }
  final ext = (extension ?? '').toLowerCase().replaceFirst('.', '');
  if (!mediaFileExtensions.contains(ext)) return OpenTarget.other;
  return _looksLikeUtf8Text(head) ? OpenTarget.other : OpenTarget.media;
}

/// Mag dit de tekstroute in, ondanks een media-naam? Een `.mp3`-naam op
/// een tekstbestand mag geen decodefout opleveren — en andersom hoort
/// een medianaam op binaire inhoud níet de kans tekst te zijn.
bool _looksLikeUtf8Text(Uint8List head) {
  final end = head.length < 512 ? head.length : 512;
  if (end == 0) return false;
  // NUL-bytes zijn geen tekst meer.
  for (var i = 0; i < end; i++) {
    if (head[i] == 0) return false;
  }
  try {
    utf8.decode(head.sublist(0, end));
    return true;
  } on Object {
    return false;
  }
}

bool _eq(Uint8List head, int off, List<int> magic) {
  if (head.length < off + magic.length) return false;
  for (var i = 0; i < magic.length; i++) {
    if (head[off + i] != magic[i]) return false;
  }
  return true;
}

/// Herkent de container op magische bytes. [extension] (met of zonder
/// punt) deunt alleen mee als de kop niets zegt — bij tegenstrijdigheid
/// wint de inhoud.
MediaContainer sniffContainer(Uint8List head, {String? extension}) {
  if (_eq(head, 0, [0x52, 0x49, 0x46, 0x46])) {
    // 'RIFF' — de vier bytes op 8 bepalen welke RIFF-variant.
    if (_eq(head, 8, [0x57, 0x41, 0x56, 0x45])) return MediaContainer.wav;
    if (_eq(head, 8, [0x41, 0x56, 0x49, 0x20])) return MediaContainer.avi;
    return MediaContainer.unknown;
  }
  // ISO-BMFF: 'ftyp' op offset 4.
  if (_eq(head, 4, [0x66, 0x74, 0x79, 0x70])) return MediaContainer.mpeg4;
  if (_eq(head, 0, [0x4F, 0x67, 0x67, 0x53])) return MediaContainer.ogg;
  if (_eq(head, 0, [0x66, 0x4C, 0x61, 0x43])) return MediaContainer.flac;
  // EBML-magic dekt webm én matroska.
  if (_eq(head, 0, [0x1A, 0x45, 0xDF, 0xA3])) return MediaContainer.ebml;
  if (_eq(head, 0, [0x46, 0x4F, 0x52, 0x4D]) && head.length >= 12) {
    final size = ByteData.sublistView(head).getUint32(4, Endian.big);
    if (size >= 4 &&
        (_eq(head, 8, [0x41, 0x49, 0x46, 0x46]) ||
            _eq(head, 8, [0x41, 0x49, 0x46, 0x43]))) {
      return MediaContainer.aiff;
    }
  }
  if (_eq(head, 0, [0x63, 0x61, 0x66, 0x66, 0, 1, 0, 0])) {
    return MediaContainer.caf;
  }
  if (_isAdtsHeader(head)) return MediaContainer.aac;
  // MP3: ID3v2-tag, of een MPEG-audioframe-sync aan het begin.
  if (_eq(head, 0, [0x49, 0x44, 0x33])) return MediaContainer.mp3;
  if (head.length >= 4 &&
      head[0] == 0xFF &&
      head[1] & 0xE0 == 0xE0 &&
      head[1] & 0x18 != 0x08 &&
      head[1] & 0x06 != 0 &&
      head[2] & 0xF0 != 0xF0 &&
      head[2] & 0x0C != 0x0C) {
    return MediaContainer.mp3;
  }
  // Geen magic — de extensie is de zwakke reserve: ze rechtvaardigt een
  // decodepoging maar bewijst niets.
  final ext = (extension ?? '').toLowerCase().replaceFirst('.', '');
  return switch (ext) {
    'wav' || 'wave' => MediaContainer.wav,
    'mp3' => MediaContainer.mp3,
    'flac' => MediaContainer.flac,
    'aac' => MediaContainer.aac,
    'aif' || 'aiff' || 'aifc' => MediaContainer.aiff,
    'caf' => MediaContainer.caf,
    'ogg' || 'oga' || 'opus' => MediaContainer.ogg,
    'm4a' || 'm4b' || 'mp4' || 'mov' || 'm4v' || '3gp' => MediaContainer.mpeg4,
    'webm' || 'mkv' || 'mk3d' => MediaContainer.ebml,
    'avi' => MediaContainer.avi,
    _ => MediaContainer.unknown,
  };
}

// ADTS heeft een 12-bits sync, layer=0, een geldige frequentie-index en
// een frame dat minstens zijn eigen header kan dragen. Geen codecclaim uit suffix.
bool _isAdtsHeader(Uint8List head) {
  if (head.length < 7 || head[0] != 0xFF || head[1] & 0xF6 != 0xF0) {
    return false;
  }
  final sampleIndex = (head[2] >> 2) & 0x0F;
  if (sampleIndex > 12) return false;
  final headerSize = head[1] & 1 == 1 ? 7 : 9;
  if (head.length < headerSize) return false;
  final frameSize = ((head[3] & 3) << 11) | (head[4] << 3) | (head[5] >> 5);
  return frameSize >= headerSize;
}

/// Of deze container een video kan zijn — alleen dan is "geen
/// audiotrack" een zinnige uitslag om expliciet te melden.
bool mayBeVideo(MediaContainer container) => switch (container) {
  MediaContainer.mpeg4 || MediaContainer.ebml || MediaContainer.avi => true,
  _ => false,
};
