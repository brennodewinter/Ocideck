import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../platform/native_window.dart';

/// Verbindt Flutter-afsluitverzoeken op macOS en Linux met de sluitbewaking.
/// GTK stuurt ook de sluitknop van het hoofdvenster via deze route.
AppLifecycleListener? installDesktopExitGuard(void Function() onWillClose) {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.macOS &&
          defaultTargetPlatform != TargetPlatform.linux)) {
    return null;
  }
  setAppExitHandler(onWillClose);
  return AppLifecycleListener(onExitRequested: respondToAppExitRequest);
}
