import 'dart:ui';

import '../../platform/audience_window_controller.dart';
import '../../utils/log.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;

import 'display_info_data.dart';
export 'display_info_data.dart';
import 'display_info_io.dart'
    if (dart.library.js_interop) 'display_info_web.dart'
    as impl;

const _displayQueryTimeout = Duration(seconds: 2);

/// Geeft alle schermen terug, of een lege lijst op web / als het faalt.
@visibleForTesting
List<DisplayInfo> Function()? debugGetAllDisplays;
@visibleForTesting
Offset? Function()? debugGetCurrentWindowCenter;
@visibleForTesting
void Function(int, List<DisplayInfo>)? debugMoveToDisplay;

List<DisplayInfo> _readDisplays() =>
    (debugGetAllDisplays ?? impl.getAllDisplays)();

/// Geeft het centrum van het huidige venster terug, of null op web / als het faalt.
Offset? _windowCenter() =>
    (debugGetCurrentWindowCenter ?? impl.getCurrentWindowCenter)();

/// Index van het scherm dat [point] bevat, in de volgorde waarin het platform
/// zijn schermen opsomt. Deze index blijft binnen de gegeven snapshot en gaat
/// nooit naar native. Null bij geen scherm, een null-punt, of een punt buiten alle
/// schermen of bij overlappende (gespiegelde) schermen (#1913, #3216).
int? screenIndexContaining(List<DisplayInfo> displays, Offset? point) {
  if (point == null) return null;
  int? match;
  for (var i = 0; i < displays.length; i++) {
    final d = displays[i];
    if (Rect.fromLTWH(d.x, d.y, d.width, d.height).contains(point)) {
      if (match != null) return null;
      match = i;
    }
  }
  return match;
}

/// Immutable display enumeration for one placement decision. Indices never
/// cross the native boundary; a target is identified within this snapshot.
class DisplaySnapshot {
  DisplaySnapshot(
    List<DisplayInfo> displays,
    this.windowCenter, {
    this.presenterDisplayId,
  }) : displays = List.unmodifiable(displays);

  final List<DisplayInfo> displays;
  final Offset? windowCenter;
  final String? presenterDisplayId;

  DisplayInfo? get presenter {
    if (presenterDisplayId != null) return find(presenterDisplayId);
    final index = screenIndexContaining(displays, windowCenter);
    return index == null ? null : displays[index];
  }

  bool get canPresentAudience =>
      displays.length >= 2 && presenter?.nativeId != null;

  DisplayInfo? find(String? id) {
    if (id == null) return null;
    for (final display in displays) {
      if (display.nativeId == id) return display;
    }
    return null;
  }

  DisplayInfo? next() {
    final current = presenter;
    if (!canPresentAudience || current == null) return null;
    return displays[(displays.indexOf(current) + 1) % displays.length];
  }

  DisplayInfo otherThan(DisplayInfo selected) {
    if (!canPresentAudience || find(selected.nativeId) == null) {
      throw StateError('No distinct audience display available');
    }
    return displays.firstWhere((d) => d.nativeId != selected.nativeId);
  }
}

/// The sole application access to a display list and window center. Invalid,
/// ambiguous or failed enumeration is an empty snapshot, never a guessed index.
Future<DisplaySnapshot> captureDisplaySnapshot() async {
  try {
    final useMacSnapshot =
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.macOS &&
        debugGetAllDisplays == null;
    final macSnapshot = useMacSnapshot
        ? await const MethodChannel('ocideck/window')
              .invokeMapMethod<String, Object?>('getPresentationDisplays')
              .timeout(_displayQueryTimeout)
        : null;
    final displays = useMacSnapshot
        ? (macSnapshot?['displays'] as List<Object?>? ?? const []).map((value) {
            final screen = value as Map;
            return DisplayInfo(
              nativeId: screen['id'] as String,
              x: (screen['x'] as num).toDouble(),
              y: (screen['y'] as num).toDouble(),
              width: (screen['width'] as num).toDouble(),
              height: (screen['height'] as num).toDouble(),
            );
          }).toList()
        : _readDisplays();
    if (displays.isEmpty) return DisplaySnapshot(const [], null);
    final ids = displays.map((d) => d.nativeId).toSet();
    if (ids.length != displays.length ||
        displays.any(
          (d) =>
              d.nativeId == null ||
              d.nativeId!.isEmpty ||
              d.nativeId == '0' ||
              !d.hasValidBounds,
        )) {
      throw StateError('Invalid or ambiguous display snapshot');
    }
    if (useMacSnapshot) {
      return DisplaySnapshot(
        displays,
        null,
        presenterDisplayId: macSnapshot?['presenter'] as String?,
      );
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      // Individually scaled Win32 coordinates can overlap at different DPIs.
      // Use the monitor of the actual presenter window (#3507).
      final presenterId = await const MethodChannel('ocideck/window')
          .invokeMethod<String>('getPresentationDisplayId')
          .timeout(_displayQueryTimeout);
      return DisplaySnapshot(displays, null, presenterDisplayId: presenterId);
    }
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.linux &&
        debugGetCurrentWindowCenter == null) {
      // Onder Openbox zijn de nativeapi-coördinaten relatief aan het
      // vensterkader. Vraag GTK naar de positie op het bureaublad (#3695).
      final center = await const MethodChannel('ocideck/window')
          .invokeListMethod<double>('getPresentationWindowCenter')
          .timeout(_displayQueryTimeout);
      return DisplaySnapshot(
        displays,
        center != null && center.length == 2
            ? Offset(center[0], center[1])
            : null,
      );
    }
    return DisplaySnapshot(displays, _windowCenter());
  } catch (error) {
    logWarning('captureDisplaySnapshot: display detection failed', error);
    return DisplaySnapshot(const [], null);
  }
}

/// Covers only the explicitly selected other display. The native bridge
/// revalidates both identities and reads live bounds immediately before use.
Future<DisplayInfo> coverAudienceDisplay(
  AudienceWindowController controller,
  DisplaySnapshot snapshot, {
  DisplayInfo? presenter,
  DisplayInfo? target,
}) async {
  final selected = presenter ?? snapshot.presenter;
  if (selected == null) throw StateError('Presenter display is unknown');
  final destination = target ?? snapshot.otherThan(selected);
  if (!snapshot.canPresentAudience ||
      snapshot.find(selected.nativeId) == null ||
      snapshot.find(destination.nativeId) == null ||
      destination.nativeId == selected.nativeId) {
    throw StateError('Display snapshot no longer contains both targets');
  }
  await controller.coverScreen(
    presenterDisplay: selected.nativeId,
    targetDisplay: destination.nativeId,
  );
  return destination;
}

/// Revalidates identities after the asynchronous audience move. This fresh
/// snapshot is validation of the same target, never another index selection.
Future<void> moveToDisplay(
  DisplayInfo target, {
  required DisplayInfo previous,
  bool Function()? isCancelled,
}) async {
  final live = await captureDisplaySnapshot();
  if (isCancelled?.call() == true) {
    throw StateError('Display move cancelled');
  }
  final display = live.find(target.nativeId);
  if (target.nativeId == previous.nativeId ||
      !live.canPresentAudience ||
      display == null ||
      live.find(previous.nativeId) == null) {
    throw StateError('Display disappeared during the move');
  }
  final debug = debugMoveToDisplay;
  if (debug != null) {
    debug(live.displays.indexOf(display), live.displays);
  } else {
    await impl.moveToDisplay(display, previous: previous);
  }
}
