import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/settings.dart';
import '../utils/atomic_file.dart';
import '../utils/log.dart';

const maxStyleFontBytes = 2 * 1024 * 1024;
const maxStyleFontFaces = 8;
final _fontAlias = RegExp(r'^OciDeck Font [a-f0-9]{24}$');
final _loadedFonts = <String, StyleFontFamily>{};

bool isManagedStyleFont(String? name) =>
    name != null && _fontAlias.hasMatch(name);

/// The selected OpenType faces of a family. Keep the system name for exports
/// that reference it, and register it with Flutter under a content-based name.
class StyleFontFamily {
  const StyleFontFamily(this.name, this.faces, {this.companions = const []});

  final String name;
  final List<Uint8List> faces;
  final List<StyleFontFamily> companions;

  String get alias {
    final material = [
      name,
      ...faces.map((face) => sha256.convert(face).toString()),
      ...companions.map((family) => family.alias),
    ];
    final digest = sha256.convert(utf8.encode(jsonEncode(material)));
    return 'OciDeck Font ${digest.toString().substring(0, 24)}';
  }

  Map<String, Object?> toJson() => {
    'family': name,
    'faces': faces.map(base64Encode).toList(),
    if (companions.isNotEmpty)
      'companions': companions.map((family) => family.toJson()).toList(),
  };

  static StyleFontFamily? decode(Object? value, {bool allowCompanions = true}) {
    if (value is! Map ||
        value['family'] is! String ||
        value['faces'] is! List) {
      return null;
    }
    final name = value['family'] as String;
    final faces = value['faces'] as List;
    if (!kPreferredFontFamilyPattern.hasMatch(name) ||
        faces.isEmpty ||
        faces.length > maxStyleFontFaces) {
      return null;
    }
    try {
      final files = <Uint8List>[];
      for (final face in faces) {
        if (face is! String || face.length > (maxStyleFontBytes + 2) ~/ 3 * 4) {
          return null;
        }
        final bytes = base64Decode(face);
        if (!isShareableStyleFont(bytes)) return null;
        files.add(bytes);
      }
      final rawCompanions = value['companions'];
      final companions = <StyleFontFamily>[];
      if (rawCompanions != null) {
        if (!allowCompanions ||
            rawCompanions is! List ||
            rawCompanions.length > 3) {
          return null;
        }
        for (final raw in rawCompanions) {
          final companion = decode(raw, allowCompanions: false);
          if (companion == null) return null;
          companions.add(companion);
        }
      }
      return StyleFontFamily(name, files, companions: companions);
    } on FormatException {
      return null;
    }
  }
}

/// Restrict the input to bounded standalone SFNT fonts with editable or
/// installable embedding permissions. The user chooses which files to share.
bool isShareableStyleFont(Uint8List bytes) {
  if (bytes.length < 28 || bytes.length > maxStyleFontBytes) return false;
  final data = ByteData.sublistView(bytes);
  final type = data.getUint32(0);
  if (type != 0x4f54544f && type != 0x00010000) return false;
  final count = data.getUint16(4);
  if (count < 1 || 12 + count * 16 > bytes.length) return false;
  int? permissions;
  for (var index = 0; index < count; index++) {
    final record = 12 + index * 16;
    final offset = data.getUint32(record + 8);
    final size = data.getUint32(record + 12);
    if (offset > bytes.length || size > bytes.length - offset) return false;
    if (data.getUint32(record) == 0x4f532f32 && size >= 10) {
      permissions = data.getUint16(offset + 8);
    }
  }
  if (permissions == null || permissions & 0x0202 != 0) return false;
  return permissions & 0x0004 == 0 || permissions & 0x0008 != 0;
}

Future<StyleFontFamily?> readStyleFontFamily(
  String? alias, {
  Directory? baseDir,
}) async {
  if (!isManagedStyleFont(alias)) return null;
  final cached = _loadedFonts[alias];
  if (cached != null) return cached;
  try {
    final String? encoded;
    if (kIsWeb) {
      encoded = (await SharedPreferences.getInstance()).getString(
        'styleFont:$alias',
      );
    } else {
      final file = await _styleFontFile(alias!, baseDir);
      if (!await file.exists() || await file.length() > 24 * 1024 * 1024) {
        return null;
      }
      encoded = await file.readAsString();
    }
    if (encoded == null) return null;
    final family = StyleFontFamily.decode(jsonDecode(encoded));
    return family?.alias == alias ? family : null;
  } catch (error) {
    logWarning('Style font could not be read', error);
    return null;
  }
}

Future<String?> registerStyleFontFamily(
  StyleFontFamily family, {
  Directory? baseDir,
  bool persist = true,
}) async {
  if (!kPreferredFontFamilyPattern.hasMatch(family.name) ||
      family.faces.isEmpty ||
      family.faces.length > maxStyleFontFaces ||
      !family.faces.every(isShareableStyleFont) ||
      family.companions.length > 3 ||
      family.companions.any((companion) => companion.companions.isNotEmpty)) {
    return null;
  }
  final alias = family.alias;
  try {
    if (!_loadedFonts.containsKey(alias)) {
      final loader = FontLoader(alias);
      for (final face in family.faces) {
        loader.addFont(Future.value(ByteData.sublistView(face)));
      }
      await loader.load();
    }
    for (final companion in family.companions) {
      if (await registerStyleFontFamily(companion, persist: false) == null) {
        return null;
      }
    }
    if (persist) {
      final encoded = jsonEncode(family.toJson());
      if (kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        if (!await prefs.setString('styleFont:$alias', encoded)) return null;
      } else {
        final file = await _styleFontFile(alias, baseDir);
        await file.parent.create(recursive: true);
        await writeStringAtomic(file, encoded);
      }
    }
    _loadedFonts[alias] = family;
    return alias;
  } catch (error) {
    logWarning('Style font could not be registered', error);
    return null;
  }
}

Future<File> _styleFontFile(String alias, Directory? baseDir) async => File(
  p.join(
    (baseDir ?? await getApplicationSupportDirectory()).path,
    'style_fonts',
    '$alias.json',
  ),
);

Set<String> managedStyleFontAliases(Iterable<ThemeProfile> profiles) => {
  for (final profile in profiles) ...[
    if (isManagedStyleFont(profile.fontFamily)) profile.fontFamily,
    if (profile.documentHeadingFontFamily case final String heading
        when isManagedStyleFont(heading))
      heading,
  ],
};

Future<void> restoreManagedStyleFonts(Iterable<String> aliases) async {
  for (final alias in aliases) {
    final family = await readStyleFontFamily(alias);
    if (family != null) await registerStyleFontFamily(family, persist: false);
  }
}
