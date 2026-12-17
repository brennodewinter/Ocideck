// Part of the file_service library — see file_service.dart.
// Split out for navigability (web-fetch); alle imports leven in het
// hoofdbestand. De desktop-URL-import (dart:io, met SSRF-pinning uit
// [NetGuard]) leeft in parts/file_service_import.dart.
part of '../file_service.dart';

/// Browser-fetch van de webversie, met terugval op het same-origin
/// fetch-hulppunt (server/fetch-proxy).
extension FileServiceNet on FileService {
  /// Haal ruwe bytes op van [url] voor de web-URL-import, mét de reden waarom het
  /// niet lukte. Op web bewaken de browser (CORS, mixed content) en de
  /// pagina-CSP (`connect-src`) welke hosts bereikbaar zijn — de dart:io
  /// SSRF-pinning van [importFromUrl] bestaat daar niet en kan er ook niet
  /// draaien. Hier begrenzen we schema en omvang.
  ///
  /// De reden is er zodat de schil niet elke mislukking op CORS gooit: een te
  /// groot deck of een 404 van een server die de lezing wél toestond is een echt
  /// antwoord, geen CORS-probleem. Een ondoorzichtige browserweigering (het
  /// gewone geval bij een bron zonder CORS-headers) blijft [ImportFailure.network]
  /// — dán klopt de CORS-uitleg. `bytes` is null zodra `failure` gezet is.
  Future<({Uint8List? bytes, ImportFailure? failure})> fetchUrlBytes(
    String url, {
    int maxBytes = FileService.maxDeckMarkdownBytes,
    ProxyFallbackConfirm? onConfirmProxy,
    @visibleForTesting http.Client? client,
    @visibleForTesting bool? viaProxyFallback,
    @visibleForTesting bool closeInjectedClient = false,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme) {
      return (bytes: null, failure: ImportFailure.network);
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return (bytes: null, failure: ImportFailure.insecureScheme);
    }
    // Een zelf-gemaakte client sluiten we; een geïnjecteerde (test) client
    // niet — tenzij de test de owned-close-race expliciet wil reproduceren.
    final owned = client == null || closeInjectedClient;
    final c = client ?? http.Client();
    try {
      final direct = await _fetchCapped(c, uri, maxBytes);
      if (direct.bytes != null) return direct;
      // Een 404 of een te groot deck van een server die de lezing wél toestond is
      // een écht antwoord: dat melden we meteen, niet met een CORS-omweg via het
      // hulppunt (dat zou hetzelfde antwoord geven, alleen trager en met de
      // verkeerde uitleg).
      if (direct.failure == ImportFailure.notFound ||
          direct.failure == ImportFailure.tooLarge) {
        return direct;
      }
      // Web: de meeste bronservers sturen geen CORS-headers, dus de browser
      // weigert de directe lezing. Val terug op het same-origin fetch-hulppunt
      // (server/fetch-proxy) dat met dezelfde SSRF-regels als NetGuard
      // server-zijdig ophaalt. Zonder gedeployd hulppunt faalt dit net zo
      // stil als de directe poging; de melding noemt dan CORS.
      if (viaProxyFallback ?? kIsWeb) {
        if (!await _mayFallBackToProxy(uri, onConfirmProxy)) {
          return (bytes: null, failure: ImportFailure.network);
        }
        final proxied = Uri.base.resolve(
          'fetch-proxy?url=${Uri.encodeComponent(url.trim())}',
        );
        // `await` is essentieel: zonder wacht het finally-blok niet en sluit
        // het de HttpClient terwijl deze fetch nog loopt, waardoor die stil
        // afbreekt en de terugval altijd faalt.
        return await _fetchCapped(
          c,
          proxied,
          maxBytes,
          timeout: const Duration(seconds: 120),
        );
      }
      return direct;
    } finally {
      if (owned) c.close();
    }
  }

  /// Of de terugval op het fetch-hulppunt mag lopen.
  ///
  /// Twee sloten, en het eerste staat vast.
  ///
  /// **Een URL mét inloggegevens gaat er nooit doorheen.** Het hulppunt haalt
  /// server-zijdig op, dus het krijgt alles wat in de URL staat in handen —
  /// inclusief `https://gebruiker:wachtwoord@…`. Dit is hetzelfde slot dat
  /// `GitWebTransport` op zijn token zet; daar heet het `_mayUseProxy`.
  ///
  /// **En anders vraagt hij het.** Zonder die vraag verhuisde de hele URL
  /// automatisch en zonder melding van de bronserver naar de origin die de app
  /// serveert — een derde partij die de gebruiker niet had aangewezen. De URL
  /// zelf kan een gegeven zijn (een deellink met een sleutel erin). Geen
  /// bevestiger geregistreerd betekent geen toestemming: dan valt de terugval
  /// weg en meldt de import gewoon dat het niet lukte.
  Future<bool> _mayFallBackToProxy(
    Uri uri,
    ProxyFallbackConfirm? onConfirmProxy,
  ) async {
    if (uri.userInfo.isNotEmpty) {
      logWarning(
        'FileService.fetchUrlBytes: URL draagt inloggegevens, geen terugval '
        'op het fetch-hulppunt',
      );
      return false;
    }
    if (onConfirmProxy == null) return false;
    return onConfirmProxy(host: uri.host);
  }
}

/// De twee leesroutes van OciServe Bestanden. Alleen binnen de bijbehorende
/// webapp mag de browser de bestaande sessie hiervoor gebruiken. Controleer
/// het onbewerkte pad vóór Uri.parse eventuele puntsegmenten normaliseert.
class OciServeFileSource {
  OciServeFileSource._(this.uri);

  final Uri uri;
  String? _etag;
  String? _csrf;
  String? _name;
  bool _saving = false;
  bool _canShare = false;
  bool get _account => uri.path.startsWith('/api/v1/');
  String? get name => _name;
  bool get canWrite => _etag != null && (!_account || _csrf != null);

  /// Een gast keert terug naar de eigen lijst. Een account mag de
  /// organisatie voorstellen, zonder de bestandsnaam of sessie mee te geven.
  Uri get filesUri => uri.resolve(
    _account ? '/files/#organization=${uri.pathSegments[3]}' : '/files/',
  );

  /// Lees de rechten los van de inhoud, zodat een mislukte controle het
  /// openen van een document nooit blokkeert. De server controleert de
  /// gekozen organisatie opnieuw bij het starten van Keiko.
  Future<Uri?> keikoUri({@visibleForTesting http.Client? client}) async {
    if (!_account || name == null) return null;
    final org = uri.pathSegments[3];
    final c = client ?? http.Client();
    try {
      final result = await _fetchCapped(
        c,
        uri.resolve('/api/v1/me'),
        512 * 1024,
        timeout: const Duration(seconds: 6),
        followRedirects: false,
      );
      final data = result.bytes;
      if (data == null) return null;
      final profile = jsonDecode(utf8.decode(data));
      if (profile is! Map || profile['keiko_available'] != true) return null;
      final memberships = profile['memberships'];
      if (memberships is! List) return null;
      for (final m in memberships) {
        if (m is! Map ||
            m['organization_id'] != org ||
            m['status'] != 'active') {
          continue;
        }
        final caps = m['effective_capabilities'];
        if (caps is List && caps.contains('org:admin')) {
          return uri.resolve('/keiko/?organization=$org');
        }
      }
      return null;
    } on FormatException {
      return null;
    } finally {
      if (client == null) c.close();
    }
  }

  /// Alleen de gevalideerde accountbron mag het beheer in Bestanden
  /// aanbieden. De UUID's identificeren het bestand maar verlenen geen
  /// toegang. Bestanden controleert de sessie en rechten opnieuw.
  Uri? get shareUri {
    if (!_account || !_canShare || !canWrite) return null;
    final path = uri.pathSegments;
    final org = Uri.encodeComponent(path[3]);
    final file = Uri.encodeComponent(path[5]);
    return uri.resolve('/files/#share=$org/$file');
  }

  static final _version = RegExp(r'^"[0-9a-f]{64}"$');
  static const _id = r'[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}';
  static final _content = RegExp(
    '^/(?:files/shared/$_id/nodes|api/v1/organizations/$_id/files)/$_id/content\$',
  );

  static OciServeFileSource? from(Uri page, String url) {
    if (page.scheme != 'https' ||
        page.host.isEmpty ||
        (page.path != '/ocideck/' && page.path != '/ocideck/index.html') ||
        !url.startsWith(page.origin) ||
        !_content.hasMatch(url.substring(page.origin.length))) {
      return null;
    }
    return OciServeFileSource._(Uri.parse(url));
  }

  /// Geen redirects, proxy of tweede poging buiten de eigen sessie.
  Future<({Uint8List bytes, String name})?> read({
    void Function(int status)? onStatus,
    @visibleForTesting http.Client? client,
  }) async {
    if (_saving) return null;
    _etag = _csrf = _name = null;
    _canShare = false;
    final c = client ?? http.Client();
    try {
      String? name;
      String? version;
      var share = false;
      final result = await _fetchCapped(
        c,
        uri,
        FileService.maxPackageBytes,
        onFileResponse: (response) {
          onStatus?.call(response.statusCode);
          name = _attachmentName(response.headers['content-disposition']);
          final etag = response.headers['etag'];
          if (response.headers['x-ociserve-can-write'] == 'true' &&
              etag != null &&
              _version.hasMatch(etag)) {
            version = etag;
            share = response.headers['x-ociserve-can-share'] == 'true';
          }
        },
      );
      final bytes = result.bytes;
      final filename = name;
      if (bytes == null || filename == null) return null;
      _name = filename;
      if (version != null && _account) _csrf = await _sessionToken(c);
      _etag = version;
      _canShare = _account && canWrite && share;
      return (bytes: bytes, name: filename);
    } finally {
      if (client == null) c.close();
    }
  }

  // Alleen voor de ingelogde catalogus. Bewaar dit token bij de oorspronkelijke
  // openopdracht, zodat een volgende sessie geen oud tabblad kan overnemen.
  Future<String?> _sessionToken(http.Client client) async {
    try {
      final request = http.Request('GET', uri.resolve('/api/v1/auth/web/me'))
        ..followRedirects = false
        ..headers['X-OciServe-Client'] = 'files';
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 15));
      final raw = await response.stream.bytesToString().timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode != 200 || raw.length > 65536) return null;
      final body = jsonDecode(raw);
      if (body is! Map<String, dynamic>) return null;
      final token = body['csrf_token'];
      if (token is String &&
          RegExp(r'^[A-Za-z0-9_-]{1,256}$').hasMatch(token)) {
        return token;
      }
    } on Exception {
      return null;
    }
    return null;
  }

  /// Vervang uitsluitend het geopende bestand en alleen op de gelezen versie.
  /// Een onzekere uitkomst mag nooit alsnog tot een lokale download leiden.
  Future<int> save(
    Uint8List bytes, {
    @visibleForTesting http.Client? client,
  }) async {
    if (!canWrite) return 403;
    if (_saving) return 409;
    if (bytes.length > FileService.maxPackageBytes) return 413;
    _saving = true;
    final c = client ?? http.Client();
    try {
      final request = http.Request('PUT', uri)
        ..followRedirects = false
        ..headers.addAll({
          'Content-Type': 'application/octet-stream',
          'If-Match': _etag!,
          'X-CSRF-Token': ?_csrf,
        })
        ..bodyBytes = bytes;
      final response = await c
          .send(request)
          .timeout(const Duration(minutes: 2));
      await response.stream.drain<void>().timeout(const Duration(seconds: 15));
      final status = response.statusCode;
      if (status == 204) {
        // Opslaan kan een deelrecht laten vervallen, nooit toekennen.
        _canShare =
            _canShare && response.headers['x-ociserve-can-share'] == 'true';
        final etag = response.headers['etag'];
        if (etag == null || !_version.hasMatch(etag)) {
          _etag = null;
          return 0;
        }
        _etag = etag;
      } else if (const {401, 403, 404, 410}.contains(status)) {
        _etag = _csrf = null;
      }
      return status;
    } on Exception {
      return 0;
    } finally {
      _saving = false;
      if (client == null) c.close();
    }
  }

  // De drie vormen van Go mime.FormatMediaType: token, quoted-string of
  // RFC 5987. Een pad of extra parameter kan hier nooit een naam worden.
  static String? _attachmentName(String? header) {
    if (header == null) return null;
    const encoded = "attachment; filename*=utf-8''";
    final String name;
    if (header.startsWith(encoded)) {
      final raw = header.substring(encoded.length);
      if (raw.contains(';')) return null;
      try {
        name = Uri.decodeComponent(raw);
      } on FormatException {
        return null;
      }
    } else {
      final match = RegExp(
        r'^attachment; filename=(?:"((?:[^"\\]|\\.)*)"|([^";\s]+))$',
      ).firstMatch(header);
      if (match == null) return null;
      name =
          match[1]?.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!) ??
          match[2]!;
    }
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        RegExp(r'[/\\\x00-\x1f\x7f]').hasMatch(name)) {
      return null;
    }
    return name;
  }
}

/// Eén begrensde GET: 200-only, harde bytecap. Geeft de bytes, of de reden
/// waarom niet — een niet-200 status via [_classifyUrlImportStatus] (404 →
/// notFound), een overschreden cap als [ImportFailure.tooLarge], en elke
/// gevangen fout (de ondoorzichtige CORS-/netwerkweigering) als
/// [ImportFailure.network].
Future<({Uint8List? bytes, ImportFailure? failure})> _fetchCapped(
  http.Client c,
  Uri uri,
  int maxBytes, {
  Duration timeout = const Duration(seconds: 30),
  bool followRedirects = true,
  void Function(http.StreamedResponse)? onFileResponse,
}) async {
  try {
    final clock = Stopwatch()..start();
    Future<T> withinTimeout<T>(Future<T> operation) {
      final remaining = timeout - clock.elapsed;
      if (remaining <= Duration.zero) throw TimeoutException('URL import');
      return operation.timeout(remaining);
    }

    final request = http.Request('GET', uri)
      ..followRedirects = followRedirects && onFileResponse == null;
    final response = await withinTimeout(c.send(request));
    onFileResponse?.call(response);
    final ImportFailure? earlyFailure;
    if (response.statusCode != 200) {
      earlyFailure = _classifyUrlImportStatus(response.statusCode);
    } else if (response.contentLength != null &&
        response.contentLength! > maxBytes) {
      earlyFailure = ImportFailure.tooLarge;
    } else {
      earlyFailure = null;
    }
    if (earlyFailure != null) {
      await response.stream.listen(null).cancel();
      return (bytes: null, failure: earlyFailure);
    }
    final chunks = StreamIterator<List<int>>(response.stream);
    try {
      final bytes = BytesBuilder();
      while (await withinTimeout(chunks.moveNext())) {
        final chunk = chunks.current;
        if (chunk.length > maxBytes - bytes.length) {
          return (bytes: null, failure: ImportFailure.tooLarge);
        }
        bytes.add(chunk);
      }
      return (bytes: bytes.takeBytes(), failure: null);
    } finally {
      await chunks.cancel();
    }
  } catch (e) {
    logError(
      'FileService._fetchCapped: download failed',
      onFileResponse == null ? e : e.runtimeType,
    );
    return (bytes: null, failure: ImportFailure.network);
  }
}
