@TestOn('vm')
@Tags(['registration'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

import '../tool/generate_license_txt.dart';

/// Guards the Windows installer (#1208): `packaging/windows/ocideck.iss`, built
/// by `scripts/build_windows_installer.sh` behind `make build-windows-installer`.
///
/// The installer itself only exists after Inno Setup has run on Windows, so no
/// `flutter test` ever produces one — the same situation
/// `linux_packaging_test.dart` is in, and the same answer: pin offline what can
/// drift. Three things matter here.
///
/// 1. The installer and `windows/file-associations.reg` must keep declaring the
///    *same* file associations. They are two routes to one behaviour (installed
///    versus raw bundle), and the .reg file already rotted once by being the
///    only copy of a path.
/// 2. The installer must wrap `make build-windows`'s output and nothing else —
///    a hand-picked file list is how a packager starts shipping a stale binary.
/// 3. It must stay a dumb, offline installer. SECURITY.md promises OciDeck does
///    not phone home; an update check inside the installer would quietly break
///    that promise, and it is exactly the kind of convenience that creeps in.
void main() {
  final iss = File('packaging/windows/ocideck.iss').readAsStringSync();
  final reg = File('windows/file-associations.reg').readAsStringSync();
  final script = File('scripts/build_windows_installer.sh').readAsStringSync();
  // The header comment explains at length which signing routes are refused and
  // why, so a check for "does it accept a .pfx" has to read the commands, not
  // the prose about them.
  final scriptCode = script
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .join('\n');
  final makefile = File('Makefile').readAsStringSync();
  final mirrorYaml = File('.github/workflows/release.yml').readAsStringSync();
  final forgeYaml = File('.forgejo/workflows/release.yml').readAsStringSync();
  final releaseBody = File('.forgejo/release-body.md').readAsStringSync();
  final pinManifest = File(
    '.github/pinned-ci-versions.json',
  ).readAsStringSync();

  group('the installer and the .reg file declare the same associations', () {
    test('both use the OciDeck.Package ProgID', () {
      expect(
        reg.contains(r'Software\Classes\OciDeck.Package'),
        isTrue,
        reason: 'windows/file-associations.reg no longer uses OciDeck.Package.',
      );
      expect(
        iss.contains('#define ProgId "OciDeck.Package"'),
        isTrue,
        reason:
            'The installer no longer registers the ProgID the .reg file uses, '
            'so an installed OciDeck and a hand-imported one would disagree.',
      );
    });

    test('.ocideck points at the ProgID in both', () {
      expect(
        reg.contains(r'[HKEY_CURRENT_USER\Software\Classes\.ocideck]'),
        isTrue,
      );
      expect(
        RegExp(
          r'Subkey:\s*"Software\\Classes\\\.ocideck".*ValueData:\s*"\{#ProgId\}"',
        ).hasMatch(iss),
        isTrue,
        reason: 'The installer no longer makes .ocideck open with OciDeck.',
      );
    });

    test(
      '.md only joins OpenWithProgids in both — it never takes the default',
      () {
        // Taking over .md would hijack every Markdown file on the machine. Both
        // routes deliberately stop at the "Open with…" list.
        expect(reg.contains(r'Software\Classes\.md\OpenWithProgids'), isTrue);
        expect(
          RegExp(
            r'Subkey:\s*"Software\\Classes\\\.md\\OpenWithProgids"',
          ).hasMatch(iss),
          isTrue,
          reason:
              'The installer no longer registers .md as an "Open with" option.',
        );
        expect(
          RegExp(
            r'Subkey:\s*"Software\\Classes\\\.md"[^\n]*ValueData',
          ).hasMatch(iss),
          isFalse,
          reason:
              'The installer sets a default handler for .md — that hijacks every '
              'Markdown file on the machine. Only OpenWithProgids belongs here.',
        );
      },
    );

    test('the .md entry writes an actual value, and Explorer hears it', () {
      // ValueType none creates only the KEY and silently drops ValueName —
      // Explorer reads value NAMES under OpenWithProgids, so the promised
      // "Open with…" entry never existed. Shipped broken once; never again.
      expect(
        RegExp(
          r'OpenWithProgids";\s*ValueType:\s*string;\s*'
          r'ValueName:\s*"\{#ProgId\}"',
        ).hasMatch(iss),
        isTrue,
        reason:
            'The .md OpenWithProgids line no longer writes a named value — '
            'ValueType none is documented to ignore ValueName/ValueData, so '
            'the "Open with…" entry silently never appears.',
      );
      expect(
        iss.contains('ChangesAssociations=yes'),
        isTrue,
        reason:
            'Without ChangesAssociations=yes Explorer is never told to '
            'refresh, so .ocideck keeps a blank icon until re-login.',
      );
    });

    test('both open the file that was double-clicked, via the same exe', () {
      expect(reg.contains(r'ocideck.exe\" \"%1\"'), isTrue);
      expect(
        iss.contains(r'ValueData: """{app}\{#ExeName}"" ""%1"""'),
        isTrue,
        reason:
            'The shell\\open\\command no longer passes %1, so double-clicking a '
            'deck would open OciDeck on an empty document.',
      );
      expect(
        iss.contains('#define ExeName "ocideck.exe"'),
        isTrue,
        reason:
            'The installer no longer targets ocideck.exe — the binary name '
            'set by windows/CMakeLists.txt (BINARY_NAME).',
      );
    });

    // #1600 punt 3: the .reg file says "per gebruiker, geen beheerdersrechten
    // nodig" but used to hardcode C:\Program Files\OciDeck — a path that needs
    // admin rights and contradicts the promise. The paths must be an obvious
    // placeholder, not a real-looking default.
    test(
      'the .reg file uses a placeholder, not a hardcoded Program Files path',
      () {
        expect(
          reg.contains(r'Program Files'),
          isFalse,
          reason:
              'windows/file-associations.reg hardcodes a Program Files path, '
              'which requires admin rights — contradicting the "per gebruiker, '
              'geen beheerdersrechten nodig" promise. Use a placeholder.',
        );
        expect(
          reg.contains('<JOUW-OCIDECK-MAP>'),
          isTrue,
          reason:
              'The .reg file no longer has a placeholder for the install path. '
              'A real-looking default path misleads users who run from the raw '
              'bundle into thinking it works as-is.',
        );
      },
    );
  });

  group('the installer wraps the build output and nothing else', () {
    test('it takes its files from the make build-windows output directory', () {
      expect(
        iss.contains(
          r'#define BundleDir "..\..\build\windows\x64\runner\Release"',
        ),
        isTrue,
        reason:
            'The installer no longer sources build/windows/x64/runner/Release '
            '— the directory `make build-windows` writes.',
      );
    });

    test('it copies that whole directory rather than a hand-picked list', () {
      // A file list would silently omit a newly added DLL or asset.
      final sources = RegExp(
        r'^Source:\s*(.+)$',
        multiLine: true,
      ).allMatches(iss).map((m) => m.group(1)!).toList();
      expect(sources, hasLength(1), reason: 'Sources: $sources');
      expect(sources.single, contains(r'"{#BundleDir}\*"'));
      expect(sources.single, contains('recursesubdirs'));
    });

    test('the script refuses to package a bundle that is not there', () {
      expect(
        script.contains("run 'make build-windows' first"),
        isTrue,
        reason:
            'Without this guard the packager builds an empty installer when the '
            'bundle is missing.',
      );
    });

    test('the version comes from pubspec.yaml, not from a second copy', () {
      expect(
        script.contains('pubspec.yaml'),
        isTrue,
        reason: 'The packager no longer reads the version from pubspec.yaml.',
      );
      expect(
        iss.contains('#ifndef AppVersion'),
        isTrue,
        reason:
            'The .iss hardcodes a version instead of taking /DAppVersion from '
            'the packager — a second place to forget to bump.',
      );
    });

    test('the script and the .iss agree on the installer filename', () {
      expect(
        iss.contains(
          'OutputBaseFilename=ocideck-windows-x64-setup-{#AppVersion}',
        ),
        isTrue,
      );
      expect(
        script.contains(r'$OUT/ocideck-windows-x64-setup-$VERSION.exe'),
        isTrue,
        reason:
            'The script looks for a different filename than Inno Setup writes, '
            'so it would report a missing installer after a successful build.',
      );
    });

    test('make build-windows-installer runs the packager', () {
      expect(
        makefile.contains('scripts/build_windows_installer.sh'),
        isTrue,
        reason: 'The Makefile target no longer calls the packager (#1208).',
      );
    });
  });

  group('Windows upgrades replace an existing installation (#2889)', () {
    test(
      'installer keeps its identity, scope and directory across versions',
      () {
        for (final directive in [
          'AppId={{5AEB475C-9E67-475B-BB99-F52816B739C8}',
          'UsePreviousAppDir=yes',
          'UsePreviousPrivileges=yes',
          'DisableDirPage=auto',
        ]) {
          expect(iss.split('\n'), contains(directive));
        }
      },
    );

    test(
      'Windows smoke probe upgrades without overriding scope or directory',
      () {
        final upgrade = mirrorYaml.substring(
          mirrorYaml.indexOf('          # Upgrade without /DIR'),
          mirrorYaml.indexOf('          # 2. Payload en associaties'),
        );
        final arguments = upgrade.substring(
          upgrade.indexOf('-ArgumentList'),
          upgrade.indexOf(r'if ($p.ExitCode'),
        );
        expect(arguments, isNot(contains('/CURRENTUSER')));
        expect(arguments, isNot(contains('/DIR=')));
        for (final check in [
          'DisplayVersion',
          'InstallLocation',
          'Get-FileHash',
          r'$entries.Count -ne 1',
          'keep my presentation',
        ]) {
          expect(upgrade, contains(check));
        }
        expect(mirrorYaml, contains('/DAppVersion=0.0.0'));
      },
    );
  });

  group('it stays a dumb, offline installer', () {
    test('nothing in it downloads or checks for a version', () {
      // The Inno ecosystem's usual downloaders, plus the plain script hooks that
      // would reach the network from [Code].
      for (final forbidden in [
        'idpAddFile', // Inno Download Plugin
        'DownloadTemporaryFile', // Inno 6's built-in downloader
        'CreateDownloadPage',
        'WinHttp',
        'URLDownloadToFile',
      ]) {
        expect(
          iss.contains(forbidden),
          isFalse,
          reason:
              'The installer uses `$forbidden`, so it reaches the network. '
              'SECURITY.md promises OciDeck does not phone home and that fixes '
              'arrive by rebuilding — an installer that updates itself breaks '
              'that promise (#1208, and the boundary the Bewaker set).',
        );
      }
    });

    test('custom code checks only the scope and directory of an upgrade', () {
      final code = iss.split('[Code]').last;
      final functions = RegExp(
        r'^function (\w+)',
        multiLine: true,
      ).allMatches(code).map((match) => match[1]);
      expect(functions, ['InitializeSetup', 'IsExistingInstallDirectory']);
      expect(code, contains('RegKeyExists(HKLM64, UninstallKey)'));
      expect(code, contains('RegKeyExists(HKCU, UninstallKey)'));
      expect(
        code,
        contains("RegQueryStringValue(HKA, UninstallKey, 'InstallLocation'"),
      );
      expect(RegExp(r'\b(Exec|ShellExec|external)\b').hasMatch(code), isFalse);
      expect(iss, contains('CloseApplications=no'));
      expect(iss, contains(r'AppMutex=Local\OciDeckSingleInstance'));
      expect(mirrorYaml, contains('Upgrade retained an obsolete runtime DLL.'));
    });
  });

  group('signing is optional, and never silently absent', () {
    test('an unsigned build warns instead of failing', () {
      // A developer without a certificate must not be blocked, but must also
      // never believe they produced a signed installer.
      expect(
        script.contains('WARNING — this installer is NOT code-signed'),
        isTrue,
        reason:
            'The packager no longer warns when it produced an unsigned '
            'installer, so an unsigned one could ship unnoticed (#1013/#1208).',
      );
    });

    test('the signing material is a store thumbprint, never a file or password', () {
      // Since June 2023 a publicly trusted code-signing key must live on a
      // hardware token or HSM. Accepting a .pfx + password would invite exactly
      // the runner secret #1013 rejected.
      expect(scriptCode.contains('OCIDECK_WIN_SIGN_SHA1'), isTrue);
      expect(
        RegExp(r'/f\s|\.pfx|/p\s').hasMatch(scriptCode),
        isFalse,
        reason:
            'The packager accepts a certificate file or password. Signing must '
            'go through a hardware token in the certificate store, so no '
            'signing secret can become an environment variable or a CI secret.',
      );
    });

    test('signatures are timestamped', () {
      // Without a timestamp every signature dies with the certificate, which
      // since March 2026 lasts at most 460 days.
      expect(
        scriptCode.contains('/tr "\$TIMESTAMP_URL" /td SHA256'),
        isTrue,
        reason: 'signtool is invoked without RFC 3161 timestamping.',
      );
    });
  });

  // The installer only reaches a user if four places agree on one filename and
  // one ordering: the mirror builds and uploads it, the forge fetches it before
  // it hashes anything, and the release notes offer it. #1583 wired that up; the
  // failure mode it guards is a release that quietly ships one fewer file than
  // it promises — which is exactly what nobody notices until a user asks.
  group('the release chain carries the installer end to end', () {
    const installer = r'ocideck-windows-x64-setup-$VERSIE.exe';

    test("the mirror installs Inno Setup pinned by version and sha256", () {
      expect(
        RegExp(r'INNOSETUP_VERSION:\s*(\d+\.\d+\.\d+)').firstMatch(mirrorYaml),
        isNotNull,
        reason: 'The Windows job no longer pins an Inno Setup version (#1583).',
      );
      expect(
        RegExp(r'INNOSETUP_SHA256:\s*[0-9a-f]{64}').hasMatch(mirrorYaml),
        isTrue,
        reason:
            'Inno Setup is fetched without a sha256, so a replaced release '
            'asset would build silently instead of failing loudly.',
      );
      // Not pinned to one shell's spelling — the step moved from bash to
      // PowerShell to escape MSYS path conversion, and this check is about the
      // property, not the tool: the pin is computed and a mismatch stops the
      // build rather than being printed and ignored.
      expect(
        RegExp(r'Get-FileHash|sha256sum').hasMatch(mirrorYaml),
        isTrue,
        reason:
            'The pinned sha256 of the Inno Setup download is never computed.',
      );
      expect(
        RegExp(
          r'-ne \$env:INNOSETUP_SHA256[\s\S]{0,200}?throw|sha256sum -c',
        ).hasMatch(mirrorYaml),
        isTrue,
        reason:
            'The computed hash is never compared against the pin, or a mismatch '
            'does not fail the step — a pin nobody acts on is decoration.',
      );
    });

    test('that pin is listed in the manifest, at the same version', () {
      final version = RegExp(
        r'INNOSETUP_VERSION:\s*(\d+\.\d+\.\d+)',
      ).firstMatch(mirrorYaml)!.group(1);
      expect(
        pinManifest.contains('"INNOSETUP_VERSION"'),
        isTrue,
        reason:
            'The Inno Setup pin is missing from .github/pinned-ci-versions.json, '
            'so `make check-pins` will never notice it going stale.',
      );
      expect(
        pinManifest.contains('"version": "$version"'),
        isTrue,
        reason:
            'The manifest and the workflow disagree on the Inno Setup version '
            '($version in the workflow).',
      );
    });

    test('the mirror builds the installer before it zips the bundle', () {
      // Anchored on the run line, not the first occurrence: the filename also
      // appears in comments above the step, and an index into a comment lets
      // someone reorder the real steps without tripping this test.
      final buildAt = mirrorYaml.indexOf(
        'bash scripts/build_windows_installer.sh',
      );
      final zipAt = mirrorYaml.indexOf('7z a -tzip');
      expect(buildAt, greaterThan(-1), reason: 'The mirror never builds it.');
      expect(
        buildAt,
        lessThan(zipAt),
        reason:
            'The zip is built before the installer. The packager signs the exe '
            'and DLLs in place when a certificate is configured, so this order '
            'would ship a zip of unsigned binaries next to a signed installer — '
            'two downloads that are not the same build.',
      );
    });

    test('the installer is built with the candidate version', () {
      expect(
        mirrorYaml.contains(
          r'VERSION="${RELEASE_TAG#v}" bash scripts/build_windows_installer.sh',
        ),
        isTrue,
        reason:
            'The mirror lets the packager read pubspec.yaml instead of using '
            'the tag, so the filename can drift from what the forge fetches.',
      );
    });

    test('the mirror uploads it and the forge fetches it, under one name', () {
      expect(
        mirrorYaml.contains(installer),
        isTrue,
        reason: 'The mirror builds the installer but never publishes it.',
      );
      expect(
        forgeYaml.contains(installer),
        isTrue,
        reason:
            'windows-ophalen does not fetch the installer, so it never reaches '
            'the forge release — and never reaches SHA256SUMS.',
      );
    });

    test('the forge waits for BOTH files before it calls the job done', () {
      // A check satisfied by the zip alone would let a half-uploaded mirror run
      // pass, publishing a release with the installer silently missing.
      final have = RegExp(
        r'have_asset\(\)\s*\{(.*?)\n          \}',
        dotAll: true,
      ).firstMatch(forgeYaml);
      expect(have, isNotNull, reason: 'have_asset() no longer parses.');
      expect(
        have!.group(1),
        contains(r'${BESTANDEN[@]}'),
        reason:
            'have_asset checks a single file. It must require every expected '
            'Windows artifact, or a missing installer reads as success.',
      );
    });

    // #2313: a rerun that replaced the zip but died before the installer used
    // to leave a mixed pair from two attempts, and the forge accepted it on
    // name alone. The cohort attestation binds the pair to one run — delete a
    // link in that chain and the regression from the issue is back.
    test('the mirror attests the pair as one build cohort (#2313)', () {
      expect(
        mirrorYaml,
        contains(r'ocideck-windows-cohort-$VERSIE.json'),
        reason: 'The mirror no longer publishes a cohort attestation.',
      );
      // The attestation must carry the tag commit, the run id and both hashes —
      // anything less can be satisfied by a mixed pair.
      final attest = RegExp(
        r"jq -n[\s\S]*?ocideck-windows-cohort-\$VERSIE\.json",
      ).firstMatch(mirrorYaml)?.group(0);
      expect(attest, isNotNull, reason: 'Cannot find the attestation writer.');
      for (final field in ['tag_commit', 'run_id', 'sha256']) {
        expect(attest, contains(field), reason: 'Attestation lost `$field`.');
      }
      expect(attest, contains(r'$RELEASE_SHA'));
      expect(attest, contains(r'$GITHUB_RUN_ID'));
      expect(attest, contains('sha256sum'));
    });

    test('the forge verifies the cohort before accepting the pair', () {
      expect(
        forgeYaml,
        contains(r'COHORT="ocideck-windows-cohort-$VERSIE.json"'),
        reason: 'windows-ophalen no longer fetches the attestation.',
      );
      // have_asset must pull the attestation too, so a missing one reads as
      // "not there" rather than as "pair without proof".
      final have = RegExp(
        r'have_asset\(\)\s*\{(.*?)\n          \}',
        dotAll: true,
      ).firstMatch(forgeYaml);
      expect(have!.group(1), contains(r'"$COHORT"'));
      // And the proof is actually checked: tag commit, both hashes, and the
      // run id when the dispatch token is present.
      final verify = RegExp(
        r'verify_cohort\(\)\s*\{(.*?)\n          \}',
        dotAll: true,
      ).firstMatch(forgeYaml);
      expect(verify, isNotNull, reason: 'verify_cohort is gone.');
      for (final check in [
        r'.tag_commit == $commit',
        r'.sha256.zip == $z',
        r'.sha256.installer == $e',
        r'.run_id == ($rid | tonumber)',
      ]) {
        expect(verify!.group(1), contains(check));
      }
      // Acceptance requires it: a pair is only collected when verify passes.
      expect(
        forgeYaml,
        contains(r'verify_cohort "$rid"'),
        reason:
            'The download loop accepts the pair without checking the cohort — '
            'a mixed zip+installer from two runs would publish again (#2313).',
      );
    });

    test('the artifact hand-off keeps the attestation out of the payload', () {
      // The glob carries only the two user-facing files; the attestation is
      // consumed by windows-ophalen and must not leak into SHA256SUMS.
      expect(
        forgeYaml.contains(r'ocideck-windows-x64-*'),
        isTrue,
        reason: 'The upload-artifact glob changed — check the cohort file.',
      );
    });

    test('the artifact hand-off is not narrowed to the zip', () {
      expect(
        RegExp(
          r'path:\s*\|\s*ocideck-windows-x64-\*',
          multiLine: true,
        ).hasMatch(forgeYaml),
        isTrue,
        reason:
            'The upload-artifact glob no longer carries both Windows files, so '
            'the installer is dropped between windows-ophalen and publiceren.',
      );
    });

    // v0.4.7-rc1 hing 1u52m op deze klasse fout: MSYS vertaalde `/VERYSILENT`
    // naar een pad, Inno Setup opende zijn venster, en niemand kon klikken. Wat
    // hem verraderlijk maakt is dat hij op macOS niet bestáát — de rooktoets met
    // een nagemaakte ISCC en signtool draaide vrolijk groen. Alleen een gate op
    // de vorm vangt dit vóór de volgende tag.
    test('the packager shields Windows-style flags from MSYS path conversion', () {
      expect(
        scriptCode.contains('msys_safe()'),
        isTrue,
        reason:
            'The packager no longer defines msys_safe, so `/DAppVersion=…` and '
            'the signtool flags get rewritten into Windows paths under Git Bash.',
      );
      for (final call in ['msys_safe "\$ISCC"', 'msys_safe "\$SIGNTOOL"']) {
        expect(
          scriptCode.contains(call),
          isTrue,
          reason:
              '`$call` is invoked without the MSYS guard. Its /-prefixed flags '
              'will arrive as C:/Program Files/Git/... and be silently ignored.',
        );
      }
    });

    // #2314: a compiling-but-broken installer (missing payload, wrong install
    // location, dead binary, dirty uninstall) used to publish green. The smoke
    // step runs the real installer on the Windows runner before the publish
    // step — delete a check here and the corresponding failure mode ships again.
    test('the mirror smoke-tests the installer before uploading it', () {
      final smokeAt = mirrorYaml.indexOf(
        '- name: "Smoke-test: installeren, starten, verwijderen"',
      );
      final publishAt = mirrorYaml.indexOf(
        '- name: Bewaar Windows-cohort voor de forge',
      );
      expect(
        smokeAt,
        greaterThan(-1),
        reason: 'The smoke step is gone (#2314).',
      );
      expect(
        smokeAt,
        lessThan(publishAt),
        reason:
            'The upload step runs before the installer smoke-test — a broken '
            'installer would ship again.',
      );
    });

    test('the smoke step installs silently, per user, into a clean dir', () {
      final smoke = RegExp(
        r'- name: "Smoke-test: installeren, starten, verwijderen".*?(?=\n      - name:)',
        dotAll: true,
      ).firstMatch(mirrorYaml)!.group(0)!;
      expect(
        smoke,
        contains('shell: pwsh'),
        reason:
            'The smoke step runs under bash — MSYS would rewrite /VERYSILENT '
            'into a path and hang the job (v0.4.7-rc1).',
      );
      for (final flag in ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/CURRENTUSER']) {
        expect(
          smoke,
          contains(flag),
          reason: 'The silent per-user install lost `$flag`.',
        );
      }
      expect(smoke, contains('/DIR='), reason: 'No clean install location.');
      // ExitCode must be checked: Start-Process -Wait returns the child but
      // pwsh never throws on a native non-zero exit.
      expect(
        smoke,
        contains(r'$p.ExitCode -ne 0'),
        reason:
            'The installer exit code is not checked — a failed install would '
            'read as green.',
      );
    });

    test('the smoke step checks payload, associations, start and uninstall', () {
      final smoke = RegExp(
        r'- name: "Smoke-test: installeren, starten, verwijderen".*?(?=\n      - name:)',
        dotAll: true,
      ).firstMatch(mirrorYaml)!.group(0)!;
      // Payload: a missing file in the package must fail here.
      for (final f in ['ocideck.exe', 'flutter_windows.dll', r'data\app.so']) {
        expect(smoke, contains(f), reason: 'Payload check lost `$f`.');
      }
      // Associations: what the installer promises over the raw bundle.
      expect(smoke, contains(r'HKCU:\Software\Classes\.ocideck'));
      expect(smoke, contains('OciDeck.Package'));
      // Start probe: a binary that dies at launch must not publish.
      expect(
        smoke,
        contains('HasExited'),
        reason: 'The app start probe is gone.',
      );
      // Uninstall: silent, and the directory plus ProgID must actually be gone.
      expect(smoke, contains('unins000.exe'));
      expect(
        smoke,
        contains(r'HKCU:\Software\Classes\OciDeck.Package'),
        reason: 'The uninstall no longer proves the ProgID is removed.',
      );
    });

    test('the installer allows the per-user command-line override', () {
      // /CURRENTUSER in the smoke step is silently ignored unless the .iss
      // declares `commandline` in PrivilegesRequiredOverridesAllowed — the
      // probe would then install machine-wide while believing otherwise.
      expect(
        iss.contains('PrivilegesRequiredOverridesAllowed=dialog commandline'),
        isTrue,
        reason:
            'The .iss no longer allows the `commandline` override, so the '
            "smoke's /CURRENTUSER flag is ignored (#2314).",
      );
    });

    test(
      'the mirror installs Inno Setup without Git Bash, and waits for it',
      () {
        final stap = RegExp(
          r'- name: Inno Setup installeren.*?(?=\n      - name:)',
          dotAll: true,
        ).firstMatch(mirrorYaml);
        expect(
          stap,
          isNotNull,
          reason: 'The Inno Setup step no longer parses.',
        );
        expect(
          stap!.group(0),
          contains('shell: pwsh'),
          reason:
              'The Inno Setup step runs under bash again. MSYS rewrites '
              '/VERYSILENT into a path, the installer opens its window, and the '
              'job hangs until the timeout (v0.4.7-rc1).',
        );
        expect(
          stap.group(0),
          contains('-Wait'),
          reason:
              "Start-Process without -Wait returns as soon as Inno's setup.exe "
              'hands off to its .tmp child, so ISCC can be called before the '
              'install has finished.',
        );
        // The shell fix is worthless if the flags themselves go missing: rc1
        // hung precisely because Inno Setup received no recognised silent-mode
        // flag. /SUPPRESSMSGBOXES keeps an error from raising a dialog.
        for (final vlag in ["'/VERYSILENT'", "'/SUPPRESSMSGBOXES'"]) {
          expect(
            stap.group(0),
            contains(vlag),
            reason:
                '\$vlag is gone from the ArgumentList — the installer opens a '
                'window on the runner and the job hangs until its timeout.',
          );
        }
        expect(
          stap.group(0),
          contains('-PassThru'),
          reason:
              'Start-Process never throws on a non-zero child, and '
              '/SUPPRESSMSGBOXES suppresses exactly the error dialogs — '
              'without -PassThru plus an ExitCode check, a failed install '
              'reads as success and only ISCC fails later, pointing the '
              'wrong way.',
        );
        // The comparison itself, not merely the word: the throw message also
        // says "ExitCode", so a disabled `if (\$false)` would still contain it.
        expect(
          stap.group(0),
          contains('ExitCode -ne 0'),
          reason: 'The -PassThru result is never actually compared.',
        );
      },
    );

    test('the packager is forced onto the ISCC that was just pinned', () {
      // rc2 proved the runner image carries a Chocolatey iscc shim: the job
      // pinned and sha256-verified 7.1.0, then compiled with an unpinned 6.7.1
      // because find_iscc tries `command -v iscc` first. A pin that is not
      // used is decoration — the install step must hand its ISCC over.
      expect(
        mirrorYaml.contains('OCIDECK_ISCC='),
        isTrue,
        reason:
            'The install step no longer exports OCIDECK_ISCC, so the packager '
            'falls back to whatever iscc shim happens to be on PATH.',
      );
      expect(
        mirrorYaml.contains('GITHUB_ENV'),
        isTrue,
        reason: 'The OCIDECK_ISCC hand-off does not reach the next step.',
      );
      // The comparison itself — the throw message nearby also mentions the
      // pin, so a disabled `if (\$false)` would still satisfy a looser match.
      // Probed via --version: VersionInfo is 0.0.0.0 (rc3) and the no-args
      // banner names only the major, never 7.1.0 (rc4).
      // The invocation, not the word: the comment above the probe also says
      // "--version", so the word alone survives removing the actual flag.
      expect(
        mirrorYaml.contains(r'& $iscc.FullName --version'),
        isTrue,
        reason:
            'The version probe no longer calls ISCC --version — the only '
            'output that carries the full engine version.',
      );
      expect(
        mirrorYaml.contains(
          r'-notmatch [regex]::Escape($env:INNOSETUP_VERSION)',
        ),
        isTrue,
        reason:
            'The discovered ISCC is never actually compared against the '
            'pinned version, so the hand-off could still point at a stray '
            'older install (the Chocolatey shim rc2 exposed).',
      );
    });

    test('the mirror job cannot hang forever or race itself', () {
      expect(
        RegExp(r'timeout-minutes:\s*\d+').hasMatch(mirrorYaml),
        isTrue,
        reason:
            'The Windows job has no timeout-minutes: rc1 proved a hang runs '
            'into the six-hour default, blocking every retrigger meanwhile.',
      );
      expect(
        mirrorYaml.contains('concurrency:'),
        isTrue,
        reason:
            'No concurrency group: the tag push and the forge dispatch can '
            'start two runs that race to upload the same two release assets.',
      );
      expect(
        mirrorYaml.contains('cancel-in-progress: false'),
        isTrue,
        reason:
            'Duplicate runs must QUEUE, not cancel: a cancelled run leaves on '
            'the tag exactly the conclusion windows-ophalen once misread as a '
            'failed build.',
      );
      expect(
        mirrorYaml.contains("if: \${{ inputs.mode == 'candidate' }}"),
        isTrue,
        reason:
            'workflow_dispatch accepts any ref; without the tag guard a '
            'manual run on main publishes a fake "main" release on the mirror.',
      );
    });

    test('the forge Windows job outlives its complete polling window', () {
      final job = forgeYaml.split('  windows-ophalen:').last.split('\n  #')[0];
      final outer = int.parse(
        RegExp(r'timeout-minutes:\s*(\d+)').firstMatch(job)!.group(1)!,
      );
      final polls = int.parse(
        RegExp(r'for POGING in \$\(seq 1 (\d+)\)').firstMatch(job)!.group(1)!,
      );
      final build = int.parse(
        RegExp(r'timeout-minutes:\s*(\d+)').firstMatch(mirrorYaml)!.group(1)!,
      );
      expect(build, greaterThanOrEqualTo(240));
      expect(
        polls,
        greaterThanOrEqualTo(build + 90),
        reason: 'The forge must allow the full Windows build plus queue time.',
      );
      expect(
        outer,
        greaterThan(polls + 5),
        reason: 'The job timeout must allow the final poll and asset download.',
      );
    });

    test('the mirror creates no release', () {
      expect(mirrorYaml, isNot(contains('gh release create')));
      expect(mirrorYaml, isNot(contains('gh release upload')));
    });

    test(
      'a Windows candidate builds the exact commit without creating a release',
      () {
        expect(mirrorYaml, contains('options: [candidate, publish]'));
        expect(
          mirrorYaml,
          contains('ref: \${{ inputs.commit_sha || github.sha }}'),
        );
        expect(
          mirrorYaml,
          contains(r'test "$(git rev-parse HEAD)" = "$RELEASE_SHA"'),
        );
        expect(mirrorYaml, contains("if: \${{ inputs.mode == 'candidate' }}"));
        expect(mirrorYaml, contains('tag-check:'));
        expect(mirrorYaml, contains('name: ocideck-windows-cohort'));
      },
    );

    test('the forge downloads the exact Windows run artifact', () {
      expect(mirrorYaml, contains('name: ocideck-windows-cohort'));
      expect(
        mirrorYaml,
        contains(r'ocideck-windows-cohort-${{ env.VERSIE }}.json'),
      );
      expect(
        forgeYaml,
        contains(r'$API/actions/runs/$rid/artifacts?per_page=100'),
      );
      expect(forgeYaml, contains('select(.name == "ocideck-windows-cohort"'));
      expect(forgeYaml, contains(r'archive="$(mktemp)"'));
      expect(forgeYaml, contains(r'unzip -p "$archive" "$f"'));
      final start = forgeYaml.indexOf('  windows-ophalen:');
      final windows = forgeYaml.substring(
        start,
        forgeYaml.indexOf('  consumer-deb:', start),
      );
      expect(
        RegExp(
          r'if \[ -z "\$\{GH_DISPATCH_TOKEN:-\}" \]; then[\s\S]{0,400}?exit 1',
        ).hasMatch(windows),
        isTrue,
        reason:
            'Without the GitHub token a private build artifact is unreadable.',
      );
      expect(windows, contains(r'Authorization: Bearer $GH_DISPATCH_TOKEN'));
      expect(windows, contains('application/vnd.github+json'));
      expect(
        windows,
        isNot(contains(r'https://github.com/$REPO/releases/download/$TAG/$f')),
        reason:
            'That public URL would require publishing the mirror before the '
            'canonical release has approved the Windows cohort.',
      );
    });

    test('the forge judges a run only if it belongs to this attempt', () {
      // #2300: the attempt test is the run id, not a clock. A five-minute
      // window read every failure inside it as "this attempt" — including an
      // old, already-known red run a minute old. Run ids are monotone:
      // BASE_RID pins the highest id visible before the dispatch, and only a
      // run above the anchor (or the followed in-flight run, OUR_RID) counts.
      expect(
        forgeYaml.contains('BASE_RID='),
        isTrue,
        reason: 'The pre-dispatch run-id anchor is gone from windows-ophalen.',
      );
      expect(
        forgeYaml.contains('OUR_RID='),
        isTrue,
        reason:
            'An already-running build on the tag is followed as this attempt — '
            'dropping OUR_RID would wait forever on its conclusion.',
      );
      expect(
        forgeYaml.contains('created_at'),
        isFalse,
        reason:
            'The T0/created_at time window is back — only the run id decides '
            'whether a conclusion belongs to this attempt (#2300).',
      );
      expect(
        RegExp(r'--max-time \d+').hasMatch(forgeYaml),
        isTrue,
        reason:
            'The polling curls run without --max-time: one blackholed '
            'connection hangs the bounded polling loop for hours.',
      );
    });

    // #2300 regression: an already-failed run stays the newest visible one for
    // a few polls after our dispatch — GitHub does not show the new run
    // immediately. The job must wait it out and follow the NEW run, not die
    // on the old conclusion. The step script is extracted from the workflow
    // and run for real, with curl and sleep faked on PATH.
    group('de herdispatch-toets op run-id (gedrag)', () {
      const stepName = 'Windows-build starten en ophalen';

      String stepScript() {
        final doc =
            loadYaml(File('.forgejo/workflows/release.yml').readAsStringSync())
                as YamlMap;
        for (final job in (doc['jobs'] as YamlMap).values) {
          if (job is! YamlMap) continue;
          final steps = job['steps'];
          if (steps is! YamlList) continue;
          for (final s in steps) {
            if (s is YamlMap && s['name'] == stepName) {
              return s['run'].toString().replaceAll(
                r'${{ inputs.mode }}',
                'candidate',
              );
            }
          }
        }
        fail('stap "$stepName" niet gevonden in release.yml');
      }

      /// Bouwt een sandbox met fake curl/sleep en draait de stap.
      /// [newRunAfterPolls] = bij welke run_status-call de nieuwe run (id 102)
      /// zichtbaar wordt; null = de nieuwe run verschijnt nooit (alleen de
      /// oude failure blijft). [newRunConclusion] haar eindconclusie.
      /// [serveAssets] = of de downloads ooit bediend worden.
      ProcessResult runStep({
        int? newRunAfterPolls = 3,
        String newRunConclusion = 'success',
        bool serveAssets = true,
        bool staleActiveRunAtRedispatch = false,
      }) {
        final dir = Directory.systemTemp.createTempSync('win-redispatch-');
        addTearDown(() => dir.deleteSync(recursive: true));
        Directory('${dir.path}/bin').createSync();
        final zipBytes = utf8.encode('zipdata');
        final installerBytes = utf8.encode('exedata');
        final cohortBytes = utf8.encode(
          jsonEncode({
            'tag_commit': 'deadbeef',
            'run_id': 102,
            'sha256': {
              'zip': sha256.convert(zipBytes).toString(),
              'installer': sha256.convert(installerBytes).toString(),
            },
          }),
        );
        final archive = Archive()
          ..add(ArchiveFile.bytes('ocideck-windows-x64-9.9.9.zip', zipBytes))
          ..add(
            ArchiveFile.bytes(
              'ocideck-windows-x64-setup-9.9.9.exe',
              installerBytes,
            ),
          )
          ..add(
            ArchiveFile.bytes('ocideck-windows-cohort-9.9.9.json', cohortBytes),
          );
        File(
          '${dir.path}/artifact.zip',
        ).writeAsBytesSync(ZipEncoder().encode(archive));
        File(
          '${dir.path}/bin/sleep',
        ).writeAsStringSync('#!/bin/bash\nexit 0\n');
        File('${dir.path}/bin/sha256sum').writeAsStringSync(
          '#!/bin/bash\n'
          'if [ -x /usr/bin/sha256sum ]; then\n'
          '  exec /usr/bin/sha256sum "\$@"\n'
          'fi\n'
          'exec shasum -a 256 "\$@"\n',
        );
        File('${dir.path}/bin/curl').writeAsStringSync('''
#!/bin/bash
out='' url='' prev=''
for a in "\$@"; do
  case "\$prev" in -o|-*o) out="\$a" ;; esac
  prev="\$a"
  case "\$a" in http*) url="\$a" ;; esac
done
RC_FILE="\$FAKE_DIR/runcount"
RC=0; [ -f "\$RC_FILE" ] && RC=\$(cat "\$RC_FILE")
case "\$url" in
  */dispatches)
    echo x >> "\$FAKE_DIR/dispatches"; exit 0 ;;
  */runs?per_page=*)
    RC=\$((RC+1)); echo "\$RC" > "\$RC_FILE"
    if [ "$staleActiveRunAtRedispatch" = true ] && [ "\$RC" -ge 2 ] && [ "\$RC" -lt 7 ]; then
      printf '{"workflow_runs":[{"id":100,"head_branch":"codex/release-candidate-v9.9.9-deadbeef","head_sha":"deadbeef","display_title":"Windows candidate v9.9.9","status":"in_progress","conclusion":null,"html_url":"https://gh/oud-actief"}]}\\n'
    elif [ "\$RC" -lt ${staleActiveRunAtRedispatch ? 7 : newRunAfterPolls ?? 9999} ]; then
      printf '{"workflow_runs":[{"id":100,"head_branch":"codex/release-candidate-v9.9.9-deadbeef","head_sha":"deadbeef","display_title":"Windows candidate v9.9.9","status":"completed","conclusion":"failure","html_url":"https://gh/oud"}]}\\n'
    elif [ "\$RC" -lt 5 ]; then
      printf '{"workflow_runs":[{"id":102,"head_branch":"codex/release-candidate-v9.9.9-deadbeef","head_sha":"deadbeef","display_title":"Windows candidate v9.9.9","status":"in_progress","conclusion":null,"html_url":"https://gh/nieuw"}]}\\n'
    else
      printf '{"workflow_runs":[{"id":102,"head_branch":"codex/release-candidate-v9.9.9-deadbeef","head_sha":"deadbeef","display_title":"Windows candidate v9.9.9","status":"completed","conclusion":"$newRunConclusion","html_url":"https://gh/nieuw"}]}\\n'
    fi ;;
  */actions/runs/102/artifacts?per_page=*)
    [ "\$RC" -ge ${serveAssets ? (staleActiveRunAtRedispatch ? 7 : 5) : 9999} ] || { printf '{"artifacts":[]}\n'; exit 0; }
    printf '{"artifacts":[{"name":"ocideck-windows-cohort","expired":false,"archive_download_url":"https://api.github.com/artifact.zip"}]}\n' ;;
  */artifact.zip)
    [ "\$RC" -ge ${serveAssets ? (staleActiveRunAtRedispatch ? 7 : 5) : 9999} ] || exit 22
    cp "\$FAKE_DIR/artifact.zip" "\$out" ;;
  *) exit 22 ;;
esac
exit 0
''');
        for (final f in ['sleep', 'curl', 'sha256sum']) {
          Process.runSync('chmod', ['+x', '${dir.path}/bin/$f']);
        }
        final step = File('${dir.path}/step.sh')
          ..writeAsStringSync(stepScript());
        final result = Process.runSync(
          'bash',
          [step.path],
          workingDirectory: dir.path,
          environment: {
            'PATH': '${dir.path}/bin:/usr/bin:/bin',
            'FAKE_DIR': dir.path,
            'GITHUB_REF_NAME': 'v9.9.9',
            'GITHUB_SHA': 'deadbeef',
            'RELEASE_TAG': 'v9.9.9',
            'RELEASE_SHA': 'deadbeef',
            'GH_DISPATCH_TOKEN': 'x',
          },
        );
        final dispatchFile = File('${dir.path}/dispatches');
        final dispatchCount = dispatchFile.existsSync()
            ? dispatchFile.readAsLinesSync().length
            : 0;
        return ProcessResult(
          result.pid,
          result.exitCode,
          '${result.stdout}\nDISPATCH_COUNT=$dispatchCount',
          result.stderr,
        );
      }

      test('een zichtbare actieve run voorkomt een tweede dispatch', () {
        final r = runStep(staleActiveRunAtRedispatch: true);
        final out = '${r.stdout}\n${r.stderr}';
        expect(r.exitCode, 0, reason: out);
        expect(out, contains('DISPATCH_COUNT=0'));
        expect(out, contains('niet opnieuw dispatchen'));
      }, skip: Platform.isWindows);

      test(
        'een oude failure blijft informatief; de nieuwe run wordt gevolgd',
        () {
          final r = runStep(newRunAfterPolls: 5);
          final out = '${r.stdout}\n${r.stderr}';
          expect(r.exitCode, 0, reason: out);
          expect(out, contains('niet bij deze poging'));
          expect(
            out,
            isNot(contains('Windows-build faalde')),
            reason:
                'een oude rode run die als nieuwste zichtbaar blijft mag de '
                'nieuwe poging nooit beëindigen (#2300).',
          );
        },
        skip: Platform.isWindows,
      );

      test('een falende run van déze poging blijft fataal', () {
        final r = runStep(newRunConclusion: 'failure', serveAssets: false);
        final out = '${r.stdout}\n${r.stderr}';
        expect(r.exitCode, isNot(0), reason: out);
        expect(out, contains('Windows-build faalde'));
        expect(out, contains('https://gh/nieuw'));
      }, skip: Platform.isWindows);

      test(
        'alleen een oude failure: wachten, nooit op die conclusie sterven',
        () {
          final r = runStep(newRunAfterPolls: null);
          final out = '${r.stdout}\n${r.stderr}';
          expect(r.exitCode, isNot(0), reason: out);
          expect(
            out,
            contains('geen coherent cohort'),
            reason: 'de begrensde wachttoestand moet het eindbericht zijn.',
          );
          expect(out, contains('niet bij deze poging'));
          expect(out, isNot(contains('Windows-build faalde')));
        },
        skip: Platform.isWindows,
      );
    });

    test('the release notes offer it and say it does not update itself', () {
      // In the downloads table specifically, not merely somewhere in the
      // prose: the table is the part a reader actually scans for a file to
      // click. A mention further down does not put it in front of anyone.
      expect(
        RegExp(
          r'^\|[^|]*Windows[^|]*\|\s*`ocideck-windows-x64-setup-@VERSIE@\.exe`\s*\|',
          multiLine: true,
        ).hasMatch(releaseBody),
        isTrue,
        reason:
            'The installer has no row in the downloads table of '
            '.forgejo/release-body.md, so a release publishes a file nobody is '
            'told about.',
      );
      expect(
        releaseBody,
        allOf(
          contains('close OciDeck and run the new installer'),
          contains('For optional desktop update checks'),
        ),
        reason:
            'Explain manual installation separately from the optional in-app '
            'update check.',
      );
      expect(
        releaseBody.contains('SHA256SUMS'),
        isTrue,
        reason:
            'The notes must point at the manifest: with no code-signing '
            'certificate, that signature is the installer only provenance.',
      );
    });
  });

  // #1600 punt 2: LicenseFile wees naar een platte-tekst-versie, niet naar de
  // Markdown-bron. Inno Setup toont de inhoud letterlijk — de HTML-commentaar,
  // #/##/**/> markers en --- regels waren zichtbaar op het eerste scherm dat
  // elke Windows-gebruiker ziet. De .txt wordt gegenereerd uit LICENSE.md door
  // tool/generate_license_txt.dart; deze poort houdt hem vers.
  group('the licence page shows plain text, not raw Markdown (#1600)', () {
    final licenseTxt = File('packaging/windows/LICENSE.txt');

    test('the .iss points at the generated .txt, not at LICENSE.md', () {
      expect(
        iss.contains('LicenseFile=LICENSE.txt'),
        isTrue,
        reason:
            'The installer still points LicenseFile at LICENSE.md — the '
            'licence page shows raw Markdown (HTML comments, #/**/> markers) '
            'on the first screen every Windows user sees.',
      );
      expect(
        licenseTxt.existsSync(),
        isTrue,
        reason:
            'packaging/windows/LICENSE.txt does not exist — run '
            '`dart run tool/generate_license_txt.dart` to generate it.',
      );
    });

    test('the committed .txt matches a fresh generation from LICENSE.md', () {
      // The gate that keeps the .txt fresh: if someone edits LICENSE.md without
      // re-running the generator, this fails and names the fix.
      expect(
        licenseTxt.existsSync(),
        isTrue,
        reason: 'packaging/windows/LICENSE.txt is missing.',
      );
      final source = File('LICENSE.md').readAsStringSync();
      final expected = markdownToPlainText(source);
      final committed = licenseTxt.readAsStringSync();
      expect(
        committed,
        expected,
        reason:
            'packaging/windows/LICENSE.txt is stale — it does not match a '
            'fresh conversion of LICENSE.md. Run '
            '`dart run tool/generate_license_txt.dart` and commit the result.',
      );
    });

    test('the .txt contains no Markdown syntax', () {
      // Belt-and-suspenders: even if the generator and the .iss drift, the
      // licence page must never show raw Markdown to a user.
      expect(
        licenseTxt.existsSync(),
        isTrue,
        reason: 'packaging/windows/LICENSE.txt is missing.',
      );
      final txt = licenseTxt.readAsStringSync();
      for (final marker in ['<!--', '**', '## ', '# ']) {
        expect(
          txt.contains(marker),
          isFalse,
          reason:
              'The licence .txt still contains `$marker` — the installer '
              'would show raw Markdown syntax on the licence page.',
        );
      }
    });
  });
}
