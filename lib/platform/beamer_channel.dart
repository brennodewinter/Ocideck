import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:flutter/services.dart';

/// Het kanaalcontract tussen presentator en publieksvenster.
///
/// Op Linux woont het publieksvenster in hetzelfde proces en praten de
/// kanalen via [WindowMethodChannel]. Op Windows en macOS is het publieks-
/// venster een eigen proces (#3648, #3653): daar vervangt de socketvariant
/// uit `beamer_link_io.dart` beide kanalen vóór `runApp`.
abstract class BeamerChannel {
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]);

  Future<void> setMethodCallHandler(
    Future<dynamic> Function(MethodCall call)? handler,
  );
}

/// De in-process variant: delegeert naar [WindowMethodChannel].
class WindowMethodBeamerChannel implements BeamerChannel {
  const WindowMethodBeamerChannel(this.inner);

  final WindowMethodChannel inner;

  @override
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) =>
      inner.invokeMethod<T>(method, arguments);

  @override
  Future<void> setMethodCallHandler(
    Future<dynamic> Function(MethodCall call)? handler,
  ) => inner.setMethodCallHandler(handler);
}
