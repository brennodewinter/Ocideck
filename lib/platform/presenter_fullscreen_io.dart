import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:nativeapi/nativeapi.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';

import '../utils/log.dart';

class _DisplayMoveRequest {
  WindowController? controller;
  bool cancelled = false;
}

final _displayMoves = <_DisplayMoveRequest>{};

/// A native move is bound to its window and can be cancelled even while its
/// window definition is loading. No operation starts after that cancellation.
Future<void> movePresenterToDisplay({
  required String presenterDisplay,
  required String targetDisplay,
}) async {
  final request = _DisplayMoveRequest();
  _displayMoves.add(request);
  try {
    final controller = await WindowController.fromCurrentEngine().timeout(
      const Duration(seconds: 2),
    );
    if (request.cancelled) throw StateError('Display move cancelled');
    request.controller = controller;
    // AppKit kan acht seconden nodig hebben om een Space te wisselen.
    await controller
        .moveToDisplay(
          presenterDisplay: presenterDisplay,
          targetDisplay: targetDisplay,
        )
        .timeout(const Duration(seconds: 10));
    if (request.cancelled) throw StateError('Display move cancelled');
  } finally {
    _displayMoves.remove(request);
  }
}

Future<void> _cancelDisplayMoves() async {
  final pending = _displayMoves.toList();
  for (final request in pending) {
    request.cancelled = true;
  }
  await Future.wait(
    pending.map((request) async {
      final controller = request.controller;
      if (controller == null) return;
      try {
        await controller.cancelDisplayMove().timeout(
          const Duration(seconds: 2),
        );
      } catch (e) {
        logWarning(
          'setPresenterFullscreen: display move cancellation unavailable',
          e,
        );
      }
    }),
  );
}

// Op Windows gebruikt getCurrent() GetActiveWindow. Bij een klik in het
// publieksproces heeft de presentator tijdelijk geen actief venster. Toets
// en herstel steeds het venster dat we zelf schermvullend hebben gemaakt.
Window? _windowsPresenter;

@visibleForTesting
Window? Function()? debugLinuxActiveWindow;

// GTK kiest het actieve venster. Op X11 kan het publiek al focus hebben
// zodra coverScreen terugkeert. Bewaar ook het ontbreken van een venster,
// zodat een latere focuswisseling nooit het publiek tot presentator maakt.
class _LinuxPresenter {
  _LinuxPresenter(this.window);
  final Window? window;
  bool fullscreenRequested = false;
}

_LinuxPresenter? _linuxPresenter;

Window? currentPresenterWindow() {
  final session = _linuxPresenter;
  if (session != null) return session.window;
  return (debugLinuxActiveWindow ?? WindowManager.instance.getCurrent)();
}

Future<T> withPresenterWindow<T>(Future<T> Function() present) async {
  if ((!Platform.isLinux && debugLinuxActiveWindow == null) ||
      _linuxPresenter != null) {
    return present();
  }
  Window? window;
  try {
    window = currentPresenterWindow();
  } catch (e) {
    logWarning('Presenter: GTK window unavailable', e);
  }
  final session = _linuxPresenter = _LinuxPresenter(window);
  try {
    return await present();
  } finally {
    try {
      // Ook bij een afgebroken start zonder normale presenter-exit.
      if (session.fullscreenRequested) await setPresenterFullscreen(false);
    } finally {
      _linuxPresenter = null;
      window?.dispose();
    }
  }
}

/// Desktop: het native venster naar (uit) volledig scherm. Best-effort — een
/// fout mag het presenteren niet blokkeren.
Future<void> setPresenterFullscreen(bool fullscreen) async {
  if (!fullscreen && _displayMoves.isNotEmpty) await _cancelDisplayMoves();
  try {
    final window = _windowsPresenter ?? currentPresenterWindow();
    if (window == null) return;
    window.isFullScreen = fullscreen;
    _linuxPresenter?.fullscreenRequested = fullscreen;
    if (fullscreen && Platform.isWindows && _linuxPresenter == null) {
      _windowsPresenter = window;
    }
  } catch (e) {
    logWarning('setPresenterFullscreen: nativeapi niet beschikbaar', e);
  } finally {
    if (!fullscreen) _windowsPresenter = null;
  }
}

bool isPresenterFullscreen() {
  try {
    final window = _windowsPresenter ?? currentPresenterWindow();
    return window?.isFullScreen ?? false;
  } catch (e) {
    logWarning('isPresenterFullscreen: nativeapi niet beschikbaar', e);
    return false;
  }
}
