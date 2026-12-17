import 'dart:convert';

const shareLandingPath = '/api/v1/public/file-shares/open';
const maxFileBytes = 32 * 1024 * 1024;
final _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

String fileId(Object? value, {bool root = false}) {
  if (value is! String || !(root && value == 'root' || _uuid.hasMatch(value))) {
    throw const FormatException('invalid file identifier');
  }
  return value;
}

/// A capability URL. Never serialize this into preferences, logs or recents.
class FileShareLink {
  FileShareLink._(this.origin, this.id, this.secret);
  final Uri origin;
  final String id;
  final String secret;
  Uri get browserUri =>
      origin.replace(path: shareLandingPath, fragment: '$id.$secret');
  static bool resembles(Uri uri) =>
      uri.path.startsWith('/api/v1/public/file-shares');
  static FileShareLink parse(String value) {
    final uri = Uri.parse(value.trim());
    final parts = uri.fragment.split('.');
    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.path != shareLandingPath ||
        uri.hasQuery ||
        parts.length != 2 ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(parts[1])) {
      throw const FormatException('invalid share link');
    }
    final bytes = base64Url.decode(base64Url.normalize(parts[1]));
    if (bytes.length != 32 ||
        base64Url.encode(bytes).replaceAll('=', '') != parts[1]) {
      throw const FormatException('invalid share secret');
    }
    return FileShareLink._(
      Uri(
        scheme: uri.scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
      ),
      fileId(parts[0]),
      parts[1],
    );
  }

  @override
  String toString() => 'FileShareLink(redacted)';
}

class CatalogEntry {
  const CatalogEntry({
    required this.id,
    required this.name,
    required this.directory,
    this.size = 0,
    this.contentType = '',
    this.etag = '',
    this.canShare = false,
    this.canWrite = false,
  });
  final String id, name, contentType, etag;
  final bool directory, canShare, canWrite;
  final int size;
  bool get supported =>
      !directory &&
      (name.toLowerCase().endsWith('.md') ||
          name.toLowerCase().endsWith('.ocideck'));
  factory CatalogEntry.fromJson(
    Map<String, Object?> json, {
    bool public = false,
  }) {
    final kind = json['kind'];
    final size = json['size'];
    if (kind != 'directory' && kind != 'file' || size is! int || size < 0) {
      throw const FormatException('invalid catalog entry');
    }
    final id = fileId(json['id'], root: true);
    final accountEntry = !public && id != 'root';
    return CatalogEntry(
      id: id,
      name: json['name'] as String,
      directory: kind == 'directory',
      canShare: accountEntry && json['can_share'] == true,
      canWrite: accountEntry && json['can_write'] == true,
      size: size,
      contentType: json['content_type'] as String? ?? '',
      etag: json['etag'] as String? ?? '',
    );
  }
}

Map<String, Object?> fileObject(Object? value) =>
    Map<String, Object?>.from(value as Map);

class CatalogCrumb {
  const CatalogCrumb(this.id, this.name);
  final String id, name;
}

class CatalogPage {
  const CatalogPage(this.folder, this.items, this.breadcrumbs, this.nextCursor);
  final CatalogEntry folder;
  final List<CatalogEntry> items;
  final List<CatalogCrumb> breadcrumbs;
  final String? nextCursor;
  factory CatalogPage.fromJson(
    Map<String, Object?> json, {
    bool public = false,
  }) {
    final items = json['items'] as List;
    if (items.length > 100) throw const FormatException('oversized listing');
    return CatalogPage(
      CatalogEntry.fromJson(
        fileObject(json[public ? 'node' : 'folder']),
        public: public,
      ),
      items
          .map((v) => CatalogEntry.fromJson(fileObject(v), public: public))
          .toList(growable: false),
      ((json['breadcrumbs'] as List?) ?? [])
          .map((v) {
            final c = fileObject(v);
            return CatalogCrumb(
              fileId(c['id'], root: true),
              c['name'] as String,
            );
          })
          .toList(growable: false),
      json['next_cursor'] as String?,
    );
  }
}

class ManagedFileShare {
  const ManagedFileShare({
    required this.id,
    required this.rootId,
    required this.expiresAt,
    required this.status,
    required this.passwordProtected,
    required this.revision,
    this.link,
    this.targetName = '',
    this.targetKind = '',
    this.snapshotItems = 0,
    this.snapshotBytes = 0,
    this.canShare = false,
    this.emailShare = false,
    this.canWrite = false,
  });
  final String id, rootId, status;
  final DateTime expiresAt;
  final bool passwordProtected, canShare, emailShare, canWrite;
  final int revision;
  final String? link;
  final String targetName, targetKind;
  final int snapshotItems, snapshotBytes;
  String get etag => '"$revision"';
  factory ManagedFileShare.fromJson(Map<String, Object?> json) {
    final active = json['status'] == 'active';
    final emailShare = json['email_share'] == true;
    final passwordProtected = json['password_protected'] as bool;
    if (emailShare && passwordProtected) {
      throw const FormatException('incompatible share types');
    }
    return ManagedFileShare(
      id: fileId(json['id']),
      rootId: fileId(json['root_id']),
      expiresAt: DateTime.parse(json['expires_at'] as String).toUtc(),
      status: json['status'] as String,
      passwordProtected: passwordProtected,
      canShare: active && json['can_share'] == true,
      emailShare: emailShare,
      canWrite: active && emailShare && json['can_write'] == true,
      revision: json['revision'] as int,
      // Een e-maildeling gebruikt de aanmeldpagina, geen geheime deellink.
      link: emailShare ? null : json['link'] as String?,
      targetName: json['target_name'] as String? ?? '',
      targetKind: json['target_kind'] as String? ?? '',
      snapshotItems: json['snapshot_items'] as int? ?? 0,
      snapshotBytes: json['snapshot_bytes'] as int? ?? 0,
    );
  }

  @override
  String toString() => 'ManagedFileShare(redacted)';
}

class ManagedSharePage {
  const ManagedSharePage(this.items, this.nextCursor);
  final List<ManagedFileShare> items;
  final String? nextCursor;
  factory ManagedSharePage.fromJson(Map<String, Object?> json) =>
      ManagedSharePage(
        (json['items'] as List)
            .map((v) => ManagedFileShare.fromJson(fileObject(v)))
            .toList(),
        json['next_cursor'] as String?,
      );
}

/// UTC instants on the wire; local zone and exact instant in the UI.
void validateShareExpiry(DateTime? value, DateTime now) {
  if (value != null &&
      (!value.isAfter(now) ||
          value.isAfter(now.add(const Duration(days: 90))))) {
    throw const FormatException('expiry must be within ninety days');
  }
}

/// Een leeg adres mag nooit stilzwijgend een openbare deellink opleveren.
/// OciServe controleert de volledige adresnotatie bij het delen.
String validateShareRecipient(String value) {
  final address = value.trim();
  final parts = address.split('@');
  if (utf8.encode(address).length > 254 ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(value) ||
      RegExp(r'[\s<>(),:;"\\]').hasMatch(address) ||
      parts.length != 2 ||
      parts.any((part) => part.split('.').contains(''))) {
    throw const FormatException('invalid share recipient');
  }
  return address;
}

void validateSharePassword(String value) {
  final length = utf8.encode(value).length;
  if (value.isNotEmpty && (length < 8 || length > 256)) {
    throw const FormatException('password must contain eight to 256 bytes');
  }
}

/// Rejects normalized invalid calendar values and nonexistent local wall times.
DateTime parseShareExpiryInput(String value) {
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::(\d{2})(?:\.\d{1,6})?)?(Z|[+-]\d{2}:\d{2})?$',
  ).firstMatch(value);
  if (match == null) throw const FormatException('invalid expiry format');
  final fields = [
    for (var i = 1; i <= 6; i++) int.parse(match.group(i) ?? '0'),
  ];
  final normalized = DateTime.utc(
    fields[0],
    fields[1],
    fields[2],
    fields[3],
    fields[4],
    fields[5],
  );
  bool matches(DateTime date) =>
      date.year == fields[0] &&
      date.month == fields[1] &&
      date.day == fields[2] &&
      date.hour == fields[3] &&
      date.minute == fields[4] &&
      date.second == fields[5];
  if (!matches(normalized)) {
    throw const FormatException('invalid calendar value');
  }
  final offset = match.group(7);
  if (offset != null &&
      offset != 'Z' &&
      (int.parse(offset.substring(1, 3)) > 23 ||
          int.parse(offset.substring(4)) > 59)) {
    throw const FormatException('invalid UTC offset');
  }
  final date = DateTime.parse(value);
  if (offset == null && !matches(date)) {
    throw const FormatException('nonexistent local time');
  }
  return date;
}
