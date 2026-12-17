"""Release admission contracts without a build, daemon or SDK installation."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from textwrap import dedent
import unittest

ROOT = Path(__file__).resolve().parents[1]
SHA = 'a' * 40
# The stubbed subprocesses finish in well under a second on a workstation, but
# the linux-serial CI runner executes this suite under heavy parallel load —
# bind them to that pace, not to local timings.
SCRIPT_TIMEOUT_S = 90


class ResourceToolchainTest(unittest.TestCase):
    def test_static_gate_uses_extra_runner_only_on_explicit_frozen_candidate(self):
        workflow = (ROOT / '.forgejo/workflows/static-gate.yml').read_text()
        self.assertIn('options: [docker, ocideck-release-check]\n        default: docker', workflow)
        route = ("github.event_name == 'workflow_dispatch' && github.repository == 'LibreKAT/Ocideck'"
                 " && startsWith(github.ref, 'refs/heads/codex/release-candidate-v')"
                 " && endsWith(github.ref, format('-{0}', github.sha))"
                 " && inputs.release_check == 'ocideck-release-check'")
        self.assertIn("runs-on: ${{ " + route + " && 'ocideck-release-check' || 'docker' }}", workflow)
        self.assertIn('persist-credentials: false', workflow)
        self.assertEqual(re.findall(r'^        run: (make .+)$', workflow, re.M),
                         ['make check-static', 'make check-registrations'])
        check = dedent(workflow.split('if: ${{ ' + route + ' }}\n        run: |\n', 1)[1]
                       .split('\n\n', 1)[0])
        with tempfile.TemporaryDirectory() as temporary:
            socket = Path(temporary) / 'docker.sock'
            memory = Path(temporary) / 'memory.max'
            memory.write_text('8589934592')
            check = check.replace('/var/run/docker.sock', '"$SOCKET"').replace(
                '/sys/fs/cgroup/memory.max', '"$LIMIT"')

            def verify(**changes):
                env = dict(os.environ, GITHUB_REF='refs/heads/codex/release-candidate-v1.2.3-' + SHA,
                           GITHUB_SHA=SHA, HEAD=SHA, CPUS='4', LIMIT=str(memory),
                           SOCKET=str(socket), SSH_AUTH_SOCK='')
                env.update(changes)
                script = 'git() { echo "$HEAD"; }\ngetconf() { echo "$CPUS"; }\n' + check
                return subprocess.run(['sh', '-ec', script], env=env, timeout=SCRIPT_TIMEOUT_S).returncode

            self.assertEqual(0, verify())
            for change in (dict(GITHUB_REF='refs/heads/main'), dict(GITHUB_SHA='b' * 40),
                           dict(HEAD='b' * 40), dict(CPUS='8'), dict(SSH_AUTH_SOCK='agent')):
                with self.subTest(change=change):
                    self.assertNotEqual(0, verify(**change))
            socket.touch()
            self.assertNotEqual(0, verify())
            socket.unlink()
            memory.write_text('max')
            self.assertNotEqual(0, verify())

    def test_only_release_shards_use_linux_suite_driver(self):
        workflow = (ROOT / '.forgejo/workflows/linux-gate.yml').read_text()
        gate = dedent(workflow.split('- name: De poort\n        run: |\n', 1)[1].split('\n\n', 1)[0])
        with tempfile.TemporaryDirectory() as temporary:
            binaries = Path(temporary)
            commands = {'chown': 'exit 0', 'runuser': "printf '%s\\n' \"$@\""}
            for name, body in commands.items():
                command = binaries / name
                command.write_text('#!/bin/sh\n' + body + '\n')
                command.chmod(0o700)
            for part in ('full', 'static', 'suite-0', 'suite-1', 'finishing'):
                with self.subTest(part=part):
                    result = subprocess.run(['bash', '-c', gate], check=True,
                        env=dict(os.environ, PATH=str(binaries) + os.pathsep + os.environ['PATH'],
                                 PUB_CACHE=temporary, GITHUB_WORKSPACE=temporary,
                                 RELEASE_GATE_PART=part,
                                 RELEASE_CANDIDATE='false' if part == 'full' else 'true'),
                        capture_output=True, text=True, timeout=SCRIPT_TIMEOUT_S)
                    self.assertNotIn('TEST_SHARD_FLAGS=', result.stdout)
                    if part.startswith('suite-'):
                        self.assertEqual(result.stdout.splitlines()[-3:],
                                         ['python3', 'scripts/linux_release_suite.py', part])
                    else:
                        self.assertNotIn('scripts/linux_release_suite.py', result.stdout)
                        self.assertIn('--file-reporter json:build/test-report.json', result.stdout)
        self.assertIn('fail-fast: false', workflow)

    def test_macos_clean_restores_locked_packages_before_build_checks(self):
        for reject_packages in (False, True):
            with self.subTest(reject_packages=reject_packages), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                binaries = root / 'bin'
                binaries.mkdir()
                (root / '.dart_tool').mkdir()
                (root / '.dart_tool/package_config.json').write_text('{}')
                commands = {
                    'uname': '#!/bin/sh\necho Darwin\n',
                    'git': '#!/bin/sh\ncase "$*" in *--git-path*) echo .git/ocideck-notary;; *) echo ' + SHA + ';; esac\n',
                    'security': '#!/bin/sh\necho "Developer ID Application: Brenno de Winter (AMT83P4B3L)"\n',
                    'python3': '#!/bin/sh\nexit 0\n',
                    'flutter': '''#!/bin/sh
case "$*" in
  clean) rm -rf .dart_tool;;
  'pub get --enforce-lockfile')
    [ "$REJECT_PACKAGES" = yes ] && exit 29
    mkdir .dart_tool
    echo '{}' > .dart_tool/package_config.json;;
  *) exit 98;;
esac
''',
                    'make': '''#!/bin/sh
[ "$*" = build-macos ] || exit 99
[ -f .dart_tool/package_config.json ] || exit 97
touch build-entered
exit 17
''',
                }
                for name in ('xcrun', 'codesign', 'ditto', 'otool', 'install_name_tool'):
                    commands[name] = '#!/bin/sh\nexit 0\n'
                for name, source in commands.items():
                    executable = binaries / name
                    executable.write_text(source)
                    executable.chmod(0o700)
                result = subprocess.run(['bash', str(ROOT / 'scripts/notarize_macos.sh'),
                    '--source-root', str(root)], env=dict(os.environ,
                    PATH=str(binaries) + os.pathsep + os.environ['PATH'],
                    REJECT_PACKAGES='yes' if reject_packages else 'no'),
                    capture_output=True, text=True, timeout=SCRIPT_TIMEOUT_S)
                self.assertEqual(result.returncode, 29 if reject_packages else 17,
                                 result.stdout + result.stderr)
                self.assertEqual((root / 'build-entered').exists(), not reject_packages)

    def test_pure_build_checks_do_not_start_native_hooks(self):
        targets = {
            'check-toolchain': ['--disable-dart-dev', 'tool/check_toolchain.dart'],
            'sbom-verify': ['--disable-dart-dev', 'tool/generate_sbom.dart', '--check'],
        }
        for target, arguments in targets.items():
            for rejected in (False, True):
                with self.subTest(target=target, rejected=rejected), tempfile.TemporaryDirectory() as directory:
                    root = Path(directory)
                    dart = root / 'dart'
                    dart.write_text('#!' + sys.executable + '\nimport os,sys\nfrom pathlib import Path\n'
                        'root=Path(os.environ["PROBE_ROOT"])\n'
                        'if sys.argv[1:2]==["run"]:\n (root/"native-hooks").touch();sys.exit(95)\n'
                        'assert sys.argv[1:]==' + repr(arguments) + '\n'
                        '(root/"probe-executed").touch()\n'
                        'sys.exit(23 if os.environ["REJECT_CHECK"]=="yes" else 0)\n')
                    dart.chmod(0o700)
                    result = subprocess.run(['make', '--no-print-directory', '-o', 'prune-hook-cache', target],
                        cwd=ROOT, env=dict(os.environ, PATH=str(root) + os.pathsep + os.environ['PATH'],
                            PROBE_ROOT=str(root), REJECT_CHECK='yes' if rejected else 'no'),
                        capture_output=True, text=True, timeout=SCRIPT_TIMEOUT_S)
                    self.assertFalse((root / 'native-hooks').exists(), result.stdout + result.stderr)
                    self.assertTrue((root / 'probe-executed').exists())
                    self.assertEqual(result.returncode == 0, not rejected)

    def test_wrong_live_sdk_stops_before_linux_build(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'bin').mkdir()
            (root / 'pubspec.yaml').write_text('version: 1.2.3+1\n')
            git = root / 'bin/git'
            git.write_text('#!/bin/sh\ncase "$1" in -c) printf "%s\\t%s\\n" "' + SHA
                           + '" "$8";; *) echo ' + SHA + ';; esac\n')
            git.chmod(0o700)
            make = root / 'bin/make'
            make.write_text('''#!/usr/bin/env python3
import json,os,sys
with open(os.environ['CALLS'], 'a') as f:
 f.write(json.dumps([sys.argv[1:], os.environ.get('CMAKE_BUILD_PARALLEL_LEVEL')])+'\\n')
if sys.argv[1]=='check-toolchain': sys.exit(1)
''')
            make.chmod(0o700)
            calls = root / 'calls'
            result = subprocess.run(['bash', str(ROOT / 'scripts/build_release_channel.sh'),
                'v1.2.3', SHA, 'codex/release-candidate-v1.2.3-' + SHA, 'linux-tar'],
                cwd=root, env=dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
                                   CALLS=str(calls)), capture_output=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual([json.loads(row) for row in calls.read_text().splitlines()],
                             [[['check-toolchain'], '2']])
            self.assertFalse((root / 'dist').exists())

    def test_both_linux_routes_limit_actual_direct_ninja_invocation(self):
        for nested in (False, True):
            with self.subTest(debian13=nested), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                (root / 'bin').mkdir()
                (root / 'pubspec.yaml').write_text('version: 1.2.3+1\n')
                (root / 'scripts').mkdir()
                import shutil
                shutil.copy(ROOT / 'scripts/run_release_linux_build.sh', root / 'scripts')
                binaries = {
                    'git': '#!/bin/sh\ncase "$1" in -c) printf "%s\\t%s\\n" "' + SHA
                           + '" "$8";; *) echo ' + SHA + ';; esac\n',
                    'dart': '#!/bin/sh\nexit 0\n',
                    'ninja': "#!/usr/bin/env python3\nimport json,os,sys\nopen(os.environ['CALLS'],'a').write(json.dumps(sys.argv[1:])+'\\n')\n",
                    'make': '''#!/bin/sh
[ "$1" = check-toolchain ] && exit 0
test -f .dart_tool/package_config.json || exit 19
ninja -C build install -j99
exit 17
''',
                    'flutter': '''#!/bin/sh
set -eu
if [ "$1" = pub ]; then
    test "$#" -eq 3
    test "$2" = get
    test "$3" = --enforce-lockfile
    test "${REJECT_PUB:-no}" = no || exit 29
    mkdir -p .dart_tool
    printf '{}' > .dart_tool/package_config.json
    exit 0
fi
[ "$1" = config ] && exit 0
test -f .dart_tool/package_config.json || exit 19
ninja -C build install -j99
exit 17
''',
                }
                for name, source in binaries.items():
                    executable = root / 'bin' / name
                    executable.write_text(source)
                    executable.chmod(0o700)
                calls = root / 'calls'
                environment = dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
                                   HOME=str(root), CALLS=str(calls))
                if nested:
                    command = ['bash', str(ROOT / 'scripts/debian13_builder/container-build.sh')]
                else:
                    command = ['bash', str(ROOT / 'scripts/build_release_channel.sh'), 'v1.2.3',
                               SHA, 'codex/release-candidate-v1.2.3-' + SHA, 'linux-tar']
                result = subprocess.run(command, cwd=root, env=environment, capture_output=True)
                self.assertEqual(result.returncode, 17, result.stderr)
                self.assertEqual(json.loads(calls.read_text()),
                                 ['-j2', '-C', 'build', 'install'])
                calls.unlink()
                result = subprocess.run(command, cwd=root, env=dict(environment, REJECT_PUB='yes'),
                                        capture_output=True)
                self.assertEqual(result.returncode, 29, result.stderr)
                self.assertFalse(calls.exists())
                # De wrapper verandert alleen zijn subprocess, niet het omringende PATH.
                subprocess.run(['ninja', '--version'], env=environment, check=True)
                self.assertEqual(json.loads(calls.read_text()), ['--version'])

    def test_ninja_shim_path_survives_wrapper_exit_for_cmake_cache_reuse(self):
        # #2798: CMake bewaart het absolute ninjapad in CMAKE_MAKE_PROGRAM;
        # een shim die bij exit verdwijnt laat de cache onbruikbaar achter.
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / 'bin').mkdir()
            ninja = root / 'bin' / 'ninja'
            ninja.write_text(
                "#!/usr/bin/env python3\nimport json,os,sys\n"
                "open(os.environ['CALLS'],'a').write(json.dumps(sys.argv[1:])+'\\n')\n")
            ninja.chmod(0o700)
            recorder = root / 'bin' / 'recorder'
            recorder.write_text(
                '#!/bin/sh\ncommand -v ninja > "$OUT"\nninja -C build install -j99\n')
            recorder.chmod(0o700)
            out = root / 'out'
            calls = root / 'calls'
            env = dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
                       HOME=str(root), CALLS=str(calls), OUT=str(out))
            script = str(ROOT / 'scripts/run_release_linux_build.sh')
            first = subprocess.run(['bash', script, 'recorder'], env=env, capture_output=True)
            self.assertEqual(first.returncode, 0, first.stderr)
            shim = out.read_text().strip()
            # Een tweede, los wrapperproces (of cmake --build op de cache)
            # moet dat pad nog kunnen uitvoeren.
            second = subprocess.run(
                [shim, '-C', 'build', 'install', '-j99'],
                env=dict(os.environ, OCIDECK_RELEASE_NINJA=str(ninja),
                         CALLS=str(calls)), capture_output=True)
            self.assertEqual(second.returncode, 0, second.stderr)
            self.assertEqual(
                [json.loads(row) for row in calls.read_text().splitlines()],
                [['-j2', '-C', 'build', 'install']] * 2)

    def test_flatpak_refreshes_exact_ubuntu_versions_before_compilation(self):
        text = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        setup = text.split('Bouwgereedschap voor het gekozen kanaal', 1)[1]
        flatpak = setup.split('linux-flatpak)', 1)[1].split(';;', 1)[0]
        self.assertLess(flatpak.index('APT::Update::Error-Mode=any update'),
                        flatpak.index('APT::Get::Always-Include-Phased-Updates=true upgrade'))
        preflight = text.index('bash controller/scripts/package_linux.sh --check-flatpak-sources')
        runtime = text.index('flatpak --user install -y --noninteractive')
        build = text.index('bash ../controller/scripts/build_release_channel.sh')
        self.assertLess(preflight, runtime)
        self.assertLess(runtime, build)

    def test_flatpak_consumer_provisions_python_before_download(self):
        workflow = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        consumer = workflow.split('\n  consumer-flatpak:\n', 1)[1].split('\n  consumer-tar:\n', 1)[0]
        install = consumer.index('apt-get install -y --no-install-recommends python3')
        self.assertLess(consumer.index('run: node controller/tool/enforce_release_cpu.cjs'), install)
        self.assertLess(install, consumer.index('uses: actions/download-artifact@'))
        self.assertIn('python3 controller/scripts/linux_source_bundle.py verify', consumer)
        self.assertIn('python3 controller/tool/check_native_release_sbom.py', consumer)

    def test_native_cache_identity_tracks_build_config_without_consumer_jobs(self):
        relative = Path('.forgejo/workflows/release-channel.yml')
        workflow = (ROOT / relative).read_text()
        step = workflow.split('        id: native_build\n        run: |\n', 1)[1]
        command = dedent(step.split('      - name:', 1)[0])
        changed_consumer = workflow.replace('apt-get install -y --no-install-recommends python3',
                                            'apt-get install -y --no-install-recommends python3 file')
        changed_build = workflow.replace('options: --cpus 2', 'options: --cpus 1', 1)
        self.assertNotEqual(workflow, changed_consumer)
        self.assertNotEqual(workflow, changed_build)

        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path = root / 'controller' / relative
            path.parent.mkdir(parents=True)
            output = root / 'github-output'
            for content in (workflow, changed_consumer, changed_build):
                path.write_text(content)
                subprocess.run(['bash', '-ec', command], cwd=root,
                               env=dict(os.environ, GITHUB_OUTPUT=str(output)),
                               check=True, timeout=SCRIPT_TIMEOUT_S)
            recorded = output.read_text().splitlines()
        self.assertEqual(len(recorded), 3)
        self.assertRegex(recorded[0], r'^fingerprint=[0-9a-f]{64}$')
        self.assertEqual(recorded[0], recorded[1])
        self.assertNotEqual(recorded[0], recorded[2])

    def test_docker_guards_precede_source_and_candidate_execution(self):
        text = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        self.assertIn("&& 'linux-packages' || inputs.channel", text)
        self.assertIn("inputs.bundle_cache_only != true && inputs.bundle_cache_only != 'true'", text)
        self.assertIn('cancel-in-progress: false', text)
        jobs = dict(re.findall(r'^  ([a-z][a-z0-9-]*):\n(.*?)(?=^  [a-z][a-z0-9-]*:\n|\Z)',
                               text, flags=re.M | re.S))
        containers = {name: job for name, job in jobs.items() if '    container:\n' in job}
        self.assertEqual(set(containers), {'build', 'evidence', 'consumer-deb',
                         'consumer-debian13', 'consumer-rpm', 'consumer-appimage',
                         'consumer-flatpak', 'consumer-tar'})
        for name, job in containers.items():
            with self.subTest(job=name):
                image = re.search(r'^      image: (.+)$', job, re.M).group(1)
                steps = job.split('    steps:\n', 1)[1]
                guard = steps.index('run: node ')
                self.assertIn('enforce_release_cpu.cjs', steps[:guard + 80])
                self.assertIn('EXPECTED_IMAGE: ' + image, steps[:guard])
                self.assertIn('SOURCE_SHA: ${{ inputs.source_sha }}', steps[:guard])
                self.assertIn('FORGEJO_TOKEN: ${{ github.token }}', steps[:guard])
                checkout = steps[:guard]
                self.assertIn('persist-credentials: false', checkout)
                self.assertIn('ref: ${{ github.sha }}', checkout)
                if name == 'build':
                    self.assertLess(guard, steps.index('Vaste bron controleren'))
                    self.assertLess(guard, steps.index('ref: ${{ inputs.source_sha }}'))
                else:
                    self.assertLess(guard, steps.index('actions/download-artifact@'))
        self.assertIn("inputs.channel == 'windows' && '4' || '8'", containers['build'])
        build = containers['build']
        self.assertLess(build.index('Exacte Linux-bundel herstellen'),
                        build.index('Verplicht de exacte Linux-bundel'))
        self.assertLess(build.index('Verplicht de exacte Linux-bundel'),
                        build.index('Gekozen kanaal bouwen'))
        self.assertIn('test "$CACHE_HIT" = true', build)

    def test_flatpak_retries_an_unavailable_package_with_a_fresh_index(self):
        workflow = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        block = workflow.split('case "$CHANNEL" in\n', 1)[1].split('            linux-debian13)', 1)[0]
        for failures, expected in ((1, ['update', 'upgrade', 'update', 'upgrade', 'install', 'verify']),
                                   (3, ['update', 'upgrade'] * 3)):
            with self.subTest(failures=failures):
                shell = f'''set -eu
failures={failures}
apt-get() {{
  case "$*" in
    *update) echo update ;;
    *upgrade*) echo upgrade; if [ "$failures" -gt 0 ]; then failures=$((failures - 1)); return 100; fi ;;
    install*) echo install ;;
  esac
}}
pkg-config() {{ echo verify; }}
sleep() {{ :; }}
CHANNEL=linux-flatpak
case "$CHANNEL" in
{block}
esac'''
                result = subprocess.run(['bash', '-c', shell], text=True, capture_output=True,
                                        timeout=SCRIPT_TIMEOUT_S)
                self.assertEqual(result.returncode, int(failures == 3))
                self.assertEqual(result.stdout.splitlines(), expected)

    def test_exact_linux_gate_routes_to_either_runner_with_same_cpu_guard(self):
        workflow = (ROOT / '.forgejo/workflows/linux-gate.yml').read_text()
        self.assertRegex(workflow, r'release_runner:\n(?:        [^\n]+\n)*?'
                         r'        options: \[split, docker, linux-serial\]\n        default: split\n')
        job = workflow.split('\n  gate-linux:\n', 1)[1].split('\n  pagination-profile:\n', 1)[0]
        runner = re.search(r'^    runs-on: (.+)$', job, re.M).group(1)
        self.assertIn("github.event_name == 'workflow_dispatch' && "
                      "startsWith(github.ref, 'refs/heads/codex/release-candidate-')", runner)
        self.assertIn("inputs.release_runner == 'docker'", runner)
        self.assertIn("inputs.release_runner != 'linux-serial' && matrix.part != 'suite-0'", runner)
        self.assertIn("'--cpus 4 --memory 8g'", job)
        self.assertIn('node tool/enforce_release_cpu.cjs linux-gate', job)
        self.assertIn('full) set -- "$@" check-no-coverage', job)
        self.assertIn('fail-fast: false', job)
        self.assertIn('["static","suite-0","suite-1"]', job)
        self.assertIn('static) set -- "$@" check-static', job)
        self.assertIn('python3 scripts/linux_release_suite.py "$RELEASE_GATE_PART"', job)
        self.assertIn('finishing) set -- "$@" test-benchmarks test-packages', job)
        finishing = job.split('\n  finish-release-gate:\n', 1)[1]
        self.assertIn('name: gate-linux', finishing)
        self.assertIn('needs: gate-linux', finishing)
        self.assertIn('RELEASE_GATE_PART: finishing', finishing)
        self.assertIn('steps: *linux-quality-steps', finishing)
        self.assertNotIn('always()', finishing)

    def test_macos_workflow_continuation_argv_under_nounset(self):
        # macOS ships Bash 3.2: an empty array under set -u must add no argument.
        workflow = (ROOT / '.forgejo/workflows/release-channel.yml').read_text()
        lines = workflow.split('\n  build-macos:\n', 1)[1].splitlines()
        start = next(i for i, line in enumerate(lines) if line.strip() == 'continuation=()')
        end = next(i for i in range(start, len(lines))
                   if lines[i].strip().startswith('python3 tool/release_macos_candidate.py '))
        script = 'set -euo pipefail\n' + '\n'.join(line[10:] for line in lines[start:end + 1])
        for attempt, previous, extra in (
                ('', '', []),
                ('attempt-1', '456', ['--previous-run-id', '456', '--attempt-id', 'attempt-1']),
                ('bad attempt', '456', None), ('attempt-1', '', None)):
            with self.subTest(attempt=attempt, previous=previous), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary).resolve()
                (root / 'bin').mkdir()
                stub = root / 'bin/python3'
                stub.write_text('#!' + sys.executable + '\nimport json,os,sys\n'
                                'open(os.environ["CALLS"],"w").write(json.dumps(sys.argv[1:]))\n')
                stub.chmod(0o700)
                calls = root / 'calls.json'
                workspace = root / 'workspace with spaces'
                env = dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
                           ATTEMPT_ID=attempt, PREVIOUS_RUN_ID=previous, RELEASE_TAG='v0.7.7',
                           SOURCE_SHA=SHA, GITHUB_SHA='b' * 40, GITHUB_WORKSPACE=str(workspace),
                           OPERATION_ID='fixture', GITHUB_RUN_ID='123', CALLS=str(calls))
                result = subprocess.run(['/bin/bash', '-c', script], cwd=root, env=env,
                                        capture_output=True, text=True)
                if extra is None:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertFalse(calls.exists(), result.stderr)
                else:
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(json.loads(calls.read_text()), [
                        'tool/release_macos_candidate.py', '--tag', 'v0.7.7', '--sha', SHA,
                        '--controller-sha', 'b' * 40, '--controller', str(root),
                        '--dist', str(workspace / 'source/dist'), '--operation-id', 'fixture',
                        '--forge-run-id', '123', '--result', 'build/macos-operation.json'] + extra)

    def test_macos_whisper_cli_is_signed_and_app_resealed_after_install(self):
        # #2800: de helper landt in een al verzegelde .app — zonder eigen
        # handtekening en zonder hersluiten van de bundel is die seal kapot.
        text = (ROOT / 'scripts/bundle_whisper_cli.sh').read_text()
        macos = text.split("PLATFORM in\n  macos)")[1].split('windows)')[0] \
            if 'PLATFORM in\n  macos)' in text else text
        install = macos.index('install -m 0755')
        helper_sign = macos.index('Helpers/whisper-cli"\n    codesign') \
            if 'Helpers/whisper-cli"\n    codesign' in macos \
            else macos.index('codesign --force --options runtime -s -')
        app_seal = macos.index('--preserve-metadata=entitlements')
        self.assertLess(install, helper_sign)
        self.assertLess(helper_sign, app_seal)

    def test_debian_daemon_build_and_execution_are_bounded(self):
        text = (ROOT / 'scripts/build_debian13_release.sh').read_text()
        self.assertIn('build --platform linux/amd64 --cpu-quota 200000 --cpu-period 100000 --memory 8g', text)
        self.assertIn('create --platform linux/amd64 --cpus 2 --memory 8g', text)
        self.assertIn('--env CMAKE_BUILD_PARALLEL_LEVEL=2', text)
        entry = (ROOT / 'scripts/debian13_builder/container-build.sh').read_text()
        # #2799: analytics uit op het runtime-HOME vóór de strikte versieprobe,
        # en de controle standalone — `dart run` zou pub-resolutie/hooks
        # starten vóór de poort die juist vroeg moet zijn.
        self.assertLess(entry.index('flutter config --no-analytics'), entry.index('dart tool/check_toolchain.dart'))
        self.assertLess(entry.index('dart tool/check_toolchain.dart'), entry.index('flutter pub get'))
        self.assertNotIn('dart run tool/check_toolchain.dart', entry)
