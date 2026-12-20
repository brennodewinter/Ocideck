// Shared real-window smoke scenario. The host runs this in two app processes.
import 'dart:async';
import 'dart:ffi';
import 'dart:ui' show FrameTiming;

// ignore: depend_on_referenced_packages
import 'package:ffi/ffi.dart';
import 'package:nativeapi/nativeapi.dart';

import 'dart:io';

import 'package:flutter/widgets.dart' show AppLifecycleState, runApp;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ocideck/app.dart';
import 'package:ocideck/models/slide.dart';
import 'package:ocideck/platform/native_window.dart';
import 'package:ocideck/services/diagnostics/diagnostics.dart';
import 'package:ocideck/services/diagnostics/ui_stall_watch.dart';
import 'package:ocideck/services/secret_store.dart';
import 'package:ocideck/state/deck_provider.dart';
import 'package:ocideck/state/tabs_provider.dart';
import 'package:ocideck/utils/log.dart' show noteWork;
import 'package:ocideck/widgets/app_shell.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../test_driver/desktop_recovery_plan.dart';
import '../test_driver/desktop_smoke_process.dart';
import '../test/support/pump_until.dart';
import 'support/desktop_recovery_scenario.dart';
import 'support/desktop_smoke_paths.dart';
import 'support/desktop_roundtrip_scenario.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  SecretStore.configureDevelopmentStorage();
  late ProviderContainer container;
  late String rootPath;
  late String phaseName;
  late int nativeWindowId;
  int Function()? sendDesktopQuit;
  testWidgets('open, add, save, close and reopen in native app processes', (
    tester,
  ) async {
    final root = Platform.environment['DESKTOP_SMOKE_ROOT'] ?? '';
    expect(
      p.isAbsolute(root),
      isTrue,
      reason: 'Use tool/run_desktop_smoke.dart',
    );
    final phase = File(p.join(root, 'phase.txt')).readAsStringSync().trim();
    rootPath = root;
    phaseName = phase;
    final recovery = nativeRecoveryPhases.contains(phase);
    final support = recovery ? recoveryAppSupport(root, phase) : root;
    PathProviderPlatform.instance = DesktopSmokePaths(support);
    await Diagnostics.start(
      name: recovery ? 'journey-recovery' : 'journey-$phase',
    );
    SharedPreferences.setMockInitialValues({
      'app_consent_accepted': true,
      'languageCode': 'nl',
    });

    if (Platform.isMacOS) {
      final library = DynamicLibrary.open(p.join(root, 'quit-probe.dylib'));
      sendDesktopQuit = library
          .lookupFunction<Int32 Function(), int Function()>(
            'ocideck_smoke_cmd_q',
          );
      final registerExit = library
          .lookupFunction<
            Void Function(Pointer<Utf8>),
            void Function(Pointer<Utf8>)
          >('ocideck_smoke_record_clean_exit');
      final marker = p.join(root, 'clean-exit-$phase.txt').toNativeUtf8();
      try {
        registerExit(marker);
      } finally {
        calloc.free(marker);
      }
    } else if (Platform.isLinux) {
      final library = DynamicLibrary.open(p.join(root, 'quit-probe.so'));
      sendDesktopQuit = library
          .lookupFunction<Int32 Function(), int Function()>(
            'ocideck_smoke_gtk_close',
          );
    }
    await configureNativeWindow();
    if (!Platform.isLinux) {
      expect(
        WindowManager.instance.hasWillCloseHook(),
        isTrue,
        reason: 'The native close guard must exist before the first app frame',
      );
    }
    final roundtrip =
        Platform.environment['DESKTOP_SMOKE_SCENARIO'] == 'roundtrip';
    container = ProviderContainer(
      overrides: [
        if (roundtrip)
          fileServiceProvider.overrideWithValue(
            roundtripFileService(root, phase),
          ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const OciDeckApp(),
      ),
    );
    await tester.pumpAndSettle();
    await binding.waitUntilFirstFrameRasterized.timeout(
      const Duration(seconds: 30),
    );
    final nativeWindow = WindowManager.instance.getCurrent();
    expect(nativeWindow, isNotNull, reason: 'The app must own a real window');
    nativeWindowId = nativeWindow!.id;
    expect(find.byType(AppShell), findsOneWidget);
    if (Platform.isLinux) {
      expect(
        hasAppExitHandler,
        isTrue,
        reason: 'GTK needs the shell exit guard',
      );
    }
    Diagnostics.firstFrameShown();
    if (phase == 'write' &&
        Platform.environment['OCIDECK_APP_JOURNEY_INJECT_STALL'] == '1') {
      await _injectStallForGateVerification();
    }
    final Map<String, Object?> result;
    if (recovery) {
      result = await runNativeRecoveryScenario(
        tester,
        container,
        root,
        support,
        phase,
      );
    } else if (roundtrip) {
      result = await runNativeRoundtripScenario(
        tester,
        container,
        root,
        phase,
        sendMacosQuit: Platform.isMacOS ? sendDesktopQuit : null,
      );
    } else {
      result = await _basicScenario(
        tester,
        container,
        root,
        phase,
        sendDesktopQuit,
      );
    }
    binding.reportData = {
      'phase': phase,
      'pid': pid,
      if (Platform.isWindows)
        'process_creation_time': windowsCurrentProcessCreationTime(),
      'platform': Platform.operatingSystem,
      ...result,
      'ready_to_close': true,
    };
  }, timeout: const Timeout(Duration(minutes: 3)));

  tearDownAll(() async {
    if (binding.reportData?['ready_to_close'] != true ||
        isForcedExitPhase(phaseName)) {
      return;
    }
    // Widget tests unmount their tree before reporting success. Restore the
    // real shell around the SAME live state so the driver's later native quit
    // still traverses production cleanup. The driver has not requested it yet.
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
    runApp(
      UncontrolledProviderScope(
        container: container,
        child: const OciDeckApp(),
      ),
    );
    await binding.endOfFrame.timeout(const Duration(seconds: 5));
    if (Platform.isLinux) await _waitForRestoredRaster(binding);
    Zone.root.run(() {
      final request = File(p.join(rootPath, 'close-$phaseName.request'));
      Timer.periodic(const Duration(milliseconds: 50), (timer) {
        if (!request.existsSync()) return;
        timer.cancel();
        final sendQuit = sendDesktopQuit;
        if (sendQuit != null) {
          if (sendQuit() != 1) {
            throw StateError('The desktop close request was not accepted');
          }
        } else {
          WindowManager.instance.handleWillClose(nativeWindowId);
        }
      });
    });
  });
}

// endOfFrame only confirms submission. Request another vsync after restoring
// the shell and ignore timing batches for earlier frames.
Future<void> _waitForRestoredRaster(
  IntegrationTestWidgetsFlutterBinding binding,
) async {
  final rendered = Completer<FrameTiming>();
  int? target;
  void reported(List<FrameTiming> timings) {
    final requested = target;
    if (requested == null || rendered.isCompleted) return;
    for (final timing in timings) {
      if (timing.frameNumber >= requested) {
        rendered.complete(timing);
        return;
      }
    }
  }

  binding.addTimingsCallback(reported);
  try {
    binding.scheduleFrameCallback((_) {
      target = binding.platformDispatcher.frameData.frameNumber;
    });
    final frame = await rendered.future.timeout(const Duration(seconds: 30));
    final size = binding.platformDispatcher.views.first.physicalSize;
    stderr.writeln(
      'Linux close: pid=$pid requested=$target raster=${frame.frameNumber} '
      'raster_us=${frame.rasterDuration.inMicroseconds} '
      'size=${size.width}x${size.height}',
    );
  } finally {
    binding.removeTimingsCallback(reported);
  }
}

Future<Map<String, Object?>> _basicScenario(
  WidgetTester tester,
  ProviderContainer container,
  String root,
  String phase,
  int Function()? sendQuit,
) async {
  final tabs = container.read(tabsProvider.notifier);
  final file = File(p.join(root, 'journey.md'));
  expect(await tabs.openFileByPath(file.path), OpenResult.opened);
  await tester.pumpAndSettle();
  final deck = container.read(tabsProvider).current!.deckNotifier;
  expect(deck.currentState.isDirty, isFalse);
  if (phase == 'write') {
    expect(deck.currentState.deck!.slides, hasLength(1));
    deck.addSlide(SlideType.bullets);
    deck.updateSlide(
      1,
      deck.currentState.deck!.slides[1].copyWith(
        title: 'Native lifecycle probe',
        bullets: ['Saved across app processes'],
      ),
    );
    await tester.pumpAndSettle();
    expect(deck.currentState.isDirty, isTrue);
    expect(find.text('Native lifecycle probe'), findsWidgets);
    if (sendQuit != null) {
      expect(
        sendQuit(),
        1,
        reason: 'The desktop must accept the close request',
      );
      final dialog = find.text('Niet-opgeslagen wijzigingen');
      await pumpUntil(
        tester,
        () => dialog.evaluate().isNotEmpty,
        reason: 'The desktop close request must show the unsaved work dialog',
      );
      expect(dialog, findsOneWidget);
      await tester.tap(find.text('Annuleren'));
      await tester.pumpAndSettle();
      expect(find.text('Niet-opgeslagen wijzigingen'), findsNothing);
      expect(deck.currentState.isDirty, isTrue);
      expect(deck.currentState.deck!.slides, hasLength(2));
    }
    expect(await deck.save(), isTrue);
    await tester.pumpAndSettle();
    expect(deck.currentState.isDirty, isFalse);
    expect(file.readAsStringSync(), contains('Saved across app processes'));
  } else {
    expect(phase, 'reopen');
    expect(deck.currentState.deck!.slides, hasLength(2));
    expect(deck.currentState.deck!.slides[1].title, 'Native lifecycle probe');
    expect(find.text('Native lifecycle probe'), findsWidgets);
    expect(deck.currentState.deck!.slides[1].bullets, [
      'Saved across app processes',
    ]);
    expect(deck.currentState.isDirty, isFalse);
  }
  return {
    'slides': deck.currentState.deck!.slides.length,
    'dirty': deck.currentState.isDirty,
    'cmd_q_guard': Platform.isMacOS && phase == 'write',
    'gtk_close_guard': Platform.isLinux && phase == 'write',
  };
}

Future<void> _injectStallForGateVerification() async {
  // The negative control also has to run on a background CI desktop.
  final watch = UiStallWatch(lifecycle: () => AppLifecycleState.resumed)
    ..start();
  try {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    noteWork('app-reis-negatieve-controle');
    final blocked = Stopwatch()..start();
    while (blocked.elapsedMilliseconds < 1000) {}
    await Future<void>.delayed(const Duration(milliseconds: 300));
  } finally {
    watch.stop();
  }
}
