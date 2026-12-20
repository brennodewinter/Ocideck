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

/// Een lezing die de schrijfversie van het open tabblad niet aanpast.
class OciServeSnapshot {
  const OciServeSnapshot({
    required this.status,
    this.bytes,
    this.etag,
    this.canWrite = false,
    this.canShare = false,
    this.subject,
    this.issuer,
    this.csrf,
  });

  final int status;
  final Uint8List? bytes;
  final String? etag;
  final bool canWrite;
  final bool canShare;
  final String? subject;
  final String? issuer;
  final String? csrf;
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
  String? _boundSubject;
  String? _boundIssuer;
  Uint8List? _unconfirmed;
  bool _saving = false;
  bool _canShare = false;
  bool get _account => uri.path.startsWith('/api/v1/');
  String? get name => _name;
  // Na HTTP 401 blijft de gelezen versie staan, maar een PUT wacht tot de
  // gebruiker opnieuw is aangemeld. Anders wordt de knop alleen-lezen en is
  // de tekst niet meer te bewaren.
  bool _reauth = false;
  bool get canWrite => _etag != null && (!_account || _csrf != null || _reauth);
  bool get saveUnconfirmed => _unconfirmed != null;
  Uint8List? get unconfirmedBytes =>
      _unconfirmed == null ? null : Uint8List.fromList(_unconfirmed!);
  String? get boundSubject => _boundSubject;
  String? get boundIssuer => _boundIssuer;

  /// Vaste client voor een widgettest. Flutter bewaart de zone van
  /// `runWithClient` niet over een dialoog heen, dus een test die ná een
  /// vraag nog een verzoek verwacht zet hem hier. Productcode laat dit null;
  /// een gezette client wordt niet gesloten.
  @visibleForTesting
  http.Client? harnessClient;

  http.Client _openClient(http.Client? injected) =>
      injected ?? harnessClient ?? http.Client();

  bool _closesClient(http.Client? injected) =>
      injected == null && harnessClient == null;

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
    _unconfirmed = null;
    _reauth = false;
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
      if (version != null && _account) {
        final session = await _sessionToken(c);
        final same =
            _boundSubject == null ||
            sameOciServeAccount(
              boundSubject: _boundSubject,
              boundIssuer: _boundIssuer,
              subject: session?.subject,
              issuer: session?.issuer,
            );
        if (!same) {
          version = null;
          share = false;
        } else {
          _csrf = session?.csrf;
          _rememberIdentity(session?.subject, session?.issuer);
        }
      }
      _etag = version;
      _canShare = _account && canWrite && share;
      return (bytes: bytes, name: filename);
    } finally {
      if (client == null) c.close();
    }
  }

  // Alleen voor de ingelogde catalogus. Het token en het subject blijven in
  // het geheugen van dit tabblad. Een volgende sessie met een ander subject
  // mag dit tabblad niet overnemen.
  Future<({String? csrf, String? subject, String? issuer})?> _sessionToken(
    http.Client client,
  ) async {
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
      if (body is! Map) return null;
      final token = body['csrf_token'];
      final csrf =
          token is String && RegExp(r'^[A-Za-z0-9_-]{1,256}$').hasMatch(token)
          ? token
          : null;
      final subject = body['subject'];
      final issuer = body['issuer'];
      return (
        csrf: csrf,
        subject: subject is String && subject.isNotEmpty && subject.length < 512
            ? subject
            : null,
        issuer: issuer is String && issuer.length < 512 ? issuer : null,
      );
    } on Exception {
      return null;
    }
  }

  void _rememberIdentity(String? subject, String? issuer) {
    if (_boundSubject != null || subject == null) return;
    _boundSubject = subject;
    _boundIssuer = issuer;
  }

  /// Vervang uitsluitend het geopende bestand en alleen op de gelezen versie.
  /// Een onzekere uitkomst mag nooit alsnog tot een lokale download leiden.
  Future<int> save(
    Uint8List bytes, {
    @visibleForTesting http.Client? client,
    bool confirmRetry = false,
  }) async {
    if (!canWrite) return 403;
    if (_saving) return 409;
    // Een verloren antwoord of een verlopen sessie blijft liggen tot de
    // gebruiker dat vraagt. Geen tweede PUT op de achtergrond.
    if (_unconfirmed != null && !confirmRetry) return 0;
    if (_reauth && !confirmRetry) return 401;
    if (bytes.length > FileService.maxPackageBytes) return 413;
    _saving = true;
    final c = _openClient(client);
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
          // Het antwoord kwam niet heel aan. Bewaar de verzonden bytes en
          // de oude versie; een tweede PUT volgt alleen na een bewuste keuze.
          _unconfirmed = Uint8List.fromList(bytes);
          return 0;
        }
        _etag = etag;
        _unconfirmed = null;
        _reauth = false;
      } else if (status == 401) {
        // De versie blijft. Het token niet: dat hoort bij de verlopen sessie.
        _reauth = true;
        _csrf = null;
      } else if (const {403, 404, 410}.contains(status)) {
        _etag = _csrf = null;
        _reauth = false;
        _unconfirmed = null;
      } else {
        _unconfirmed = null;
      }
      return status;
    } on Exception {
      _unconfirmed = Uint8List.fromList(bytes);
      return 0;
    } finally {
      _saving = false;
      if (_closesClient(client)) c.close();
    }
  }

  /// Leest de actuele bytes zonder de ETag van dit tabblad te vervangen.
  Future<OciServeSnapshot> inspect({
    @visibleForTesting http.Client? client,
  }) async {
    final own = _closesClient(client);
    final c = _openClient(client);
    try {
      var status = 0;
      String? etag;
      var writable = false;
      var share = false;
      final result = await _fetchCapped(
        c,
        uri,
        FileService.maxPackageBytes,
        onFileResponse: (response) {
          status = response.statusCode;
          final tag = response.headers['etag'];
          if (tag != null && _version.hasMatch(tag)) etag = tag;
          writable = response.headers['x-ociserve-can-write'] == 'true';
          share = response.headers['x-ociserve-can-share'] == 'true';
        },
      );
      String? subject, issuer, csrf;
      if (_account && status == 200) {
        final session = await _sessionToken(c);
        subject = session?.subject;
        issuer = session?.issuer;
        csrf = session?.csrf;
      }
      return OciServeSnapshot(
        status: status,
        bytes: result.bytes,
        etag: etag,
        canWrite: writable && etag != null,
        canShare: share,
        subject: subject,
        issuer: issuer,
        csrf: csrf,
      );
    } finally {
      if (own) c.close();
    }
  }

  /// Vergelijkt de verzonden revisie met de server. Alleen een gelijke inhoud
  /// met een bruikbare versie en dezelfde identiteit wordt bevestigd.
  Future<OciServeReconcile> reconcile({
    @visibleForTesting http.Client? client,
  }) async {
    final pending = _unconfirmed;
    if (pending == null) return OciServeReconcile.unavailable;
    final own = _closesClient(client);
    final c = _openClient(client);
    try {
      final snap = await inspect(client: c);
      final usable = snap.etag != null && _version.hasMatch(snap.etag!);
      final decision = reconcileDecision(
        pending: true,
        status: snap.status,
        bytesMatch:
            snap.bytes != null &&
            DocumentIntegrity.hashBytes(snap.bytes!) ==
                DocumentIntegrity.hashBytes(pending),
        etagMatchesSent: usable && snap.etag == _etag,
        etagUsable: usable,
        identityOk: await _sameRecipient(snap, c),
      );
      if (decision == OciServeReconcile.confirmed &&
          adoptSnapshot(snap, identityConfirmed: true)) {
        return decision;
      }
      if (decision == OciServeReconcile.confirmed) {
        return OciServeReconcile.unavailable;
      }
      return decision;
    } finally {
      if (own) c.close();
    }
  }

  /// Neemt een zojuist gecontroleerde versie over. Geen schrijfactie.
  bool adoptSnapshot(OciServeSnapshot snap, {required bool identityConfirmed}) {
    final etag = snap.etag;
    if (!identityConfirmed ||
        snap.status != 200 ||
        etag == null ||
        !_version.hasMatch(etag) ||
        !snap.canWrite) {
      return false;
    }
    if (_account) {
      if (snap.csrf == null ||
          !sameOciServeAccount(
            boundSubject: _boundSubject,
            boundIssuer: _boundIssuer,
            subject: snap.subject,
            issuer: snap.issuer,
          )) {
        return false;
      }
      _csrf = snap.csrf;
    }
    _etag = etag;
    _reauth = false;
    _canShare = _account && snap.canShare && canWrite;
    _unconfirmed = null;
    return true;
  }

  Future<bool> identityMatches(
    OciServeSnapshot snap, {
    @visibleForTesting http.Client? client,
  }) async {
    final own = _closesClient(client);
    final c = _openClient(client);
    try {
      return await _sameRecipient(snap, c);
    } finally {
      if (own) c.close();
    }
  }

  Future<bool> _sameRecipient(OciServeSnapshot snap, http.Client client) {
    if (_account) {
      return Future.value(
        sameOciServeAccount(
          boundSubject: _boundSubject,
          boundIssuer: _boundIssuer,
          subject: snap.subject,
          issuer: snap.issuer,
        ),
      );
    }
    return _mailboxStillHasShare(client);
  }

  String? get shareId {
    if (_account || uri.pathSegments.length < 3) return null;
    return uri.pathSegments[2];
  }

  Future<bool> _mailboxStillHasShare(http.Client client) async {
    final id = shareId;
    if (id == null) return false;
    try {
      final request = http.Request('GET', uri.resolve('/files/shared'))
        ..followRedirects = false;
      final response = await client
          .send(request)
          .timeout(const Duration(seconds: 15));
      final raw = await response.stream.bytesToString().timeout(
        const Duration(seconds: 15),
      );
      return response.statusCode == 200 && mailboxListsShare(raw, id);
    } on Exception {
      return false;
    }
  }

  /// Vult de bijlagenindex vanuit de listing van dezelfde deling. Een los
  /// bestand of een ontbrekende oudermap levert een lege index: er wordt
  /// niets buiten die listing opgevraagd.
  Future<void> indexRelativeAssets({
    @visibleForTesting http.Client? client,
  }) async {
    final own = client == null;
    final c = client ?? http.Client();
    try {
      final listed = _account
          ? await _accountListing(c)
          : await _shareListing(c);
      final prefix = _account
          ? '/api/v1/organizations/${uri.pathSegments[3]}/files/'
          : '/files/shared/$shareId/nodes/';
      final fileId = uri.pathSegments[_account ? 5 : 4];
      OciServeAssetIndex.bind(
        uri.toString(),
        listed == null
            ? const {}
            : assetUrlsFromListing(
                origin: uri.origin,
                contentPrefix: prefix,
                fileId: fileId,
                nodes: listed,
              ),
      );
    } finally {
      if (own) c.close();
    }
  }

  Future<List<OciServeListedNode>?> _shareListing(http.Client client) async {
    final share = shareId;
    final fileId = uri.pathSegments.length > 4 ? uri.pathSegments[4] : null;
    if (share == null || fileId == null) return null;
    final root = await _listing(client, uri.resolve('/files/shared/$share'));
    if (root == null) return null;
    if (root.nodeIsFile) {
      return [
        OciServeListedNode(
          id: root.nodeId,
          name: '',
          parentId: '',
          directory: false,
        ),
      ];
    }
    return _walkListing(client, root, fileId, (id, query) {
      final path = id == root.nodeId
          ? '/files/shared/$share'
          : '/files/shared/$share/nodes/$id';
      return uri
          .resolve(path)
          .replace(queryParameters: query.isEmpty ? null : query);
    });
  }

  Future<List<OciServeListedNode>?> _accountListing(http.Client client) async {
    final org = uri.pathSegments[3];
    final fileId = uri.pathSegments[5];
    final meta = await _listingBody(
      client,
      uri.resolve('/api/v1/organizations/$org/files/$fileId'),
    );
    if (meta == null) return null;
    final parent = parentIdFromMetadata(meta, fileId);
    if (parent == null) return null;
    final page = await _listing(
      client,
      uri
          .resolve('/api/v1/organizations/$org/files')
          .replace(queryParameters: {'folder_id': parent}),
    );
    if (page == null || page.nodeId != parent || page.nodeIsFile) return null;
    return _walkListing(
      client,
      page,
      fileId,
      (id, cursor) => uri
          .resolve('/api/v1/organizations/$org/files')
          .replace(queryParameters: {'folder_id': id, ...cursor}),
    );
  }

  Future<List<OciServeListedNode>?> _walkListing(
    http.Client client,
    OciServeListingPage root,
    String fileId,
    Uri Function(String id, Map<String, String> cursor) pageFor,
  ) async {
    final nodes = <OciServeListedNode>[];
    final pending = <String>[root.nodeId];
    final visited = <String>{root.nodeId};
    var requests = 0;
    var found = false;
    while (pending.isNotEmpty && nodes.length < 2000) {
      final id = pending.removeAt(0);
      String? cursor;
      do {
        if (++requests > 128) return null;
        final page = id == root.nodeId && cursor == null
            ? root
            : await _listing(client, pageFor(id, {'cursor': ?cursor}));
        if (page == null || page.nodeId != id) return null;
        for (final item in page.items) {
          if (!RegExp('^$_id\$').hasMatch(item.id) || !visited.add(item.id)) {
            return null;
          }
          nodes.add(
            OciServeListedNode(
              id: item.id,
              name: item.name,
              parentId: id,
              directory: item.directory,
            ),
          );
          if (item.id == fileId) found = true;
          if (item.directory) pending.add(item.id);
          if (nodes.length >= 2000) return found ? nodes : null;
        }
        cursor = page.cursor;
      } while (cursor != null);
    }
    return found ? nodes : null;
  }

  Future<OciServeListingPage?> _listing(http.Client client, Uri url) async {
    final body = await _listingBody(client, url);
    if (body == null) return null;
    return parseOciServeListing(body);
  }

  Future<String?> _listingBody(http.Client client, Uri url) async {
    if (url.origin != uri.origin) return null;
    try {
      final result = await _fetchCapped(
        client,
        url,
        512 * 1024,
        followRedirects: false,
        timeout: const Duration(seconds: 15),
      );
      return result.bytes == null ? null : utf8.decode(result.bytes!);
    } on Exception {
      return null;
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
