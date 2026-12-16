import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nativeapi/nativeapi.dart' show Window;
import 'package:ocideck/platform/presenter_fullscreen_io.dart';
import 'package:ocideck/widgets/presentation/display_info_io.dart';

class _Window extends Fake implements Window {
  _Window(this.bounds);

  @override
  final Rect bounds;

  @override
  bool isFullScreen = false;

  bool disposed = false;

  @override
  void dispose() => disposed = true;
}

void main() {
  late _Window editor;
  late _Window audience;
  _Window? active;

  setUp(() {
    editor = _Window(const Rect.fromLTWH(0, 0, 1200, 800));
    audience = _Window(const Rect.fromLTWH(1200, 0, 1800, 1000));
    active = editor;
    debugLinuxActiveWindow = () => active;
  });

  tearDown(() => debugLinuxActiveWindow = null);

  test('focus changes do not end dual presentation on Linux (#3688)', () async {
    await withPresenterWindow(() async {
      // Onder Openbox heeft het publiek al focus vóór de presentator start.
      active = audience;
      audience.isFullScreen = true;
      await setPresenterFullscreen(true);
      expect(editor.isFullScreen, isTrue);
      expect(getCurrentWindowCenter(), editor.bounds.center);
      expect(isPresenterFullscreen(), isTrue);
      active = editor;
      expect(isPresenterFullscreen(), isTrue);
      active = null;
      expect(isPresenterFullscreen(), isTrue);
      // Ook bij focus op de zaal moet de echte fullscreen-exit zichtbaar zijn.
      active = audience;
      editor.isFullScreen = false;
      expect(isPresenterFullscreen(), isFalse);
      editor.isFullScreen = true;
      await setPresenterFullscreen(false);
      expect(editor.isFullScreen, isFalse);
      expect(audience.isFullScreen, isTrue);
    });
    expect(editor.disposed, isTrue);
    expect(audience.disposed, isFalse);
    expect(currentPresenterWindow(), same(audience));
  });

  test('a cancelled start releases the window before a new session', () async {
    await expectLater(
      withPresenterWindow<void>(() async {
        await setPresenterFullscreen(true);
        active = audience;
        throw StateError('cancelled');
      }),
      throwsStateError,
    );
    expect(editor.isFullScreen, isFalse);
    expect(editor.disposed, isTrue);
    await withPresenterWindow(() async {
      active = null;
      expect(currentPresenterWindow(), same(audience));
    });
    expect(audience.disposed, isTrue);
  });

  test('missing editor never selects a newly focused audience', () async {
    active = null;
    await withPresenterWindow(() async {
      active = audience;
      await setPresenterFullscreen(true);
      expect(currentPresenterWindow(), isNull);
      expect(audience.isFullScreen, isFalse);
      expect(isPresenterFullscreen(), isFalse);
    });
  });
}
