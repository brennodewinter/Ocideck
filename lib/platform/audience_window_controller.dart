import 'package:desktop_multi_window/desktop_multi_window.dart';

/// De venstercommando's die de presentator op het publieksvenster uitvoert.
///
/// Op Linux is het publieksvenster een tweede venster in hetzelfde
/// proces en delegeert [InProcessAudienceController] naar [WindowController].
/// Op Windows en macOS is het een kindproces (#3648, #3653):
/// `SocketAudienceController` uit `beamer_link_io.dart` stuurt dezelfde
/// commando's over de socketlink, waar het kind ze op zijn eigen venster
/// laat uitvoeren.
abstract class AudienceWindowController {
  String get windowId;

  /// False zodra de verbinding met het publieksvenster dood is — bij het
  /// kindproces betekent dat: het proces is weg (gesloten én gecrasht).
  bool get isGone => false;

  Future<void> show();
  Future<void> hide();
  Future<void> close();

  /// Maakt het venster randloos schermvullend op het scherm dat de presentator
  /// níét heeft. Identiteiten komen uit één [DisplaySnapshot]; een schermindex
  /// gaat bewust niet mee — die grens bewaakt `display_access_invariant_test`
  /// (#3216).
  Future<void> coverScreen({
    bool external = true,
    String? presenterDisplay,
    String? targetDisplay,
  });
}

/// De in-process variant: een platte delegatie naar [WindowController].
class InProcessAudienceController implements AudienceWindowController {
  InProcessAudienceController(this.inner);

  final WindowController inner;

  @override
  String get windowId => inner.windowId;

  @override
  bool get isGone => false;

  @override
  Future<void> show() => inner.show();

  @override
  Future<void> hide() => inner.hide();

  @override
  Future<void> close() => inner.close();

  @override
  Future<void> coverScreen({
    bool external = true,
    String? presenterDisplay,
    String? targetDisplay,
  }) => inner.coverScreen(
    external: external,
    presenterDisplay: presenterDisplay,
    targetDisplay: targetDisplay,
  );
}
