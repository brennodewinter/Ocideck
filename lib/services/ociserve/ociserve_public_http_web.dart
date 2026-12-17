import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'ociserve_http.dart';
import 'ociserve_intake_web_routes.dart';
import '../../utils/log.dart';
import 'ociserve_web_session.dart';

OciServeHttpTransport createPublicOciServeHttpTransport() =>
    OciServeBrowserHttpTransport();

/// Capability-only fetch. Browser CORS mediation remains mandatory; no proxy,
/// cookies, redirects, referrer or ambient OIDC session can join this request.
class OciServeBrowserHttpTransport
    implements OciServeHttpTransport, OciServeClosableTransport {
  OciServeBrowserHttpTransport({
    this.accountSession = false,
    this.csrfToken,
    this.intakeBase,
  }) : assert(!accountSession || intakeBase == null);
  final bool accountSession;
  final Uri? intakeBase;
  final String? Function()? csrfToken;
  final _requests = <web.AbortController>{};
  bool _closed = false;
  @override
  void close() {
    _closed = true;
    for (final c in _requests) {
      c.abort();
    }
    _requests.clear();
  }

  bool _allowsRoute(String method, Uri url) {
    final base = intakeBase;
    if (base != null) return isIntakeWebRequest(base, method, url);
    return accountSession || url.path.startsWith('/api/v1/public/file-shares/');
  }

  @override
  Future<OciServeHttpResponse> send({
    required String method,
    required Uri url,
    required bool trustedInternal,
    Map<String, String> headers = const {},
    List<int>? body,
    int maxResponseBytes = 2 * 1024 * 1024,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (_closed ||
        url.scheme != 'https' ||
        url.userInfo.isNotEmpty ||
        url.hasFragment ||
        !_allowsRoute(method, url) ||
        maxResponseBytes <= 0 ||
        maxResponseBytes >
            (intakeBase != null
                    ? 120
                    : accountSession
                    ? 100
                    : 32) *
                1024 *
                1024) {
      throw const OciServeTransportException('request_refused');
    }
    final abort = web.AbortController();
    _requests.add(abort);
    final scope = OciServeRequestScope.current;
    void cancel() => abort.abort();
    scope?.add(cancel);
    final timer = Timer(timeout, () => abort.abort());
    try {
      final h = web.Headers();
      final outgoing = accountSession
          ? ociServeBffHeaders(
              url: url,
              appOrigin: Uri.base,
              method: method,
              headers: headers,
              csrfToken: csrfToken?.call(),
            )
          : headers;
      outgoing.forEach((key, value) => h.set(key, value));
      final init = web.RequestInit(
        method: method,
        mode: 'cors',
        credentials: accountSession ? 'same-origin' : 'omit',
        redirect: 'error',
        referrerPolicy: 'no-referrer',
        cache: 'no-store',
        signal: abort.signal,
        headers: h,
      );
      if (body != null) init.body = Uint8List.fromList(body).toJS;
      final response = await web.window.fetch(url.toString().toJS, init).toDart;
      final bytes = BytesBuilder(copy: false);
      final stream = response.body;
      if (stream != null) {
        final reader = stream.getReader() as web.ReadableStreamDefaultReader;
        try {
          while (true) {
            final next = await reader.read().toDart;
            if (next.done) break;
            final chunk = (next.value as JSUint8Array).toDart;
            if (chunk.length > maxResponseBytes - bytes.length) {
              abort.abort();
              throw const OciServeTransportException('response_too_large');
            }
            bytes.add(chunk);
          }
        } finally {
          reader.releaseLock();
        }
      }
      return OciServeHttpResponse(
        statusCode: response.status,
        body: bytes.takeBytes(),
        headers: ociServeBrowserResponseHeaders(response.headers),
      );
    } on OciServeTransportException {
      rethrow;
    } catch (error) {
      logWarning(
        'OciServe: publieke verbinding mislukt (${error.runtimeType})',
      );
      throw OciServeTransportException(
        (_closed || scope?.cancelled == true)
            ? 'cancelled'
            : abort.signal.aborted
            ? 'timeout'
            : 'network',
      );
    } finally {
      timer.cancel();
      _requests.remove(abort);
      scope?.remove(cancel);
    }
  }
}

/// Preserve the gateway's authentication and authenticated-package contracts.
/// Fetch itself filters forbidden response headers, including Set-Cookie.
Map<String, String> ociServeBrowserResponseHeaders(web.Headers headers) => {
  for (final key in const [
    'content-type',
    'content-length',
    'etag',
    'x-ociserve-can-write',
    'retry-after',
    'www-authenticate',
    'cache-control',
    'digest',
    'x-ociserve-package-profile',
    'x-ociserve-editorial',
  ])
    key: ?headers.get(key),
};
