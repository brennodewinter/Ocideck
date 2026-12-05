part of '../file_service.dart';

Future<Map<String, Object?>> _collectStyleFonts(
  ThemeProfile profile,
  Map<String, Object?> json,
  List<StyleAssetIssue> issues,
) async {
  final fonts = <String, Object?>{};
  for (final role in ['body', 'heading']) {
    final isBody = role == 'body';
    final part = isBody ? StyleAssetPart.bodyFont : StyleAssetPart.headingFont;
    final local = isBody
        ? profile.fontFamily
        : profile.documentHeadingFontFamily;
    final preferred = isBody
        ? profile.preferredFontFamily
        : profile.preferredDocumentHeadingFontFamily;
    final family = await readStyleFontFamily(local);
    if (family != null) {
      fonts[role] = family.toJson();
      json[isBody ? 'fontFamily' : 'documentHeadingFontFamily'] = family.name;
      json[isBody
              ? 'preferredFontFamily'
              : 'preferredDocumentHeadingFontFamily'] =
          family.name;
    } else if (isManagedStyleFont(local)) {
      json[isBody ? 'fontFamily' : 'documentHeadingFontFamily'] = isBody
          ? 'Arial'
          : null;
      issues.add(_styleIssue(part, StyleAssetReason.unavailable, preferred));
    } else if (preferred != null && preferred != local) {
      issues.add(_styleIssue(part, StyleAssetReason.external, preferred));
    } else if (local != null && !AppSettings.availableFonts.contains(local)) {
      issues.add(_styleIssue(part, StyleAssetReason.external, local));
    }
  }
  return fonts;
}

Future<ThemeProfile> _restoreStyleFonts(
  ThemeProfile profile,
  Object? raw,
  Directory? baseDir,
  List<StyleAssetIssue> issues,
) async {
  final bundled = raw is Map<Object?, Object?>
      ? raw
      : const <Object?, Object?>{};
  var restored = profile;
  for (final role in ['body', 'heading']) {
    final isBody = role == 'body';
    final part = isBody ? StyleAssetPart.bodyFont : StyleAssetPart.headingFont;
    final preferred = isBody
        ? profile.preferredFontFamily
        : profile.preferredDocumentHeadingFontFamily;
    final display = isBody
        ? profile.fontFamily
        : profile.documentHeadingFontFamily;
    if (!bundled.containsKey(role)) {
      if (preferred != null &&
          display != preferred &&
          !issues.any((issue) => issue.part == part)) {
        issues.add(_styleIssue(part, StyleAssetReason.external, preferred));
      }
      continue;
    }
    final family = StyleFontFamily.decode(bundled[role]);
    final alias = family == null
        ? null
        : await registerStyleFontFamily(family, baseDir: baseDir);
    if (alias == null) {
      final name = isBody
          ? profile.exportFontFamily
          : profile.exportDocumentHeadingFontFamily;
      issues.add(_styleIssue(part, StyleAssetReason.notRestored, name));
      restored = isBody
          ? restored.copyWith(
              fontFamily: nearestAvailableFont(name),
              preferredFontFamily: name,
            )
          : restored.copyWith(
              documentHeadingFontFamily: nearestAvailableFont(name),
              preferredDocumentHeadingFontFamily: name,
            );
      continue;
    }
    restored = isBody
        ? restored.copyWith(
            fontFamily: alias,
            preferredFontFamily: family!.name,
          )
        : restored.copyWith(
            documentHeadingFontFamily: alias,
            preferredDocumentHeadingFontFamily: family!.name,
          );
  }
  return restored;
}
