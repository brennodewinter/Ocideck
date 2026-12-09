@Timeout(Duration(minutes: 3))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _processWatchdog = Duration(minutes: 2);

/// De tijdslimiet geldt voor proces én pijpen: een kind kan stderr nog openhouden
/// nadat bash zelf is geëindigd (#3064).
Future<({int code, String stderr})> _boundedProcessOutput(
  Process process, {
  Duration timeout = _processWatchdog,
  void Function(String)? onStdoutLine,
}) async {
  final stderr = StringBuffer();
  final stdoutClosed = Completer<void>();
  final stderrClosed = Completer<void>();
  final stdoutSubscription = process.stdout
      .transform(const SystemEncoding().decoder)
      .transform(const LineSplitter())
      .listen(
        onStdoutLine,
        onDone: stdoutClosed.complete,
        onError: stdoutClosed.completeError,
      );
  final stderrSubscription = process.stderr
      .transform(const SystemEncoding().decoder)
      .listen(
        stderr.write,
        onDone: stderrClosed.complete,
        onError: stderrClosed.completeError,
      );
  try {
    final results =
        await Future.wait<int>([
          process.exitCode,
          stdoutClosed.future.then((_) => 0),
          stderrClosed.future.then((_) => 0),
        ]).timeout(
          timeout,
          onTimeout: () => throw TimeoutException(
            'Proces of uitvoerpijpen niet op tijd afgerond. Opgevangen stderr: $stderr',
            timeout,
          ),
        );
    return (code: results.first, stderr: stderr.toString());
  } finally {
    process.kill(ProcessSignal.sigkill);
    await stdoutSubscription.cancel();
    await stderrSubscription.cancel();
  }
}

Future<({int code, String stderr})> _interruptWhenReady(
  Process process,
  void Function(String) interrupt,
) async {
  const marker = 'test-ready:';
  final ready = Completer<String>();
  final output = _boundedProcessOutput(
    process,
    onStdoutLine: (line) {
      if (line.startsWith(marker) && !ready.isCompleted) {
        ready.complete(line.substring(marker.length));
      }
    },
  );
  final details = await Future.any<String>([
    ready.future,
    output.then(
      (result) => throw StateError(
        'Proces eindigde vóór het gereedheidssignaal (${result.code}): ${result.stderr}',
      ),
    ),
  ]);
  interrupt(details);
  return output;
}

/// Regressie voor #2298: SIGINT/SIGTERM moeten dezelfde veilige afbreking
/// doorlopen als een commandofout.
///
/// De ERR-trap dekt alleen falende commando's — een signaal bereikt hem niet.
/// Een Ctrl-C na `git checkout -b release/vX.Y.Z` liet de lokale releasebranch
/// mét versiebump staan, waarna een verse run terecht weigerde terwijl --resume
/// niets op origin vond. En bij sign_release.sh bleef een geschreven maar nog
/// niet geverifieerde .minisig liggen.
void main() {
  const script = 'scripts/release_auto.sh';
  const signScript = 'scripts/sign_release.sh';
  final skipOnWindows = Platform.isWindows
      ? 'signaaltests draaien alleen op macOS/Linux'
      : null;

  String allFunctionDefinitions() {
    final lines = File(script).readAsStringSync().split('\n');
    final out = <String>[];
    final open = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*\(\)\s*\{');
    for (var i = 0; i < lines.length; i++) {
      if (!open.hasMatch(lines[i])) continue;
      for (; i < lines.length; i++) {
        out.add(lines[i]);
        if (RegExp(r'^\}\s*$').hasMatch(lines[i])) break;
      }
    }
    return out.join('\n');
  }

  // De echte trap-regels uit het script — zo dekt deze test ook wát er
  // geïnstalleerd is, niet alleen de functies die eronder hangen.
  String trapLines() => File(
    script,
  ).readAsLinesSync().where((l) => l.startsWith("trap 'on_")).join('\n');

  Directory realRepo() {
    final repo = Directory.systemTemp.createTempSync('ocideck-sig-repo-');
    addTearDown(() => repo.deleteSync(recursive: true));
    for (final args in [
      ['init', '-b', 'main', '--quiet'],
      ['config', 'user.email', 't@t'],
      ['config', 'user.name', 't'],
      ['commit', '--allow-empty', '-m', 'init', '--quiet'],
      ['remote', 'add', 'origin', '.'],
    ]) {
      final r = Process.runSync('git', args, workingDirectory: repo.path);
      expect(r.exitCode, 0, reason: 'git ${args.join(' ')}: ${r.stderr}');
    }
    return repo;
  }

  /// Draait de release-functies in een échte git-repo: de branch is aangemaakt
  /// (BRANCH_OWNED=1) en de shell meldt zich gereed. Een builtin wacht
  /// vervolgens op stdin zodat de trap direct op het signaal reageert.
  Future<({int code, String stderr})> runInterruptedRelease({
    required ProcessSignal signal,
    required Directory repo,
    String extra = '',
  }) async {
    final dir = Directory.systemTemp.createTempSync('ocideck-sig-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final harness = File('${dir.path}/harness.sh')
      ..writeAsStringSync('''
set -uo pipefail
${allFunctionDefinitions()}
${trapLines()}
# De extractor neemt ook top-level regels uit het script mee (o.a. BRANCH="") —
# de assignments moeten dus ná de extractie staan om te blijven staan.
TAG=v9.9.9
NEW_VERSION=9.9.9
BRANCH=release/v9.9.9
START_BRANCH=main
TAG_PUSHED=0
TAG_UNCERTAIN=0
BRANCH_PUSHED=0
BRANCH_OWNED=0
CLEANUP_BACK=
STEP="make check-release"
ROOT_DIR=${Directory.current.path}
RELEASE_BASE_URL=https://releases.invalid/download
TOKEN=test-token
cd "${repo.path}" || exit 99
git checkout -b "\$BRANCH" --quiet || exit 98
BRANCH_OWNED=1
$extra
printf 'test-ready:\n'
IFS= read -r _
''');
    final proc = await Process.start('bash', [harness.path]);
    addTearDown(() => proc.kill(ProcessSignal.sigkill));
    return _interruptWhenReady(proc, (_) {
      expect(proc.kill(signal), isTrue);
    });
  }

  test(
    'SIGTERM na branchcreatie ruimt de lokale releasebranch op (exit 143)',
    () async {
      final repo = realRepo();
      final r = await runInterruptedRelease(
        signal: ProcessSignal.sigterm,
        repo: repo,
      );
      expect(r.code, 143, reason: r.stderr);
      expect(r.stderr, contains('onderbroken door SIGTERM'));
      expect(r.stderr, contains('draai het script opnieuw'));
      expect(
        Process.runSync('git', [
          'rev-parse',
          '-q',
          '--verify',
          'refs/heads/release/v9.9.9',
        ], workingDirectory: repo.path).exitCode,
        isNot(0),
        reason: 'de releasebranch had opgeruimd moeten zijn.\n${r.stderr}',
      );
      expect(
        Process.runSync('git', [
          'branch',
          '--show-current',
        ], workingDirectory: repo.path).stdout,
        contains('main'),
        reason: r.stderr,
      );
    },
    skip: skipOnWindows,
  );

  test('SIGINT na branchcreatie ruimt op en eindigt met 130', () async {
    final repo = realRepo();
    final r = await runInterruptedRelease(
      signal: ProcessSignal.sigint,
      repo: repo,
    );
    expect(r.code, 130, reason: r.stderr);
    expect(r.stderr, contains('onderbroken door SIGINT'));
    expect(
      Process.runSync('git', [
        'rev-parse',
        '-q',
        '--verify',
        'refs/heads/release/v9.9.9',
      ], workingDirectory: repo.path).exitCode,
      isNot(0),
      reason: r.stderr,
    );
  }, skip: skipOnWindows);

  test('een signaal tijdens een onzekere tagpush draait niets terug', () async {
    final repo = realRepo();
    final r = await runInterruptedRelease(
      signal: ProcessSignal.sigterm,
      repo: repo,
      extra: 'TAG_UNCERTAIN=1',
    );
    expect(r.code, 143, reason: r.stderr);
    expect(r.stderr, contains('onzeker'));
    expect(r.stderr, contains('--status'));
    expect(
      Process.runSync('git', [
        'rev-parse',
        '-q',
        '--verify',
        'refs/heads/release/v9.9.9',
      ], workingDirectory: repo.path).exitCode,
      0,
      reason:
          'bij een onzekere tagpush blijft de branch bewust staan.'
          '\n${r.stderr}',
    );
  }, skip: skipOnWindows);

  test(
    'sign_release.sh verwijdert een ongeverifieerde .minisig bij SIGTERM',
    () async {
      final dir = Directory.systemTemp.createTempSync('ocideck-signsig-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final bin = Directory('${dir.path}/bin')..createSync();
      // Fake minisign: -Sm schrijft de handtekening en blijft dan hangen. Het
      // kind meldt zijn PID. Een echte Ctrl-C raakt de hele procesgroep.
      // De test stuurt het signaal daarom naar de shell en het wachtende kind.
      File('${bin.path}/minisign').writeAsStringSync('''
#!/usr/bin/env bash
case "\$1" in
  -Sm)
    [[ "\$3" == -x && "\$4" == "\$2.minisig" ]] || exit 2
    printf 'sig\\n' >"\$4"
    printf 'test-ready:%s\\n' "\$\$"
    IFS= read -r _
    ;;
  -Vm) exit 0 ;;
  *) exit 1 ;;
esac
''');
      Process.runSync('chmod', ['+x', '${bin.path}/minisign']);
      final sums = File('${dir.path}/SHA256SUMS');
      sums.writeAsStringSync('deadbeef  ./x\n');
      File('${dir.path}/minisign.pub').writeAsStringSync('pub\n');
      File('${dir.path}/key').writeAsStringSync('priv\n');
      final proc = await Process.start(
        'bash',
        [File(signScript).absolute.path, sums.path],
        environment: {
          'PATH': '${bin.path}:${Platform.environment['PATH'] ?? ''}',
          'OCIDECK_RELEASE_KEY': '${dir.path}/key',
          'OCIDECK_RELEASE_PUBKEY': '${dir.path}/minisign.pub',
        },
      );
      final sig = File('${sums.path}.minisig');
      addTearDown(() => proc.kill(ProcessSignal.sigkill));
      final result = await _interruptWhenReady(proc, (pid) {
        final childPid = int.parse(pid);
        final signaturePresent = sig.existsSync();
        final parentSignalled = proc.kill(ProcessSignal.sigterm);
        final childSignalled = Process.killPid(childPid, ProcessSignal.sigterm);
        expect(signaturePresent, isTrue);
        expect(parentSignalled, isTrue);
        expect(childSignalled, isTrue);
      });
      final code = result.code;
      final stderr = result.stderr;
      expect(code, 143, reason: stderr);
      expect(
        sig.existsSync(),
        isFalse,
        reason:
            'een ongeverifieerde handtekening mag niet blijven liggen.\n$stderr',
      );
      expect(stderr, contains('verwijderd'));
    },
    skip: skipOnWindows,
  );

  test(
    'stderr van een achtergebleven kind valt ook onder de tijdslimiet',
    () async {
      final dir = Directory.systemTemp.createTempSync('ocideck-sig-pipe-');
      final childPid = File('${dir.path}/child.pid');
      final hold = '${dir.path}/hold';
      final fifo = Process.runSync('mkfifo', [hold]);
      expect(fifo.exitCode, 0, reason: fifo.stderr.toString());
      final proc = await Process.start('bash', [
        '-c',
        'cat "$hold" >/dev/null & echo \$! >"${childPid.path}"; printf "shell klaar" >&2; exit 0',
      ]);
      try {
        expect(await proc.exitCode.timeout(_processWatchdog), 0);
        expect(childPid.existsSync(), isTrue);
        await expectLater(
          _boundedProcessOutput(
            proc,
            timeout: const Duration(milliseconds: 250),
          ),
          throwsA(
            isA<TimeoutException>().having(
              (error) => error.message,
              'opgevangen stderr',
              contains('shell klaar'),
            ),
          ),
        );
      } finally {
        proc.kill(ProcessSignal.sigkill);
        if (childPid.existsSync()) {
          Process.killPid(
            int.parse(childPid.readAsStringSync().trim()),
            ProcessSignal.sigkill,
          );
        }
        dir.deleteSync(recursive: true);
      }
    },
    skip: skipOnWindows,
  );

  test('de scripts installeren de signaaltraps echt', () {
    final src = File(script).readAsStringSync();
    expect(src, contains("trap 'on_sig INT' INT"));
    expect(src, contains("trap 'on_sig TERM' TERM"));
    final signSrc = File(signScript).readAsStringSync();
    expect(signSrc, contains("trap 'sig_cleanup INT' INT"));
    expect(signSrc, contains("trap 'sig_cleanup TERM' TERM"));
    // Na een geverifieerde handtekening ruimt een signaal niets meer op.
    expect(signSrc, contains('trap - ERR INT TERM'));
  });
}
