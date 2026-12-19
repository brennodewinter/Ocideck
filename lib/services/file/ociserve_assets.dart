import 'dart:convert';

/// Relatieve bijlagen blijven binnen de listing die deze sessie mocht zien.
/// Een pad dat niet letterlijk in die listing staat, wordt niet aangevraagd.

class OciServeListedNode {
  const OciServeListedNode({
    required this.id,
    required this.name,
    required this.parentId,
    required this.directory,
  });

  final String id;
  final String name;
  final String parentId;
  final bool directory;
}

/// Inhoudsadressen die bij één geopend OciServe-bestand horen, alleen in
/// het geheugen. De sleutel is het inhoudsadres van het document zelf.
class OciServeAssetIndex {
  static final Map<String, Map<String, String>> _byDocument = {};

  static void bind(String documentUrl, Map<String, String> relativeToContent) {
    _byDocument[documentUrl] = Map.unmodifiable(relativeToContent);
  }

  static void clear() => _byDocument.clear();

  static String? lookup(String? documentUrl, String relative) {
    if (documentUrl == null) return null;
    final map = _byDocument[documentUrl];
    if (map == null) return null;
    final segments = safeRelativeSegments(relative);
    if (segments == null) return null;
    return map[segments.join('/')];
  }

  static bool knows(String? documentUrl) =>
      documentUrl != null && _byDocument.containsKey(documentUrl);
}

const _uuid = '[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}';
final _id = RegExp('^$_uuid\$');

final _contentUrl = RegExp(
  '^/(?:files/shared/$_uuid/nodes|api/v1/organizations/$_uuid/files)/$_uuid/content\$',
);

/// Herkent het inhoudsadres dat OciDeck zelf opent. Alles daarbuiten
/// blijft de gewone URL-resolutie.
bool isOciServeContentUrl(String? url) {
  final uri = url == null ? null : Uri.tryParse(url.trim());
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
  return _contentUrl.hasMatch(uri.path);
}

/// Eén decodeerslag. `%2F`, `..` en een eigen scheme vallen af vóór er
/// een verzoek ontstaat.
List<String>? safeRelativeSegments(String raw) {
  final text = raw.trim();
  if (text.isEmpty ||
      text.contains('\\') ||
      text.contains('\u0000') ||
      text.startsWith('/') ||
      text.startsWith('//')) {
    return null;
  }
  if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(text)) return null;
  final parts = text.split('/');
  final decoded = <String>[];
  for (final part in parts) {
    final lower = part.toLowerCase();
    if (part.isEmpty ||
        part == '.' ||
        part == '..' ||
        lower.contains('%2f') ||
        lower.contains('%5c') ||
        lower.contains('%2e%2e')) {
      return null;
    }
    final String name;
    try {
      name = Uri.decodeComponent(part);
    } on FormatException {
      return null;
    }
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        name.contains('/') ||
        name.contains('\\') ||
        name.contains('\u0000')) {
      return null;
    }
    decoded.add(name);
  }
  return decoded;
}

class OciServeListingPage {
  const OciServeListingPage({
    required this.nodeId,
    required this.nodeIsFile,
    required this.items,
    this.cursor,
  });

  final String nodeId;
  final bool nodeIsFile;
  final List<({String id, String name, bool directory})> items;
  final String? cursor;
}

/// Leest één listingpagina. Een onherkenbaar antwoord is `null`, geen gok.
OciServeListingPage? parseOciServeListing(String body) {
  if (body.length > 512 * 1024) return null;
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    return null;
  }
  if (decoded is! Map) return null;
  final node = decoded['node'] ?? decoded['folder'] ?? decoded;
  if (node is! Map) return null;
  final id = node['id'];
  final kind = node['kind'];
  if (id is! String || (kind != 'file' && kind != 'directory')) return null;
  final rawItems = decoded['items'];
  final items = <({String id, String name, bool directory})>[];
  if (rawItems is List) {
    for (final item in rawItems) {
      if (item is! Map) return null;
      final itemId = item['id'];
      final name = item['name'];
      final itemKind = item['kind'];
      if (itemId is! String ||
          name is! String ||
          name.isEmpty ||
          (itemKind != 'file' && itemKind != 'directory')) {
        return null;
      }
      items.add((id: itemId, name: name, directory: itemKind == 'directory'));
    }
  } else if (rawItems != null) {
    return null;
  }
  final cursor = decoded['next_cursor'];
  return OciServeListingPage(
    nodeId: id,
    nodeIsFile: kind == 'file',
    items: items,
    cursor: cursor is String && cursor.isNotEmpty ? cursor : null,
  );
}

String? parentIdFromMetadata(String body, String fileId) {
  if (body.length > 65536) return null;
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map ||
        decoded['id'] != fileId ||
        decoded['kind'] != 'file') {
      return null;
    }
    final parent = decoded['parent_id'];
    if (parent == 'root') return 'root';
    if (parent is String && _id.hasMatch(parent)) return parent;
  } on FormatException {
    return null;
  }
  return null;
}

/// Bouwt de relatieve paden vanaf de map van [fileId]. Alleen knopen uit
/// [nodes] krijgen een adres, en alleen onder [prefix].
Map<String, String> assetUrlsFromListing({
  required String origin,
  required String contentPrefix,
  required String fileId,
  required List<OciServeListedNode> nodes,
}) {
  if (!_id.hasMatch(fileId)) return const {};
  final file = nodes.where((node) => node.id == fileId).toList();
  if (file.length != 1 || file.single.directory) return const {};
  final result = <String, String>{};
  bool walk(String parentId, String prefix, int depth) {
    if (depth > 8 || result.length >= 2000) return true;
    final children = nodes.where((node) => node.parentId == parentId).toList();
    final names = <String>{};
    for (final child in children) {
      if (!names.add(child.name) || !_id.hasMatch(child.id)) return false;
    }
    for (final child in children) {
      final path = prefix.isEmpty ? child.name : '$prefix/${child.name}';
      if (child.directory) {
        if (!walk(child.id, path, depth + 1)) return false;
      } else if (child.id != fileId) {
        result[path] = '$origin$contentPrefix${child.id}/content';
      }
      if (result.length >= 2000) return true;
    }
    return true;
  }

  if (!walk(file.single.parentId, '', 0)) return const {};
  return result;
}
