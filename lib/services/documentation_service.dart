import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import '../l10n/language_registry.dart' show kDocsBaseLanguage, kLanguageNames;

/// Loads bundled Markdown documentation for the in-app reader.
///
/// Documents are shipped as assets under `docs/` (plus the root `LICENSE.md`).
/// Loading is **locale-aware and forward-looking**: for language `xx` it prefers
/// a translated variant `docs/NAME.xx.md` when one is bundled, and otherwise
/// falls back to the source document `docs/NAME.md`. So translated docs can be
/// added later — drop `docs/USER_HANDBOOK.de.md` in and declare it in
/// `pubspec.yaml` — without touching any calling code.
///
/// A leading HTML/SPDX comment header (as `LICENSE.md` carries) is stripped so
/// it doesn't show up as literal text at the top of the reader.
class DocumentationService {
  const DocumentationService();

  /// The language the bundled base documents (`docs/NAME.md`, `LICENSE.md`) are
  /// written in — English. A reader in this language gets the base directly and
  /// needs no "you're reading the source" notice; every other language prefers a
  /// `.<code>.md` translation and, when none is bundled, falls back to the base
  /// *and is told so*. Before #1181 this was assumed to be Dutch, which silently
  /// left Dutch readers on the English base with no notice — the exact report.
  static const String baseLanguage = kDocsBaseLanguage;

  /// Loads [baseAsset] (e.g. `docs/USER_GUIDE.md` or `LICENSE.md`), preferring a
  /// `.<languageCode>.md` sibling when it is bundled. [baseLanguage] and unknown
  /// codes use the base document.
  Future<String> load(String baseAsset, String languageCode) async =>
      (await loadDetailed(baseAsset, languageCode)).text;

  /// Geeft ook aan of de lezer de Engelse brontekst krijgt. De lezer gebruikt
  /// dit om terugval naar het Engels te melden als een vertaling ontbreekt.
  Future<({String text, bool isBaseVersion})> loadDetailed(
    String baseAsset,
    String languageCode,
  ) async {
    final key = await _resolveKey(baseAsset, languageCode);
    final raw = await rootBundle.loadString(key);
    return (text: _stripLeadingComment(raw), isBaseVersion: key == baseAsset);
  }

  /// The asset keys of every bundled Markdown document (`docs/*.md` and the
  /// root `LICENSE.md`), drawn from the asset manifest. The reader uses this to
  /// decide whether an internal link points at a doc that ships in the app
  /// (open it in the reader) or one that lives only in the repository (open the
  /// repo version in the browser). Translated `.<lang>.md` variants are folded
  /// onto their base so a link to `FILE_FORMAT.md` is "bundled" regardless of
  /// which language variant happens to ship.
  Future<Set<String>> bundledDocAssets() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest
        .listAssets()
        .where((a) => a.endsWith('.md'))
        .map(_baseOfVariant)
        .toSet();
  }

  /// `docs/USER_HANDBOOK.de.md` → `docs/USER_HANDBOOK.md`; a base key is unchanged.
  /// Only a supported interface language before the final `.md` is folded.
  static String _baseOfVariant(String assetKey) {
    final slash = assetKey.lastIndexOf('/');
    final dir = slash < 0 ? '' : assetKey.substring(0, slash + 1);
    final name = assetKey.substring(slash + 1);
    final parts = name.split('.');
    if (parts.length >= 3 &&
        parts.last == 'md' &&
        kLanguageNames.containsKey(parts[parts.length - 2])) {
      parts.removeAt(parts.length - 2);
      return '$dir${parts.join('.')}';
    }
    return assetKey;
  }

  /// Picks the localized variant key when it exists in the asset manifest,
  /// otherwise the base key. Uses the manifest (not a load-and-catch) so a
  /// missing variant is never an error path.
  Future<String> _resolveKey(String baseAsset, String languageCode) async {
    if (languageCode == baseLanguage || languageCode.isEmpty) return baseAsset;
    final variant = _variantKey(baseAsset, languageCode);
    if (variant == baseAsset) return baseAsset;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest.listAssets().contains(variant) ? variant : baseAsset;
  }

  /// `docs/USER_HANDBOOK.md` + `de` → `docs/USER_HANDBOOK.de.md`.
  static String _variantKey(String baseAsset, String languageCode) {
    final dot = baseAsset.lastIndexOf('.');
    if (dot <= 0) return baseAsset;
    return '${baseAsset.substring(0, dot)}.$languageCode${baseAsset.substring(dot)}';
  }

  /// Drops a single leading `<!-- … -->` comment block and surrounding blank
  /// lines, so files with an SPDX/licence header start at their first heading.
  static String _stripLeadingComment(String raw) {
    final text = raw.trimLeft();
    if (!text.startsWith('<!--')) return raw.trim();
    final end = text.indexOf('-->');
    if (end < 0) return raw.trim();
    return text.substring(end + 3).trim();
  }
}
