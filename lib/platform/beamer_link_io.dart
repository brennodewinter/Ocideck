import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';

import 'audience_window_controller.dart';
import 'beamer_channel.dart';

/// De transportlaag tussen presentator en het beamerkindproces (#3648, #3653).
///
/// Op Windows en macOS is het publieksvenster een eigen `multi_window`
/// kindproces — een crash van de tweede engine legt zo niet de hele app plat.
/// De bestaande `WindowMethodChannel`-kanalen werken alleen in-process, dus
/// deze link emuleert ze over een loopback-socket: één JSON-object per regel.
///
/// Frames:
/// - `{"hello": "<token>"}` — eerste regel van kind naar ouder; de ouder
///   verwerpt alles anders en sluit de verbinding.
/// - `{"env": {...}}` — de openings-envelop, ouder naar kind na de handdruk.
/// - `{"id": n, "ch": "a"|"p"|"w", "m": <naam>, "args": ...}` — aanroep.
/// - `{"id": n, "result": ...}` of `{"id": n, "error": {"code","message"}}`.
///
/// Kanaalnamen: `a` = AudienceMethod (ouder→kind), `p` = PresenterMethod
/// (kind→ouder), `w` = venstercommando's die het kind op zijn eigen venster
/// uitvoert via de bestaande desktop_multi_window-pluginroute.
class BeamerLink {
  BeamerLink._(this._rpcTimeout) {
    // Deze twee completers worden maar aan één kant geawait: het kind wacht
    // op de envelop, de ouder op de handdruk. Zonder afleider eindigde een
    // completeError aan de niet-wachtende kant als onbehandelde zone-fout —
    // in productie: ruis in het logbestand.
    unawaited(_envelopeReceived.future.catchError((_) => <String, Object?>{}));
    unawaited(_hello.future.catchError((_) {}));
  }

  static const _defaultRpcTimeout = Duration(seconds: 5);
  final Duration _rpcTimeout;
  Socket? _socket;
  ServerSocket? _server;
  String _token = '';
  Map<String, Object?> _outgoingEnvelope = const {};

  final _pending = <int, Completer<dynamic>>{};
  final _handlers = <String, Future<dynamic> Function(MethodCall)>{};
  final _envelopeReceived = Completer<Map<String, Object?>>();
  final _hello = Completer<void>();
  int _nextId = 0;
  bool _closed = false;
  final _done = Completer<void>();

  /// True zodra de verbinding wegvalt — door sluiten of door een kindcrash.
  Future<void> get done => _done.future;

  /// De ouderzijde: bind een loopback-poort. Het kind krijgt [port] en [token]
  /// als startargumenten en toetst de handdruk via [accept].
  static Future<BeamerLink> listen({
    ServerSocket? server,
    String? token,
    Duration rpcTimeout = _defaultRpcTimeout,
  }) async {
    final link = BeamerLink._(rpcTimeout);
    link._server =
        server ?? await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    link._token =
        token ??
        List.generate(
          32,
          (_) => Random.secure().nextInt(16).toRadixString(16),
        ).join();
    return link;
  }

  /// De kindzijde: verbind met de ouder en bewijs de identiteit met [token].
  static Future<BeamerLink> connect({
    required int port,
    required String token,
    Duration timeout = const Duration(seconds: 10),
    Duration rpcTimeout = _defaultRpcTimeout,
  }) async {
    final link = BeamerLink._(rpcTimeout);
    link._attach(
      await Socket.connect(
        InternetAddress.loopbackIPv4,
        port,
        timeout: timeout,
      ),
    );
    link._sendRaw({'hello': token});
    return link;
  }

  /// De poort die het kind in zijn startargumenten krijgt.
  int get port => _server?.port ?? _socket?.port ?? -1;

  /// Het geheim dat het kind in zijn eerste frame terugstuurt.
  String get token => _token;

  /// De openings-envelop, ingevuld vóór [accept] door de aanroepende kant.
  set envelope(Map<String, Object?> value) => _outgoingEnvelope = value;

  /// Wacht op de socket van het kind en toets de handdruk. Alleen ouderzijde.
  /// Eén tijdsgrens voor verbinden en aanmelden samen. Een kind dat al tijdens
  /// de start stopt, hoeft die grens niet af te wachten (#3667).
  Future<void> accept({
    Duration timeout = const Duration(seconds: 15),
    Future<int>? childExit,
  }) async {
    final server = _server;
    if (server == null) throw StateError('accept is alleen voor de ouder');
    void failHandshake(Object error) {
      if (!_hello.isCompleted) _hello.completeError(error);
    }

    if (childExit != null) {
      unawaited(
        childExit.then<void>(
          (code) => failHandshake(
            StateError('beamerkind gestopt vóór de handdruk (exit $code)'),
          ),
          onError: failHandshake,
        ),
      );
    }
    // Niet server.first: de listener-stream kan ná de eerste aankomst nog een
    // verbindingsfout melden (RST op een andere aankomst in de backlog), en
    // die belandt als onbehandelde zone-fout in het log. De subscription
    // blijft daarom bewust hangen — hij overlijdt met server.close() — zodat
    // onError die restfouten blijft inslikken.
    server.listen(
      (socket) {
        if (_closed || _socket != null) {
          socket.destroy();
          return;
        }
        _attach(socket);
      },
      onError: (Object e) {
        if (_socket == null) failHandshake(e);
      },
      cancelOnError: true,
    );
    try {
      await _hello.future.timeout(timeout);
      _server = null;
      await server.close();
      _sendRaw({'env': _outgoingEnvelope});
      if (_closed) throw StateError('beamerlink sloot tijdens de handdruk');
    } catch (e) {
      _tearDown();
      rethrow;
    }
  }

  /// Kindzijde: de openings-envelop, afgeleverd na de handdruk.
  Future<Map<String, Object?>> get envelopeReady => _envelopeReceived.future;

  void _attach(Socket socket) {
    _socket = socket;
    // Bij een reset kan de schrijfkant apart van de leesstream falen,
    // ook als add() al zonder fout is teruggekeerd.
    unawaited(
      socket.done.then<void>((_) {}, onError: (Object _) => _tearDown()),
    );
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          _onFrame,
          onError: (_) => _tearDown(),
          onDone: _tearDown,
          cancelOnError: true,
        );
  }

  void _onFrame(String line) {
    if (_closed || line.isEmpty) return;
    final Object? decoded;
    try {
      decoded = jsonDecode(line);
    } on FormatException {
      return;
    }
    if (decoded is! Map) return;
    final frame = decoded.cast<String, Object?>();

    final env = frame['env'];
    if (env is Map) {
      if (!_envelopeReceived.isCompleted) {
        _envelopeReceived.complete(env.cast<String, Object?>());
      }
      return;
    }

    if (frame.containsKey('hello')) {
      if (_hello.isCompleted) return;
      if (frame['hello'] == _token) {
        _hello.complete();
      } else {
        _hello.completeError(StateError('beamer-handdruk: ongeldig token'));
      }
      return;
    }

    final id = (frame['id'] as num?)?.toInt();
    if (id == null) return;
    if (frame.containsKey('result') || frame.containsKey('error')) {
      final completer = _pending.remove(id);
      if (completer == null) return;
      final error = frame['error'];
      if (error is Map) {
        completer.completeError(
          WindowChannelException(
            '${error['code'] ?? 'ERROR'}',
            '${error['message'] ?? 'beamerlink fout'}',
          ),
        );
      } else {
        completer.complete(frame['result']);
      }
      return;
    }

    final ch = frame['ch'];
    final method = frame['m'];
    if (ch is! String || method is! String) return;
    unawaited(_dispatch(id, ch, method, frame['args']));
  }

  Future<void> _dispatch(int id, String ch, String method, Object? args) async {
    final handler = _handlers[ch];
    if (handler == null) {
      _sendRaw({
        'id': id,
        'error': {'code': 'NO_HANDLER', 'message': 'kanaal $ch zonder handler'},
      });
      return;
    }
    try {
      final result = await handler(MethodCall(method, args));
      _sendRaw({'id': id, 'result': result});
    } on WindowChannelException catch (e) {
      _sendRaw({
        'id': id,
        'error': {'code': e.code, 'message': e.message},
      });
    } catch (e) {
      _sendRaw({
        'id': id,
        'error': {'code': 'HANDLER_ERROR', 'message': '$e'},
      });
    }
  }

  Future<dynamic> _invoke(String ch, String method, Object? args) {
    if (_closed) {
      return Future.error(
        WindowChannelException('CHANNEL_CLOSED', 'beamerlink is gesloten'),
      );
    }
    final id = _nextId++;
    final completer = Completer<dynamic>();
    _pending[id] = completer;
    _sendRaw({'id': id, 'ch': ch, 'm': method, 'args': args});
    // Een vastgelopen kind houdt zijn socket open. Laat een laat antwoord op
    // dit id vervallen, zonder andere kanalen of latere verzoeken te storen.
    return completer.future.timeout(
      _rpcTimeout,
      onTimeout: () {
        _pending.remove(id);
        throw TimeoutException(
          'beamerlink: geen antwoord op $ch/$method',
          _rpcTimeout,
        );
      },
    );
  }

  void _sendRaw(Map<String, Object?> frame) {
    if (_closed) return;
    try {
      // Geen flush(): die markeert de sink als bezet tot hij afrondt, en elke
      // volgende add in dat venster gooit "StreamSink is bound to a stream".
      _socket?.add(utf8.encode('${jsonEncode(frame)}\n'));
    } on Object {
      // Schrijven op een doodlopende socket: de link is weg — afbreken.
      _tearDown();
    }
  }

  /// Een logisch kanaal — `a` of `p` — met het [BeamerChannel]-contract.
  BeamerChannel channel(String name) => _SocketBeamerChannel(this, name);

  /// Venstercommando's richting het kind (`w`-kanaal).
  Future<dynamic> invokeWindowOp(
    String method,
    Map<String, Object?> arguments,
  ) => _invoke('w', method, arguments);

  /// Kindzijde: de afhandeling van venstercommando's op het eigen venster.
  void setWindowOpHandler(
    Future<dynamic> Function(String method, Map<String, Object?> arguments)
    handler,
  ) {
    _handlers['w'] = (call) => handler(
      call.method,
      call.arguments is Map
          ? (call.arguments as Map).cast<String, Object?>()
          : const {},
    );
  }

  void _setChannelHandler(
    String name,
    Future<dynamic> Function(MethodCall call)? handler,
  ) {
    if (handler == null) {
      _handlers.remove(name);
    } else {
      _handlers[name] = handler;
    }
  }

  void _failOpenEnds() {
    _closed = true;
    for (final completer in _pending.values) {
      completer.completeError(
        WindowChannelException('CHANNEL_CLOSED', 'beamerlink is gesloten'),
      );
    }
    _pending.clear();
    if (!_envelopeReceived.isCompleted) {
      _envelopeReceived.completeError(
        StateError('beamerlink sloot voor de envelop aankwam'),
      );
    }
    if (!_hello.isCompleted) {
      _hello.completeError(StateError('beamerlink sloot voor de handdruk'));
    }
    unawaited(_server?.close());
    _server = null;
  }

  void _tearDown() {
    if (_closed) return;
    _failOpenEnds();
    _socket?.destroy();
    _socket = null;
    if (!_done.isCompleted) _done.complete();
  }

  /// Netjes sluiten (FIN); [Socket.destroy] stuurt RST en die wordt op macOS
  /// óók aan de luisterende socket gemeld — ruis als zone-fout.
  Future<void> close() async {
    if (_closed) return;
    _failOpenEnds();
    final socket = _socket;
    _socket = null;
    try {
      await socket?.close().timeout(const Duration(milliseconds: 250));
    } on Object {
      // De ander kan ook zijn gestopt met lezen terwijl er nog data wacht.
      socket?.destroy();
    }
    if (!_done.isCompleted) _done.complete();
  }
}

/// De kindproces-variant van [AudienceWindowController]: commando's gaan over
/// het `w`-kanaal van de link en het kind voert ze op zijn eigen venster uit —
/// dezelfde pluginroute als in-process, alleen vanuit het kind zelf.
///
/// [isGone] volgt de levensloop van het kind: een beamer-crash eindigt de
/// socket en markeert deze controller dood in plaats van de presentator mee
/// te nemen.
class SocketAudienceController implements AudienceWindowController {
  SocketAudienceController(this.link, this.process);

  final BeamerLink link;
  final Process process;
  Future<void>? _closing;

  @override
  String get windowId => 'pid:${process.pid}';

  @override
  bool get isGone => link._closed;

  @override
  Future<void> show() => link.invokeWindowOp('show', const {});

  @override
  Future<void> hide() => link.invokeWindowOp('hide', const {});

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    try {
      // WM_CLOSE kan het proces al beëindigen vóór de bevestiging. Wacht
      // alleen op de exit en houd binnen de twee seconden van de presentator
      // ruimte voor het opruimen van de socket, ook bij een stil kind.
      unawaited(link.invokeWindowOp('close', const {}).catchError((_) => null));
      await process.exitCode.timeout(const Duration(milliseconds: 1500));
    } on Object {
      process.kill(ProcessSignal.sigkill);
    } finally {
      await link.close();
    }
  }

  @override
  Future<void> coverScreen({
    bool external = true,
    String? presenterDisplay,
    String? targetDisplay,
  }) => link.invokeWindowOp('coverScreen', {
    'external': external,
    'presenterDisplay': ?presenterDisplay,
    'targetDisplay': ?targetDisplay,
  });
}

class _SocketBeamerChannel implements BeamerChannel {
  _SocketBeamerChannel(this._link, this.name);

  final BeamerLink _link;
  final String name;

  @override
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) =>
      _link._invoke(name, method, arguments).then((v) => v as T?);

  @override
  Future<void> setMethodCallHandler(
    Future<dynamic> Function(MethodCall call)? handler,
  ) async {
    _link._setChannelHandler(name, handler);
  }
}
