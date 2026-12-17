// Part of the fullscreen_presenter library — see ../fullscreen_presenter.dart.
// Split out for navigability (toetstabel, wakelock-hulpjes en de twee kleine
// knop-/labelwidgets); all imports live in the main library file.
part of '../fullscreen_presenter.dart';

// Beide presentatiemodi delen de beamerkanalen. Een tweede klik tijdens
// het openen mag geen kindproces starten dat de eerste sessie overneemt.
final _presenting = Expando<bool>();

Future<T?> _presentOnce<T>(
  BuildContext context,
  Future<T?> Function() present,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_presenting[navigator] == true) return null;
  _presenting[navigator] = true;
  try {
    return await withPresenterWindow(present);
  } finally {
    _presenting[navigator] = null;
  }
}

Future<void> _reportPlayback(
  Future<void> Function(PlaybackReport report)? callback,
  RehearsalRun run, {
  required bool completed,
}) async {
  if (callback == null) return;
  try {
    await callback(
      PlaybackReport(
        run: run,
        lastSlideId: run.perSlide.isEmpty ? null : run.perSlide.last.slideId,
        completed: completed,
      ),
    ).timeout(const Duration(seconds: 2));
  } on TimeoutException {
    logWarning(
      'FullscreenPresenter: voortgangsrapport duurt te lang; sluiten gaat door',
    );
  }
}

@visibleForTesting
bool shouldUseDualScreen({
  required bool isDesktopNative,
  required int displayCount,
}) {
  return isDesktopNative && displayCount >= 2;
}

@visibleForTesting
bool autoAdvanceWaitsForMedia(Slide slide) {
  final autoplayVideo =
      slide.type == SlideType.video &&
      slide.videoPath.isNotEmpty &&
      slide.videoAutoplay;
  final autoplayAudio = slide.audioPath.isNotEmpty && slide.audioAutoplay;
  return autoplayVideo || autoplayAudio;
}

/// Cijfer (gewoon of numpad) → karakter, of null bij andere toetsen.
/// Top-level zodat de toets-afhandeling in een `part`-bestand erbij kan.
final Map<LogicalKeyboardKey, String> _digits = {
  LogicalKeyboardKey.digit0: '0',
  LogicalKeyboardKey.digit1: '1',
  LogicalKeyboardKey.digit2: '2',
  LogicalKeyboardKey.digit3: '3',
  LogicalKeyboardKey.digit4: '4',
  LogicalKeyboardKey.digit5: '5',
  LogicalKeyboardKey.digit6: '6',
  LogicalKeyboardKey.digit7: '7',
  LogicalKeyboardKey.digit8: '8',
  LogicalKeyboardKey.digit9: '9',
  LogicalKeyboardKey.numpad0: '0',
  LogicalKeyboardKey.numpad1: '1',
  LogicalKeyboardKey.numpad2: '2',
  LogicalKeyboardKey.numpad3: '3',
  LogicalKeyboardKey.numpad4: '4',
  LogicalKeyboardKey.numpad5: '5',
  LogicalKeyboardKey.numpad6: '6',
  LogicalKeyboardKey.numpad7: '7',
  LogicalKeyboardKey.numpad8: '8',
  LogicalKeyboardKey.numpad9: '9',
};

Future<bool> _wakeLockEnabled() async {
  try {
    return await WakelockPlus.enabled;
  } catch (e) {
    logWarning('fullscreen_presenter._wakeLockEnabled: query failed', e);
    return false;
  }
}

Future<void> _enableWakeLock() async {
  try {
    await WakelockPlus.enable();
  } catch (e) {
    logWarning('fullscreen_presenter._enableWakeLock: enable failed', e);
    // Best-effort: unsupported platforms should not interrupt presenting.
  }
}

Future<void> _restoreWakeLock(bool enabledBeforePresentation) async {
  try {
    if (enabledBeforePresentation) {
      await WakelockPlus.enable();
    } else {
      await WakelockPlus.disable();
    }
  } catch (e) {
    logWarning('fullscreen_presenter._restoreWakeLock: restore failed', e);
    // Best-effort cleanup.
  }
}

// ── Kleine helpers ───────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: AppTheme.gray500,
        fontSize: 10,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  /// "Live"-staat (microfoon-doorvoer): opvallend rood, want een lopende
  /// doorvoer moet in één blik zichtbaar zijn — stille magie is hier
  /// onbetrouwbaarheid.
  final bool active;
  const _NavButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: active
          ? AppTheme.danger500
          : (enabled ? PresenterPalette.surface : PresenterPalette.bg),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 44,
          height: 36,
          child: Icon(
            icon,
            color: active
                ? Colors.white
                : (enabled ? PresenterPalette.text : PresenterPalette.surface4),
            size: 24,
          ),
        ),
      ),
    );
  }
}

/// Vervang de dia op [index] en gooi de gecachte splitsingsindeling weg.
///
/// Die tweede helft is het punt: een dia die tijdens het presenteren verandert
/// (een aangevinkt vakje, een ingevulde tabelcel) kan anders blijven hangen in
/// de lay-out die vóór de wijziging is uitgerekend. Woont hier en niet in de
/// bibliotheekkop omdat alleen de onderdelen hem gebruiken.
void _replaceSlide(List<Slide> slides, int index, Slide replacement) {
  slides[index] = replacement;
  invalidateSplitRunLayout(slides);
}
