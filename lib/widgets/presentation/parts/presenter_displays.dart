// Part of the fullscreen_presenter library — see ../fullscreen_presenter.dart.
// Split out for navigability; all imports live in the main library file.
part of '../fullscreen_presenter.dart';

/// A native fullscreen move may report true, then false, then true. Escape
/// still exits normally outside that bounded transition.
class _DisplayTransitionGuard {
  DateTime? _until;
  bool _sawExit = false;
  bool switching = false;

  void arm() {
    _sawExit = false;
    _until = DateTime.now().add(const Duration(seconds: 15));
  }

  bool ignoresFullscreenLoss(bool fullscreen) {
    final until = _until;
    // Sway can drop presenter fullscreen as soon as the audience takes
    // its workspace, while cover() is still pending and before arm().
    if (until == null || !DateTime.now().isBefore(until)) return switching;
    if (!fullscreen) {
      _sawExit = true;
      return true;
    }
    if (_sawExit) _until = null;
    return false;
  }
}

Future<void> _movePresenterToDisplay(
  _FullscreenPresenterState state,
  DisplaySnapshot snapshot,
  DisplayInfo target,
) async {
  if (!snapshot.canPresentAudience || state._displayGuard.switching) return;
  state._displayGuard.switching = true;
  final previous = snapshot.presenter!;
  final audience = state.widget.audience;
  final originalAudienceId = audience?.displayId;
  try {
    // Leave the main fullscreen Space untouched if the audience cannot move.
    if (audience != null) {
      await audience.cover(snapshot, presenter: target);
    }
    if (!state.mounted || state._exiting) {
      throw StateError('Presenter closed during display move');
    }
    state._displayGuard.arm();
    await moveToDisplay(
      target,
      previous: previous,
      isCancelled: () => !state.mounted || state._exiting,
    );
    if (state.mounted) {
      state._rebuild(() {
        state._displays = snapshot.displays;
      });
    }
  } catch (e) {
    if (state._exiting || !state.mounted) return;
    try {
      if (audience != null) {
        final live = await captureDisplaySnapshot();
        if (!state.mounted || state._exiting) return;
        final original = live.find(previous.nativeId);
        final originalAudience = live.find(originalAudienceId);
        if (original == null || originalAudience == null) {
          throw StateError('Original display disappeared');
        }
        await audience.cover(
          live,
          presenter: original,
          target: originalAudience,
        );
      }
    } catch (restoreError) {
      logWarning(
        '_FullscreenPresenterState: audience restore failed',
        restoreError,
      );
      // Na de eerste verplaatsing kan het publieksvenster nog boven de
      // bediening liggen. Sluit het ook als de projector intussen weg is.
      if (state.mounted && !state._exiting) {
        state._audienceSync.disconnected();
      }
      await audience?.close();
    }
    logError('_FullscreenPresenterState._moveToDisplay: failed', e);
    if (state.mounted && !state._exiting) {
      _showDisplayNotice(
        state.context,
        state.context.l10n.d(
          'De schermen zijn niet gewisseld. De notities staan nog hier.',
        ),
      );
    }
  } finally {
    state._displayGuard.switching = false;
  }
}

// Laat ruimte voor de knoppen, ook als de bedieningsbalk twee regels beslaat.
void _showDisplayNotice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: CopyableMessage(message),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 128),
    ),
  );
}

extension _PresenterDisplays on _FullscreenPresenterState {
  Future<void> _loadDisplays() async {
    if (!widget.useNativeFullscreen) return;
    final snapshot = await captureDisplaySnapshot();
    if (!mounted || _exiting) return;
    _rebuild(
      () => _displays = snapshot.canPresentAudience
          ? snapshot.displays
          : const [],
    );
  }

  Future<void> _cycleDisplay() async {
    if (!widget.useNativeFullscreen || _displayGuard.switching) return;
    noteWork('presentatie: scherm wisselen');
    final snapshot = await captureDisplaySnapshot();
    if (!mounted || _exiting || _displayGuard.switching) return;
    _rebuild(
      () => _displays = snapshot.canPresentAudience
          ? snapshot.displays
          : const [],
    );
    final target = snapshot.next();
    if (target == null) return;
    _onLaserMove(null);
    await _movePresenterToDisplay(this, snapshot, target);
  }
}
