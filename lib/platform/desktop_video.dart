import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';

Future<void>? _registration;

/// Each presentation window runs main in its own engine. Windows' federated
/// video_player_win backend registers automatically; Linux needs this adapter.
Future<void> registerDesktopVideo() async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.linux) {
    await (_registration ??= _registerLinuxVideo());
  }
}

Future<void> _registerLinuxVideo() async {
  const channel = MethodChannel('com.alexmercerind/media_kit_video');
  final library = await channel.invokeMethod<String>('Runtime.Check');
  if (library == null) {
    throw StateError('The Linux video plugin did not identify libmpv.');
  }
  MediaKit.ensureInitialized(libmpv: library);
  VideoPlayerMediaKit.ensureInitialized(linux: true);
}
