# OciDeck — Checks & CI

> **Status:** procedure, current, with a dated result under *Latest result* · **Status last reviewed:** 2026-11-08 · **Published by:** Stichting LibreKAT

The [Makefile](../Makefile) is the entry point for local checks. The maintainer
runs `make check-full` on the exact pull-request commit and records the result
before merging. This is a maintainer agreement. Pawprint's protection for
`main` blocks direct pushes, restricts who can merge and requires an up-to-date
branch. It has no required status checks.

Pawprint runs a separate secret scan on incoming PR commits. The macOS golden
suite runs on matching pushes to `main`. The Linux suite and freshness checks
run on a schedule. Native builds run when matching paths change on `main`.
The release candidate has its own checks before tagging. Run `make help` for
available commands and see [Continuous integration](#continuous-integration)
for the workflow triggers.

### Transcription evidence (2026-11-17)

The transcription release matrix — which routes are proven on which
platform, with the reproduction command and artefact/model/server hashes
per cell — lives in
[TRANSCRIPTION_RELEASE_MATRIX.md](TRANSCRIPTION_RELEASE_MATRIX.md) (#2947).
Changes under `lib/services/transcription/`, the transcription dialogs or
`web/whisper/` must name which of its probes ran; a green `make check`
alone is not ASR evidence.

### Browser-copy checks and host architecture (2026-11-08)

The browser persistence roundtrip needs a real browser in addition to VM tests:

```sh
flutter test --platform chrome test/browser_storage_web_test.dart
```

It exercises localStorage persistence, package/media roundtrips and save/open/
delete controls. Use the pinned native ARM64 SDK on Apple Silicon: an x64 SDK
under Rosetta was observed hanging at subprocess creation despite a matching
version. A timeout is not passing evidence. See [BUILD.md](BUILD.md).

## The one command

```sh
make check        # format-check + analyze + conventions + method-length + dead-code + coverage + per-file floor
```

The browser regressions need an actual Chrome runtime; the native suite skips
the browser-only tests. Run them explicitly when changing privacy-scan warm-up,
the source-editor check round (`lib/services/deck_source_checks.dart`), SVG
sanitising (`lib/utils/sanitize_svg.dart`) or their platform guards:

```sh
flutter test --platform chrome test/privacy_scan_memo_web_test.dart \
  test/markdown_deck_editor_web_test.dart test/deck_source_checks_test.dart \
  test/sanitize_svg_test.dart
```

`deck_source_checks_test.dart` runs natively as well: there it proves the check
round still leaves the UI isolate. In the browser it proves the round completes
on the main thread instead of throwing on `Isolate.run` after the debounce
(#2764). It makes no off-thread claim for the web.

> **Prerequisite: `cmake` on your `PATH`.** Since the move to `dartcv4` for
> on-device face detection (#870), the native OpenCV binding is built through a
> native-assets build hook, and that hook runs on **every** `dart run` and
> `flutter test` — so on every `make check`. Without `cmake` the gate dies before
> the first test with `Failed to find cmake with version=latest` (the Android
> SDK's own cmake is deliberately rejected, so an Android toolchain alone is not
> enough). Install it from your platform's package manager — `brew install cmake`
> on macOS, `apt install cmake` on Debian/Ubuntu (see
> [Development setup](DEVELOPMENT_SETUP_GUIDE.md)) — and confirm with
> `cmake --version` before running the gate.

> **Running the gate in more than one worktree at once? It queues.** Since
> 2026-08-17 `make check` and `make check-full` run under a gate lock
> (`scripts/gate_lock.sh`): a second run waits for the first instead of
> starting alongside it. It prints which worktree holds the lock and for how
> long.
>
> **Why.** Every worktree of this repo points `.dart_tool/hooks_runner/shared`
> at the same directory, so a fresh worktree does not have to rebuild the
> native OpenCV layer — and cannot, while GitHub answers the archive download
> with an HTTP 429. The price of sharing is that concurrent runs also share one
> native-assets lock and one CMake build directory. Run four at once and you
> get CMake refusing (*"The current CMakeCache.txt directory … is different
> than the directory … where CMakeCache.txt was created"*), a full OpenCV
> rebuild, and then other runs dying on *"Could not acquire the lock …
> TimeoutException after 0:05:00"*. `make check` then fails on a **random**
> gate — dead-code, method-length, coverage — with nothing wrong in the change.
> A gate that points at the wrong place is worse than a slow one.
>
> **The CMake stamp.** An earlier version of this note claimed a worktree
> switch merely re-stamps the CMake cache — "slow but correct". That was
> wrong. Each worktree names the same physical build directory by a different
> path (through the `shared` symlink), and CMake refuses outright: *"The
> current CMakeCache.txt directory … is different than the directory … where
> CMakeCache.txt was created"*. Serialising made it **predictable** rather than
> occasional — every run stamps its own path, so the next one fails for
> certain. The lock therefore clears a cache stamped by another worktree while
> it holds the lock, so nobody is interrupted mid-build. Only `CMakeCache.txt`
> and `CMakeFiles/` go; `_deps` stays, so there is no re-download (GitHub would
> answer it with a 429 anyway). A rebuild after a switch is still slow — that
> part was true.
>
> **The version stamp.** The same loop also clears a cache whose source no
> longer matches the package version pub resolves — after a `dartcv4` bump,
> cmake refuses with *"The source … does not match the source … used to
> generate cache"*, and it does so per configuration hash, so a green
> `dart run` says nothing about `flutter build macos`. That is
> `scripts/prune_stale_hook_cache.sh`, which the desktop `build-*` targets,
> `make sbom` and the release pre-flight run as well; it removes the same two
> things (`CMakeCache.txt`, `CMakeFiles/`) and keeps `_deps`.
>
> **The brake.** Left alone, CMake builds with one job per core and
> `flutter test` starts one worker per core. On a laptop that drew more power
> than the adapter could supply: the battery ran down while plugged in. The
> lock therefore sets `CMAKE_BUILD_PARALLEL_LEVEL` to four below the core
> count, and the suite targets pass `--concurrency=$(TEST_JOBS)` with the same
> default. Both are overridable — `make test TEST_JOBS=18` on a machine that is
> doing nothing else, or your own `CMAKE_BUILD_PARALLEL_LEVEL`. Deliberately
> *not* `nice`: priority redistributes CPU time, it does not lower power draw.
>
> **Writing the output to a file? Make the name unique.** Three separate gate
> runs in this repo have written to the same `check1.log` in a shared scratch
> directory and read each other's results — one nearly reported another
> worktree's green as its own, another nearly "fixed" a failure from a
> different branch. Put the worktree name or `$$` in the filename.
>
> **What it still does not fix.** A worktree switch rebuilds OpenCV. To avoid
> that, give a worktree its own `.dart_tool/hooks_runner` (roughly 2 GB, and it
> needs the download to work) instead of the shared symlink — the lock notices:
> with a real directory instead of a symlink, the scope is that worktree alone
> and nobody waits.
>
> **Escape hatches.** `OCIDECK_NO_GATE_LOCK=1` skips the lock (a CI runner has
> one worktree, so there is nothing to queue for);
> `OCIDECK_GATE_LOCK_TIMEOUT=<seconds>` bounds the wait (default 5400, and it
> exits 75 with the path of the lock to remove if you are sure it is stale). A
> lock whose holder process is gone is released automatically — an aborted run
> does not block the machine.

Run `make check` before pushing. For the maintainer's full pre-merge run,
including licences and dependency health:

```sh
make check-full   # check + licenses + sbom-verify + deps-check + check-web + deps-outdated
```

### `make check-release`

The local release pass runs before the candidate is built. It can still
stop a release without consuming a version tag. The unattended
`release_auto.sh` route runs it and then waits for the candidate workflow on
the exact merged `main` commit; only a verified candidate can be tagged.
```sh
make check-release   # check-full (blocking) + an advisory ZAP/DAST scan of the live host
```

It runs everything in `check-full` as a hard gate, then a
[`make dast`](#make-dast-advisory) baseline against the live host
(`DAST_LIVE_URL`, default `https://ocideck.librekat.nl/`) as an **advisory**
step: a ZAP warning is something to weigh and, if real, file as an issue — not
something that reddens the command. If `colima` is installed but stopped, this
starts it rather than requiring a separate step before every tag (it's
idempotent — a no-op if already running); only if no container runtime is
reachable even after that does the DAST step skip itself. Also glance at open
`security`/`privacy` issues on the tracker before you tag. The unattended
`release_auto.sh` route starts and follows the Linux gate itself.

## Localisation helpers

Every translatable string must exist in all 31 languages, so adding one used to
mean editing 31 files by hand. Two helpers remove that toil:

```sh
make add-l10n SPEC=strings.json  # insert d('…') strings into every language
make l10n-check                  # fast l10n gate: dup keys + coverage + passthrough + format
```

`make add-l10n` reads a JSON spec (Dutch source → per-language translations; the
format is documented in `tool/add_l10n.dart`), inserts each string into that
language's additions overlay, `dart format`s the result, skips anything already
present, and whitelists any `unchanged` loanwords. `make l10n-check` runs just
the l10n parts of `make check` (the duplicate-key and per-language coverage
guards, English and Dutch pass-through checks, plus formatting), handy while
iterating on translations.

### `make check-l10n-orphans`
- **Runs:** `dart run tool/check_l10n_orphans.dart` (`--list` prints every
  finding with its line in `lib/l10n/translations/en.dart`)
- **Covers:** the *other* direction of the translation promise. `l10n-check` and
  `app_localizations_test.dart` guard that every key in use exists in all 31
  languages; nothing asked whether a key is still looked up at all. Each orphan
  costs 32 lines of upkeep for text no one ever sees.
- **How it measures:** the keys come from the three maps in
  `lib/l10n/translations/en.dart`, read via the AST. A key counts as *in use*
  when it appears either as a Dart string literal (AST again, so adjacent
  literals split across lines and escaped quotes count) or as literal text
  anywhere in `lib/`, `test/`, `tool/`, `assets/` or `web/`. That second rule is
  what catches the third lookup route: `AppLocalizations.sourceFor(lang,
  labelNl)`, used by the improvement module for labels that live in
  `assets/improvement/templates/` and in the baked
  `improvement_templates_floor.g.dart` — "Bedreigingen" is in no Dart literal
  and is very much in use.
- **Not evidence on purpose:** `docs/`, the README and the CHANGELOG (prose
  *describes* the app, it does not look a key up — two of the three
  hand-confirmed orphans are quoted in the CHANGELOG); `tool/*_l10n_spec.json`
  (the *input* to `make add-l10n`, which created the key); the translation
  tables themselves; and the gate's own two files, which name keys in comments
  and expectations.
- **Deliberately silent about:** a key that happens to occur as a *substring* of
  another string ("treffer(s)" inside "meer treffer(s)"). The textual rule is
  coarse on purpose — this gate may miss an orphan, but it must never send
  someone hunting for a key that is actually in use.
- **Why `check-full` and not `check`:** the evidence is textual, not a type
  check — the gate knows a key occurs somewhere, not that it is executed. A
  judgement like that does not belong in the gate that stops every commit, where
  a false finding costs everyone time over something that is not a defect (an
  unused key breaks nothing; it only dilutes upkeep). The part that *does* touch
  every commit is the ratchet: `orphanBaseline` may fall, never rise, so a key
  added and never called fails the check.
- **Failure means:** a key was added that nothing calls — call it or leave it
  out. If it *is* used along a route the gate cannot see, widen `useRoots` /
  `textExtensions` in `tool/check_l10n_orphans.dart`; do not raise the baseline.

### `make check-l10n-parity`
- **Runs:** `dart run tool/check_l10n_table_parity.dart` (`--list` prints every
  gap with the languages that miss the key and the ones that carry it)
- **Covers:** the only translation gate that compares the tables *with each
  other* instead of against usage in `lib/`. Every key present in one language
  must exist in all of them, whether or not anything looks it up right now.
- **Why it was needed:** `l10n-check` and `app_localizations_test.dart` reason
  from `d('…')` literals found in `lib/`, and `check-l10n-orphans` asks whether a
  key is still fetched. A key that sits in the tables but is momentarily looked
  up nowhere slips through both, and may then exist in one language and be
  absent in another with nothing complaining. That is exactly what #1520 turned
  up: six languages (de, es, fr, fy, it, pap) had been missing four source keys
  for a while and nobody noticed.
- **How it measures:** the keys of the three top-level maps per language file,
  read via the AST. They form **two** families, not three:
  `_strings<Lang>` (the `t()` table) on one side, and `_dutchSource<Lang>` plus
  `_dutchSourceAdd<Lang>` on the other — those two are one namespace, because
  `make add-l10n` writes into the additions overlay while `d()` reads from both,
  and where the cut between them falls differs per language purely by history
  (most sit at 1266/2014, de/es/fr/it at 501/2777, tr at 1949/1331). Comparing
  them separately would report over a thousand meaningless differences per
  language.
- **The `nl` exception:** Dutch is the source language. `d('Opslaan')` returns
  `'Opslaan'` for `nl` without consulting a table, so `nl.dart` carries no
  Dutch-source tables at all and is left out of that family. It does take part in
  the `_strings*` family, where `t()` genuinely needs a Dutch value.
- **Why `check` and not `check-full`,** unlike its sibling
  `check-l10n-orphans`: this is an exact set comparison, not a textual
  heuristic. There is nothing to interpret, so no false finding is possible and
  no baseline is needed — zero is the only state. It reads 32 files and is done
  in a second, which is affordable in the gate that stops every commit.
- **Failure means:** a language drifted out of line. Fill the gap with the
  translation from a language that does have the key, or remove the key
  everywhere if it is a leftover — if it still sits in only one language, that is
  the likelier reading.

### `make check-l10n-passthrough`
- **Runs:** `dart run tool/check_l10n_dutch_passthrough.dart` (`--list` groups
  every finding by key, `--by-lang` counts them per language)
- **Covers:** the *third* direction. `l10n-check` asks whether a value is
  present, `check-l10n-parity` whether the key exists everywhere, and
  `test/l10n_untranslated_test.dart` whether that value is not simply the
  **English** sentence. Nothing asked whether it is the **Dutch source**. #1524
  found 44 such keys in `tlh.dart` alone — including a whole LibrePlan-connector
  block of full sentences — and that same block sits untranslated in thirty
  languages.
- **How it measures:** two families, read via the AST. In the `d()` tables
  (`_dutchSource*` plus `_dutchSourceAdd*`) the key *is* the Dutch source, so a
  pass-through is `key == value`. In the `t()` table (`_strings*`) the key is a
  name, so the source comes from `_stringsNl` and a pass-through is
  `value == _stringsNl[key]`. `nl` itself never counts: there the value *is* the
  source.
- **Only from three words up:** exactly the trade-off in
  `test/l10n_untranslated_test.dart`, for the same reason. Single words are
  identical wholesale without anything being wrong — `Logo`, `Audio`, `Mermaid`,
  `Gantt`, `OK`. Without the threshold the gate finds 1,800 and is wrong about
  most of them; that is not a gate but noise, and noise gets clicked away. The
  price is stated plainly: an untranslated source string of one or two words
  slips through.
- **Exceptions go per key, never per language:** see `loanKeys`. The criterion
  is strict — the Dutch source sentence contains no translatable Dutch word at
  all: a proper name, a fixed technical term, a formatting placeholder, or an
  English phrase Dutch itself borrowed untranslated (`Access key ID`,
  `Sprint review / demo`, `P {pitch}  B {bank}`). Only then is equality evidence
  that the translator picked the right term rather than evidence that he did
  nothing. An exception phrased per language ("xx may have this") says something
  about the translator and covers up the next mistake in that same language; an
  exception per key says something about the *source sentence*, and that stays
  true. What that costs is stated too: a key listed there is silent for every
  language, including ones in another script that would transliterate it.
- **Why it now runs in `check`, `check-static` and `l10n-check`:** at
  introduction the heuristic found 394 rows, so it first lived in `check-full`
  behind a shrink-only baseline. The cleanup reached the intended baseline of
  zero. Leaving the command only in the late release pass after that could let a
  Dutch source sentence reach `main` and stop only while cutting a release. The
  three-word threshold and reasoned `loanKeys` exceptions remain the noise
  filter; every new finding must now be translated or deliberately classified
  before merge.
- **Failure means:** another language or another block started passing the Dutch
  source through. Translate it. If there is genuinely nothing to translate, add
  the **key** to `loanKeys` with its reason — not the baseline.

## How intensively is it tested?

To give a sense of scale. These are counts from one moment, and they only grow,
so read the date with them:

| Metric | Counted on 2026-07-22 |
| --- | ---: |
| Automated tests in the suite | **5587** (excluding the `golden` tag) |
| Test files under `test/` | **512** |
| Source files under `lib/` | 613 excl. the 32 translation files (indexed in [`SOURCE_MAP.md`](SOURCE_MAP.md)) |
| Line coverage (enforced floor: 80%) | **86.2%** — 46 761 of 54 264 lines, 545 instrumented files |

*(Corrected 2026-07-22: this table said "~4570 / ~435 / ~564" and called them
"point-in-time figures" without saying which point in time, so there was no way
to tell how far they had drifted. They are now dated, and re-counting them is
part of the procedure under [Latest result](#latest-result).)*

*(Re-counted 2026-07-22, later the same day: the figures above were from an
earlier commit and already read 4852 / 450 / 574 / 82.5%. These counts are
deliberately **not** guarded by a test the way the constants further down are —
they are a snapshot of one moment, and a gate over them would redden the build
on every new test file. The date is the guard: read it, and re-count rather than
believe.)*

Coverage is a floor **and** a census: `make coverage` also fails when a `lib/`
file appears in no test at all. Such a file is not 0% — lcov never records it,
so it sits outside the fraction entirely and the percentage alone can never see
it (see [`make coverage`](#make-coverage)).

`make check` runs the **entire** suite — there is no "smoke subset". The tests
span unit (model/parsing/state), widget (every slide editor, the dialogs, the
panels, the live preview and the fullscreen presenter's keyboard handling) and
service-level (export, file IO, sanitisation) layers, plus the enforced
localization and security guards listed below. The release candidate runs `make check-no-coverage` and the Mac golden suite
before any tag. The maintainer records the local `make check-full` result before merging.

---

## Latest result

The sections above and below describe the procedure; this one records what came
out of it, the way [`LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md) records its
own last run. A dated outcome next to a repeatable command is the difference
between "we check this" and "we checked this".

The preceding feature change passed `make check-full` on 2026-11-08 at
`8b98659a3`: 15,223 application tests, 86.6% line coverage and the configured
per-file floor. This is a dated result, not a promise about every subsequent
checkout. External reference refreshes that were unreachable remained unknown;
see the gate’s existing treatment of external-source availability.

The run used the official native ARM64 Flutter 3.47.7 SDK (Dart 3.13.5).

### Historical result (2026-07-23; duration sample updated 2026-09-01)

The following evidence describes the toolchain and gate at those dates, not
the current version or current suite size.

**Run on 2026-07-23**, on macOS (arm64), on this exact toolchain:

```
Flutter 3.44.7 • channel stable • https://github.com/flutter/flutter.git
Tools • Dart 3.13.0
```

**This was the pinned toolchain at that date.** Until 2026-07-23 this section
recorded `3.44.2 • [user-branch] • unknown source` — an unofficial build, with
its binaries under a directory named for a third version again — against
documents that all named a pinned release. Because the gate did not run in CI
until 2026-07-23 (#751), that machine was the only place `make check` had ever
run, so every green gate this
project rested on had been produced by a toolchain nobody else could reproduce.
It is now the official stable SDK, hash-verified before unpacking; see
[Toolchains of record](#toolchains-of-record) for how, and `make check-toolchain`
for what now keeps this paragraph from going stale again (#598).

**The whole gate takes about five minutes.** Measured 2026-09-01 on the machine
above: the test suite (11 041 tests, 1 skipped) finishes in 4:00, and the checks
around it — format, analyze, conventions, method length, dead code, hardcoded
text, two coverage passes, and (on macOS) the golden visual-regression suite —
bring it to roughly five. Worth stating, because "11 000 tests plus a coverage
floor plus eight ratchets plus goldens" reads like half an hour, and a
contributor who assumes that never runs it.

| Command | Outcome |
| --- | --- |
| `make check` (the whole gate) | pass — exit 0 |
| `flutter test --test-randomize-ordering-seed random --exclude-tags golden` | pass — 11 041 tests, 1 skipped |
| `dart run tool/coverage_summary.dart --min=80 --require-instrumented` | pass — 87.1% (87 721/100 751 lines, 1026 instrumented files); no `lib/` file outside the census |
| `dart run tool/coverage_summary.dart --per-file-floor` | pass — 0 files below the per-file floor |
| `dart run tool/check_licenses.dart` | pass — 187 packages, all recognised open-source ([`LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md)) |

**What this run did not cover.** `make check` ran in full, so `format-check`,
`analyze`, `check-conventions`, `check-method-length`, `check-dead-code` and
`check-hardcoded-text` are included above; `check_licenses` was run separately in
the same working copy. The `check-full` extras (`sbom-verify`, `deps-check`,
`check-web`) and the advisory scans (`sast`, `shellcheck`, `dast`, `trivy`,
`check-secrets`) were **not** run here, so this table says nothing about them. It is a snapshot,
not a certificate: the only run that means anything for a given commit is the one
you do yourself before pushing it.

One of these numbers is a floor rather than an achievement: 86.2% sits above an
80% floor that is a ratchet, meant to be raised as coverage improves rather than
treated as a target already met. The per-file floor no longer carries a budget —
until 2026-07-22 this table read "19 files below the floor, against a budget of
21", and that budget was removed the same day (see
[`make coverage-per-file`](#make-coverage-per-file)). Zero below the floor is
now the only passing state.

---

## All checks at a glance

| Check | Verifies | In `make check` | In `check-full` | Pawprint execution | Before merge |
| --- | --- | :---: | :---: | --- | --- |
| [`make format-check`](#make-format-check) | Code is `dart format`-clean | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make analyze`](#make-analyze) | No analyzer/lint/type issues (`--fatal-infos`) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-conventions`](#make-check-conventions) | No `print()`; no raw control bytes; bare `catch (_)`, raw-colour, layering, file-size, class-size, FilePicker-gate & fixed-delay ratchets; `Isolate.run` web gate | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-audience-boundary`](#make-check-audience-boundary) | Every output channel classified: audience surface (needs `AudienceDeck`) or deliberately source-faithful | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-method-length`](#make-check-method-length) | Per-method length ratchet (AST, max 150) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-dead-code`](#make-check-dead-code) | No orphaned `lib/` files (unreachable from any entrypoint) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-hardcoded-text`](#make-check-hardcoded-text) | No visible string in `lib/` bypasses `l10n.d()` | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-comment-language`](#make-check-comment-language) | No plain comment in `lib/` switches language halfway (`mixedCommentBaseline` ratchet) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-dated-claims`](#make-check-dated-claims) | Documented measurements, workflow triggers and assurance inventories match their sources | ✅ | ✅ | Nightly suite and daily freshness | Maintainer agreement |
| `make check-rtl-inventory` | Source counts for LTR layout and both accessibility guides agree | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-toolchain`](#make-check-toolchain) | The running Flutter is the pinned official stable, and is recorded here | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-linux-deps`](#make-check-linux-deps) | Every pkg-config module a plugin requires on Linux has a package that every build environment installs, and the linked ones are runtime dependencies of the `.deb`/PKGBUILD | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-version-bump`](#make-check-version-bump) | The version in `pubspec.yaml` is at most one canonical semver step above the last release tag | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-sbom-version`](#make-check-sbom-version) | Every committed SBOM file names the current `pubspec.yaml` version (`X.Y.Z+B`) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-packages`](#make-check-packages) | Every package under `packages/` is unpublished, named like its directory, free of Flutter and of platform imports (`dart:io`/`ui`/`html`/`js`), on the root's SDK constraint, carries a copy of `LICENSE.md`, is used by the app, and stays under the file-size ceiling with no bare `catch (_)` | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make test-packages`](#make-test-packages) | The tests of every first-party package, in random order, plus its coverage floors (average, every `lib/` file in a test, per file) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make test-age-interop`](#make-test-age-interop) | Builds the pinned reference `age` (Go, network) and runs the interoperability test of the sealing layer against it | — | — | — | Manual |
| [`make check-collab-field-parity`](#make-check-collab-field-parity) | Every field on `Slide` is accounted for in the collaboration surface — synced, deliberately excluded with a reason, or on the shrink-only debt baseline | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-roundtrip-field-parity`](#make-check-roundtrip-field-parity) | Every Slide and ThemeProfile field has an executable storage case or a reasoned transient exclusion; includes document style selection | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make test-app-journey`](#make-test-app-journey) | Shared native short PR and full nightly scenario set, exact-source Windows mirror bridge | — | — | Matching PRs and nightly on Linux, macOS and Windows | Required for app-journey changes |
| [`make test-desktop-smoke`](#make-test-desktop-smoke) | Real desktop app processes: open/add/save/native close/reopen, plus the macOS Cmd+Q dirty-work guard | — | — | Short PR journey on all platforms; full set nightly | Required for desktop lifecycle changes |
| [`make test-desktop-roundtrip`](#make-test-desktop-roundtrip) | Every slide type, all persistent fields, Markdown/package reopen, rename/move/Save as, six native processes | — | — | Short PR journey on all platforms; full set nightly | Required for storage and file-operation changes |
| [`make check-translated-mermaid`](#make-check-translated-mermaid) | No machine-translated `docs/NAME.<lang>.md` carries a `mermaid` diagram byte-identical to the English base | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-untranslated-templates`](#make-check-untranslated-templates) | No `assets/templates/<id>.<lang>.md` carries a line that stands in the English base and not in the Dutch source (two-word threshold, `allowedCognates` exemptions) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make translate-docs-check`](#make-translate-docs-check) | Every shipped doc variant (`shippedDocLanguages`) exists, is registered and carries the same section structure as its English source; no variant drifts or dangles, and no excluded document was translated | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make test`](#make-test) | Full unit/widget suite passes (randomised order) | ✅ (via `coverage`) | ✅ | Nightly suite | Maintainer agreement |
| `make test-golden` | macOS visual regression suite | ✅ (macOS) | ✅ (macOS) | On push to `main` and for a release candidate | Maintainer agreement |
| [`make coverage`](#make-coverage) | Line coverage ≥ 80% floor **and** every `lib/` file is in some test | ✅ | ✅ | — | Maintainer agreement |
| [`make coverage-per-file`](#make-coverage-per-file) | No `lib/` file runs under 34% of its own lines | ✅ | ✅ | — | Maintainer agreement |
| [`make check-l10n-parity`](#make-check-l10n-parity) | Every key present in one language table exists in all of them (no baseline) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make check-l10n-orphans`](#make-check-l10n-orphans) | No growth in translation keys nothing looks up any more (`orphanBaseline` ratchet) | — | ✅ | — | Maintainer agreement |
| [`make check-l10n-passthrough`](#make-check-l10n-passthrough) | No growth in translations that pass the Dutch source through verbatim (`passthroughBaseline` ratchet) | ✅ | ✅ | Nightly suite | Maintainer agreement |
| [`make licenses`](#make-licenses) | Every dependency is open-source | — | ✅ | Daily freshness | Maintainer agreement |
| [`make sbom-verify`](#make-sbom--make-sbom-verify) | Committed SBOM matches the dependency set | — | ✅ | Release and native builds through their build targets | Maintainer agreement |
| [`make deps-check`](#make-deps-check) | Vendored export JS: integrity + CVEs | — | ✅ | Daily freshness | Maintainer agreement |
| [`make check-web`](#make-check-web) | Web bundle keeps its hardening | — | ✅ | On demand and for a release candidate | Maintainer agreement |
| [`make deps-outdated`](#make-deps-outdated-advisory) | Dependency freshness (advisory) | — | ✅ | — | Advisory |
| [`make catalogs-outdated`](#make-catalogs-outdated-advisory) | Bundled reference data vs upstream (advisory, pre-release) | — | — | — | Advisory |
| [`make check-owasp-catalog-sources`](#make-check-owasp-catalog-sources) | Stable and development OWASP source layout, schema, commit identity and licence | — | — | — | Local release procedure |
| [`make check-secrets`](#make-check-secrets) | No credential-shaped strings in the working tree or in history | — | ✅ | Automatic on PRs to `main` (incoming history), full scan on demand | Automatic PR scan and maintainer agreement |
| [`make sast`](#make-sast) | Semgrep rules over shipped Dart (cert validation, subprocesses, weak randomness) | — | ✅ | On demand | Maintainer agreement |
| [`make shellcheck`](#make-shellcheck) | ShellCheck over the committed shell scripts | — | ✅ | — | Maintainer agreement |
| [`make dast`](#make-dast-advisory) | ZAP baseline over a served build (advisory) | — | — | — | Advisory |
| [`make trivy`](#make-trivy-advisory) | Dart-dep CVEs + committed secrets (advisory) | — | — | — | Advisory |
| [`make check-pins`](#make-check-pins-advisory) | Exact-pinned CI versions — actions *and* scanner binaries — vs their latest release (advisory) | — | — | Daily freshness | Advisory |
| [`make check-branch-protection`](#main-branch-protection) | Live settings match the versioned Pawprint policy | — | — | — | Manual |

The **Before merge** column describes the maintainer's agreement and the
automatic PR scan. Pawprint can show failed PR jobs while still allowing a
merge because the branch has no required status checks. **Nightly suite**
means `linux-gate.yml` on `main`, using `make check-no-coverage`. **Daily
freshness** means `time-degrading-checks.yml`. **On demand** means an explicit
workflow dispatch. See the [workflow trigger table](#pawprint-workflow-triggers)
for the definitions used by Forgejo.

`make check-full` adds licences, SBOM verification, dependency integrity,
secret and SAST scans, and the web build to `make check`.

Enforced inside `make test`: **localization in all 31 languages**, the
**path/SSRF guards**, the **HTML-export sanitisation** invariants (strict
export CSP + injected-`</script>` neutralisation; see
[below](#enforced-behaviours-worth-calling-out)), and **documentation
registration** — the deliberate split between the docs the app *bundles* and the
docs that live *only in the repository*. A bundled doc must be declared in
`pubspec.yaml` **and** surfaced in the in-app reader (so it cannot ship
unreachable); a repo-only doc — the developer-internal set (architecture, build,
checks, source map, API, contributing, dev setup) and every `docs/design/**`
spec — must be in neither. A new `docs/*.md` defaults to *must be bundled*, so
dropping one in fails the gate until it is either registered or listed as
repo-only; the decision is forced, never silent. The
[targeted test groups](#targeted-test-groups) (`make test-contracts`,
`test-preview`, `test-export`, `test-state`, `test-services`, `test-presenter`)
are subsets of `make test` for focused work — not separate gates.

---

## Quality gate

These checks form the static portion of the maintainer’s local validation.

### `make format-check`
- **Runs:** `dart format --output=none --set-exit-if-changed .`
- **Covers:** every Dart source and test file in the workspace.
- **Failure means:** at least one file is not formatted. Fix with `make format`
  (which rewrites files in place), then re-run.
- **Note:** `dart format`'s output is tied to the Dart/Flutter version. The repo
  is pinned to **Flutter 3.50.4** (see [Version pin](#version-pin)); a different
  local version can report spurious drift. Match the pin before reformatting the
  whole tree.

### `make analyze`
- **Runs:** `flutter analyze --fatal-infos`
- **Covers:** the analyzer, lints, and type checks for the app and tests, using
  the rules in `analysis_options.yaml` — which enables `strict-casts`,
  `strict-raw-types`, and `strict-inference`. `--fatal-infos` makes info-level
  diagnostics fail the build, so those strict modes are actually enforced.
- **Failure means:** a warning, lint, info, or type error. **Zero is the bar** —
  read the diagnostics above the final summary and resolve each.

### `make check-conventions`
- **Runs:** `dart run tool/check_conventions.dart`
- **Covers:** these project conventions in `lib/`:
  - **no `print()`** (diagnostics go through the logger in `lib/utils/log.dart`);
  - **no bare `catch (_)`** (silently swallowing errors) — a **ratchet**: a
    baseline count that may shrink but never grow (`catchUnderscoreBaseline`,
    currently **0**), so every swallow routes a named error through
    `logError`/`logWarning`;
  - **raw-colour ratchet** — literal `Color(0x…)` outside
    `lib/theme/app_theme.dart` may shrink but never grow (`rawColorBaseline`);
  - **no raw control bytes** in any `lib/`, `test/` or `tool/` source. A
    control character written as the *byte* rather than as an escape
    (`\u0000`) makes the whole file read as **binary**: `grep` silently skips
    it — no output at all, not "no matches" — and `git diff` shows
    `Bin … bytes` instead of a reviewable diff. A source file invisible to a
    grep audit and unreadable in review is a real hazard in a security tool,
    and the escape costs nothing: the resulting string is byte-identical;
  - **layering ratchet** — `lib/models/` may not import Flutter's UI layer or
    `lib/widgets/` at all (hard **0**), and the count in `lib/services/` may
    shrink but never grow (`serviceUiImportBaseline`, currently **3**). A
    service is the headless core: usable without a widget tree, testable
    without pumping one. `foundation.dart`/`services.dart` are exempt — they
    carry no widget tree.
    Prefer a semantic `AppTheme` token so a palette change — and a future dark
    mode — touches one place instead of dozens;
  - **file-size ratchet** — no file may exceed the line ceiling
    (`maxFileLines`, currently **1000**), except the
    files listed in `fileSizeBaseline` whose ceiling is their size at ratchet
    time. A ceiling may shrink (split the file) but never grow, so large files
    trend smaller instead of creeping bigger. `lib/l10n/translations/*` is
    exempt (those grow with every UI string).
  - **class-size ratchet** — no *class* may exceed **1000** lines either,
    counted over **all `part` files of its library**: the class itself plus
    every `extension … on` hanging off it. This exists because the file ratchet
    counts files, and a `part` split quiets it without anything getting
    smaller — `TabsNotifier` sits at ~2,400 lines across seven parts and
    `_SettingsDialogState` at ~7,300 across twenty-two, every file neatly under
    a thousand while the class kept growing. The unit that costs you is the one
    you have to hold in your head to change it, which is the class, not the
    file. Same number as the file ceiling on purpose: the promise was "no unit
    over a thousand lines", and this restores it for the unit that counts.
    Fifteen classes were already over when the ratchet went in; they sit in
    `classSizeBaseline` with their current size as their ceiling, which may
    shrink (the run prints a tip) but never grow. The key is
    `<library>#<Name>`, not `<file>#<Name>` — an extension in a part counts
    towards the class it extends, and the library keeps two private
    `_FooState`s in different screens from being added together. A baseline
    entry naming a class that no longer exists is reported as well: a ceiling
    without a class covers nothing. Measured by line scan rather than an AST,
    which holds because `make format-check` fixes the layout: a top-level
    declaration starts at column 0 and closes with a `}` at column 0; only
    `'''` strings are skipped, since they are the one thing that can put a
    false closing line there.
  - **FilePicker paths behind a platform gate** — a *call site* in `lib/` that
    takes a filesystem path from the file picker must have a platform gate
    (`kIsWeb`, `supportsLocalProjectFolders` or `isWebPlatform`) **in the same
    method**. Per call site, not per file: a gate in one method says nothing
    about the next, and `image_service.dart` gates `pickImageDetailed` properly
    while `pickVideo` and `pickAudio` sit ungated right beside it. Two shapes count:
    `FilePicker.getDirectoryPath(`, which has no web implementation and returns
    `null` without a sound, and `FilePicker.pickFiles(` whose `.path` is read
    without `withData: true`, which on web hands back a `blob:` URL that points
    nowhere after a reload. `saveFile(bytes:)` is deliberately excluded — in a
    browser that is a download and does what it promises. This is a **ratchet**:
    `filePickerPathBaseline` lists the files that gate at their *caller* rather
    than in the file itself, and it may only shrink; a stale entry is reported
    too, because a baseline that no longer matches reality reads as "someone
    thought about this" when nobody did. The rule exists because a test cannot:
    `kIsWeb` is always `false` under `flutter test`, the flag arrives through a
    conditional import with no injection point, and there is no
    `--platform chrome` target — so a widget test sits green around the broken
    branch. That is how the buttons in issue #150 came back as #506.
  - **`Isolate.run` behind a platform gate** — every `Isolate.run` call in
    `lib/` needs `kIsWeb` (or one of the flags above) in the same method,
    using the same window as the FilePicker rule. On the web the call compiles
    but throws at run time (`dart:isolate is not supported on dart4web`). The
    source-editor check round (#2764) and the sanitising of large imported
    SVGs (#2789) broke this way, while the exports already used
    `kIsWeb ? Future.sync(body) : Isolate.run(body)`. Comment lines and
    `_io.dart` halves of a conditional import are skipped. There is no
    baseline: the rule landed with zero violations.
  - **fixed-delay ratchet for tests** (`fixedDelayBaseline`) — `runAsync(() =>
    Future.delayed(const Duration(milliseconds: 80)))` waits on a guess about
    how long real work takes on this machine, not on the result. Such a test
    passes in isolation and fails under a loaded `make check`, which is the
    most expensive failure mode there is: it gets re-run, passes, and everyone
    concludes it was a fluke. Use `pumpUntil` from
    `test/support/pump_until.dart`, which alternates short steps of real time
    with a `pump` and checks whether the result is *there*, with an upper bound
    so a genuinely stuck future still fails with a readable message.

    The baseline is a per-file count of the wait points that still exist; it
    may shrink but never grow, and a file that drops below its entry is
    reported so the win gets locked in. Two kinds of entry live in it and the
    comments keep them apart: deliberate exceptions (a queue draining, an
    isolate that must start inside `runAsync` — the reasons are written out in
    `pump_until.dart`) and debt still to be converted.

    **This gate measured almost nothing between 2026-07 and 2026-09-01.** It
    was a regular expression looking for the bare spelling `Future.delayed(`
    and reading 400 characters past the `runAsync(`. Three blind spots followed
    from that, and all three had already cost red gates:

    1. **the type argument** — 126 of the 129 wait points in `test/` are written
       `Future<void>.delayed(`. The gate saw 3 of 129 and reported green while
       `image_carousel_delete_test` failed the linux gate nine times in twelve
       days;
    2. **the reach** — one `pumpWidget` with a widget tree in it is longer than
       400 characters, and that is exactly where the failing wait point sat;
    3. **the detour** — a wait point inside a helper *called* from a `runAsync`
       block is not lexically inside it. `callout_reveal_test._pumpOverlay` had
       that shape and was never seen.

    The measurement therefore runs over the AST (the `analyzer` package, as
    `check_method_length` already did), with a call graph within the file: a
    `runAsync` counts when it reaches a fixed wait directly, or through a helper
    declared in the same file. Comments and string literals fall away by
    construction — the parser makes no call nodes out of them — so the two text
    filters this used to need are gone, and so is the risk that the gate trips
    over its own documentation. A file that fails to parse is reported rather
    than skipped: "silently measuring nothing" is the failure mode that made
    this gate useless for six weeks, and it must not recur quietly.
    `test/fixed_delay_ratchet_test.dart` holds all three blind spots as cases.

    What the gate still does *not* cover is a guess measured in **frames**
    rather than wall-clock — two bare `pump()` calls and then an assertion that
    an async fallback has happened. That shape failed the gate five times in
    `document_editor_screen_test`; it is fixed there, but no gate would catch
    the next one.
  - **suppressed SAST findings ratchet** — `// nosemgrep:` comments in `lib/`
    may shrink but never grow (`nosemgrepBaseline`, currently **1**). One
    suppression is a judgement; ten is a habit, and then a green `make sast`
    means nothing. The count lives here rather than in semgrep itself because
    `make sast` needs an external binary and is not part of `make check`, so a
    suppression would otherwise only be visible to whoever happens to have
    semgrep installed. The single entry today is the `chmod` in
    `lib/services/disk_traces.dart`: the rule guards network traffic that
    NetGuard cannot see, and `chmod` is not network-capable.
- **Failure means:** route the diagnostic through `logError`; **or** replace the
  literal colour with an `AppTheme` token (then lower `rawColorBaseline`); **or**
  split the oversized file (then lower its `fileSizeBaseline` entry — the run
  prints a tip), or deliberately raise the entry with a reason; **or** — for an
  oversized class — move real behaviour out (to a service, a separate class or a
  widget) rather than into another `part`, since a `part` split leaves the class
  the same size and this ratchet says so; **or** — if you removed a
  `catch (_)` — lower `catchUnderscoreBaseline` to lock it in.

### `make check-audience-boundary`
- **Runs:** `dart run tool/check_audience_boundary.dart`
- **Covers:** the **privacy projection boundary** (`docs/design/OCIWACHT.md` §6).
  Only `PrivacyProjection` can mint an `AudienceDeck`, so a surface that demands
  that type cannot be handed unredacted text — the compiler refuses it. The open
  question is *which* surfaces must demand it, and until 2026-07-22 that was a
  list of four hard-coded entry points. A fifth output channel was invisible to
  the gate: exactly the fail-open shape §6.0 warns about.
- **How it measures:** the **`analyzer` package's AST**. It flags every
  declaration that takes slide content (`Deck`, `List<Slide>`, `AudienceDeck`,
  `ExportBundle`) **and** reaches an artefact primitive in its own body —
  `FilePicker.saveFile`, `Clipboard.setData`, `toImage`/`toByteData`, or the
  atomic write helpers. Each hit must appear in `_registry` classified as one of
  two kinds, with a written reason:
  - `audience` — hands content to a **recipient**. Must take an `AudienceDeck`
    or `ExportBundle`; a raw `Deck` here is a leak.
  - `source` — writes the **source** back for the user, verbatim. Redacting here
    would be the bug: a `.ocideck` package is the user's project, and §6.0 says
    in so many words that the deck goes to the `.md` one-to-one.
- **Why it classifies rather than decides:** the two kinds look identical to a
  static rule — same parameter, same primitive, opposite requirement. Inverting
  the naive way (suspect every raw `Deck`) yields 208 parameters across 67 files,
  which is noise, not signal. So the gate does not answer the question; it
  refuses to let the question be skipped. A new output channel breaks the build
  until someone writes down which side it is on.
- **Blind spot, stated plainly:** a surface that delegates the write two layers
  down and itself only passes strings is not seen — the analysis is per
  declaration, not across the call graph. The layer that finally touches the
  primitive *is* seen, as long as it still holds the slide content.
- **Failure means:** classify the new channel in `_registry` (kind **and**
  reason); or give the registered audience surface back its `AudienceDeck`; or
  update a registration that went stale when something was renamed.

### `make check-method-length`
- **Runs:** `dart run tool/check_method_length.dart`
- **Covers:** a **per-method/function-length ratchet** — the per-declaration
  sibling of the file-size ratchet. No method, top-level function or constructor
  body may run longer than `maxMethodLines`
  (currently **150**) lines (signature through closing brace, excluding the
  doc comment), except the declarations listed in `methodLengthBaseline` whose
  ceiling is their length at ratchet time. A ceiling may shrink (split the
  method) but never grow.
- **How it measures:** the **`analyzer` package's AST**, not a text heuristic,
  so closures, multi-line signatures and `=>` bodies are counted correctly.
  Keys are `path::Enclosing.name`, stable across line edits. Local functions
  count toward the method that holds them. `lib/l10n/translations/*` is exempt.
- **Failure means:** extract helpers or sub-widgets to shrink the method (then
  lower its `methodLengthBaseline` entry — the run prints a tip), or deliberately
  add/raise the entry with a reason.

### `make check-dead-code`
- **Runs:** `dart run tool/check_dead_code.dart`
- **Covers:** **orphaned files** — the analyzer's blind spot. `flutter analyze
  --fatal-infos` already fails on unreachable statements, unused imports/locals/
  fields and unused *private* elements, but a whole `.dart` file (or a public
  symbol) that nothing imports stays green forever. This check builds the `lib/`
  import graph and walks it from every top-level `main(`; any file reachable via
  `import` / `export` / `part` from none of them is dead.
- **How it measures:** static directive scan — **both** branches of a conditional
  import (`import 'x.dart' if (dart.library.io) 'y.dart'`) count as edges, `part`
  files are pulled in by their parent, and `package:ocideck/…` resolves to `lib/`.
  An unparsed/comment URI can only *add* an edge, so the check errs toward missing
  a dead file, never toward failing on a live one.
- **Failure means:** delete the orphaned file, wire it in, or — for a deliberate
  dynamic entrypoint the static walk can't follow — add it (with a reason) to
  `deadCodeAllowlist` in `tool/check_dead_code.dart`.
- **Not covered:** unused *public symbols* inside a live file (high false-positive
  rate: generated l10n, test-only use). Use `make fix` (`dart fix --apply`) to
  sweep the analyzer-visible kinds; `make analyze` then enforces the result.

### `make check-comment-language`
- **Runs:** `dart run tool/check_comment_language.dart` (`--list` prints each
  block with the words that were counted)
- **Covers:** the CONTRIBUTING rule *"Dutch or English, but never both in one
  comment"* — for plain `//` comments. A block that switches language halfway
  does not read; the codebase being bilingual is a choice, finishing one thought
  in two languages is not.
- **How it measures:** comment tokens from the `analyzer` (not lines that look
  like `//`), grouped into blocks — consecutive lines are one thought, a blank
  line or a switch between `///` and `//` starts a new one. Inside a block,
  backticked spans, quoted strings and URLs are dropped, and the rest is counted
  against two vocabularies of function words that exist in one language only.
  Words that exist in both (`in`, `is`, `of`, `over`, `we`, `was`, `die`, `van`,
  `door`) are deliberately absent from both lists: one of those turns every
  English block into a half hit. A block counts as mixed at **two distinct
  markers of each** language — one English word in a Dutch block is nearly
  always a quoted term, not a language switch.
- **Not covered on purpose — dartdoc.** CONTRIBUTING also prescribes that new
  public types in `lib/models/` and `lib/services/` carry *English* dartdoc,
  while the reasoning below it stays in the working language. An English summary
  line above a Dutch paragraph is therefore the prescribed form, not a
  violation, and it is what 37 of the 47 raw hits were on 2026-07-23. A gate
  that fines the contributor guide is a gate that gets switched off.
- **Why this heuristic and not a language classifier.** CONTRIBUTING notes that
  a language heuristic wrong 5% of the time is worse than no gate. That holds
  for *classifying* ("is this block Dutch or English?"), where every block needs
  an answer and every doubt counts. Mixing detection is the other question: it
  stays silent unless there is hard evidence of both, so doubt produces silence
  rather than a false alarm.
- **`mixedCommentBaseline`, and those blocks are not being cleaned up.** CONTRIBUTING forbids
  rewriting existing comments only to change their language — thousands of lines
  of noise with somebody else's reasoning under your name in `git blame`. They
  fall away as those blocks get edited for other reasons. Every one of them was
  hand-checked when the ratchet was set, and every one is real.

### `make check-dated-claims`
- **Runs:** `dart run tool/check_dated_claims.dart`, and with
  `--tegen-de-klok` adds the staleness checks.
- **Covers:** claims about a *measured* quantity — how long something of ours
  takes. This document promised on two lines that a red `main` surfaces well
  under the time it actually takes; on 2026-09-03 the measured median from merge
  to verdict was 54 minutes. The claim was true when it was written and stepped
  up around 2026-08-23 without this repository changing. Nothing saw it, and
  nothing could: there was no date to check against.
- **Why this is its own class.** The gates on the code are strong, and
  `docs_claims_match_code_test.dart` holds the numbers that have a constant
  behind them. A duration has no constant. It decays while the tree stands
  still, which makes it the documentation counterpart of
  `check_reference_data.dart` — the same question, asked about our own
  measurements instead of somebody else's releases.
- **How it measures — two halves, and the second keeps the first honest.**
  `gemetenBeweringen` is the register of live claims: where each one sits, what
  was measured, when, and how to measure it again. Each entry carries a literal
  anchor that must still appear in the document, and that anchor contains the
  measurement date, so the register and the prose cannot drift apart on the one
  number that matters. `looptijdBasislijn` then counts *every* duration
  expression in `docs/CHECKS.md`, `CONTRIBUTING.md` and `docs/BUILD.md`. Without
  that second half the register would only guard what somebody remembered to add
  to it, and the next undated promise would be exactly as invisible as the last.
  A new expression fails the gate with a choice: measure it and register it, or
  put it on the baseline because it is history.
- **Word forms count too.** The claim that caused this gate carried no digit at
  all. A pattern that only looks for `\d+ minutes` would never have seen it, so
  `half an hour`, `about an hour`, `an hour or so` and `a few minutes` are in
  the pattern by name.
- **Not covered on purpose — placement.** The baseline is a multiset of
  expressions, not a set of locations. Removing one `22 minutes` from a file and
  adding another elsewhere in the same file passes silently. That is the price
  of a counter that does not sit on line numbers, which would fail on every
  reflow of a paragraph and get switched off within a week. The limit is written
  down here because a gate whose blind spot nobody knows gets taken for more
  proof than it delivers.
- **Workflow triggers.** The check compares the [workflow trigger table](#pawprint-workflow-triggers)
  with the `on` definitions under `.forgejo/workflows/`. To update it after
  changing a trigger, run `dart run tool/check_dated_claims.dart --write-workflows`
  and review the affected enforcement description.
- **Assurance inventory.** New raw HTTP clients, changes to allowed sink paths
  and added service modules ask for review of the model and scope. The daily
  freshness run checks the review dates of the ASVS and risk dossiers.
- **Staleness.** Whether a measurement is past
  its shelf life changes without a commit, so it runs daily in
  `.forgejo/workflows/time-degrading-checks.yml` and not in this gate. Were it
  here, some unrelated pull request would one day fail on a claim its author
  never touched, and the answer to that is always to disable the gate.

### `make check-hardcoded-text`
- **Runs:** `dart run tool/check_hardcoded_text.dart` (`--list` prints the full
  inventory per area, for clean-up batches)
- **Covers:** the first half of the localisation promise — that every visible
  string actually passes through `l10n.d('…')`. `test/app_localizations_test.dart`
  guards the second half (every `d('…')` exists in all 31 languages), but nothing
  guarded that a string reached `d()` at all. The gap sat in the indirect
  hand-offs: `EditorField` calls `l10n.d(widget.label)`, so
  `EditorField(label: 'Titel (H1)')` at the call site is invisible to a scanner
  that only looks for `d('…')`.
- **How it measures:** an AST dataflow, run backwards from two separate seed
  sets — the parameters of `d()`/`t()`, and the raw Flutter sinks that put text
  on screen unchanged (`Text`, `Tooltip`, `Semantics`, `InputDecoration`, …).
  A parameter that is passed on to a known sink becomes a sink itself, which is
  how `EditorField.label` is found without anyone listing it. A literal that
  reaches only the first set is a **source key** (legitimate: it is a `d()`
  argument, one call further along); one that reaches the second is a violation.
  The *type* decides, not the parameter name — `title:` on a `MastgTest` is
  reference data, not interface text.
- **Not covered on purpose:** `_contentHomes` in the tool is the escape list
  for files that carry deck *content* rather than interface text — strings that
  land in the author's saved file and get typed over, where translating them
  would make a document's text depend on the menu language it was created in.
  It listed the `lib/models/deck_template*.dart` builder files until #622 moved
  that content out of Dart entirely, into a Markdown document per language
  under `assets/templates/`; the list is empty now, and the template register
  that remains in `lib/` carries only l10n source strings and falls under the
  gate like everything else. *(Corrected 2026-07-23.)*
- **Failure means:** route the string through `l10n.d('…')` — and remember the
  translation gate then wants it in every language.

### Linux X11 and Wayland session probes (#3210)

`linux-start-smoke.yml` builds one release bundle and fans it out to two named
`desktop-session` matrix jobs: `x11` and `wayland`. Both run automatically on
matching pull requests and pushes to `main`, and on manual dispatch. A
failure in one session does not cancel the other. The default run no longer
requires a `desktop_window` input to exercise native windows.

Both jobs use `scripts/run_linux_window_probe.sh BACKEND APP EVIDENCE`. X11
runs in private Xvfb with Openbox. Wayland runs Sway's headless compositor with
XWayland disabled and two outputs at scales 1 and 2. Each app gets a disposable
home, runtime and Secret Service session. The selected GTK backend and session
are explicit; the other display protocol is removed from the app environment.

The X11 job also runs [a GTK test](../test/fixtures/linux_presentation_window.cc)
in Xvfb. It moves the frame of a reparented window to the other screen position
and back while the client stays at the same offset inside that frame. Each
lookup must return the new desktop coordinates (#3695).

The shared probe waits 40 seconds by default for a window condition. It waits
90 seconds for the first rasterized frame and for the visible native window,
and 60 seconds for an opened deck. The mpv compatibility test in the
`linux-start` job allows 45 seconds for each of its three probe subprocesses.
Those budgets were raised after the same checks passed on a quiet runner and
timed out under load (#3738). `test/linux_session_workflow_test.dart` keeps
the default wait from falling below 40 seconds and those mpv timeouts from
falling below 45 seconds.

The shared probe requires a recorded first rasterized frame, rejects startup
errors and the startup watchdog, and requires the process to remain alive.
It then checks native geometry and visible Flutter content over A/B/A changes,
clicks Settings with native input and observes a cursor change over search.
Wayland moves the window between 100% and 200% outputs in both directions.
`session.json` records the backend, display, app hash, source commit and startup
result; screenshots, startup/app/compositor logs and `result.json` are uploaded
per backend even after a failure. This is software-rendered headless coverage;
it does not establish compatibility with every GPU or desktop compositor.

Manual dispatch with `wayland_regression=true` additionally builds without the
`follow_subsurface_scale(view)` connection. A green baseline must precede it,
and it is accepted only when the native probe fails on visible content/geometry
after moving to the other-scale output. A static pin failure or startup crash
cannot satisfy that counterfactual. The ordinary static workaround checks remain.

### Presenting on two screens under Wayland (#3323)

Closing a second Flutter engine on the pinned Linux SDK can stop the editor
from repainting. On GTK's Wayland backend, the two-screen presentation route
offers presentation in the current window or the existing offline HTML export
when the deck or document is eligible. The in-window option keeps the native
window geometry and avoids a GTK fullscreen transition. X11 uses the native
audience window.
[OciDeck #3323](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3323),
[Flutter engine fix #194520](https://github.com/flutter/flutter/pull/194520)

Verify the workaround in a native Wayland session with two displays. Exercise
both the continue and export choices for a deck and a document. Return to the
editor and verify fresh frames and input. Open the exported files in a browser
with networking disabled and check that navigation and embedded content work
on the second display. Verify that an export-restricted presentation retains
its single-screen option. Check native audience placement on X11 separately.

The Wayland job also runs
`scripts/run_linux_window_probe.sh wayland APP EVIDENCE --wayland-presentation-fallback`.
It uses `wtype` and a virtual pointer to verify the HTML export dialog,
two visibly different single-screen runs, both returns to the editor, and
normal app exit with Sway outputs at 100% and 200%. It saves screenshots,
native window geometry, and the process exit status.

For #3684, edit the title of a saved deck and present before saving again.
The dialog should explain the need to save before export. Cancel, save and
present again to check that the HTML action returns. A failed GTK query
offers a retry. The installed deb, rpm and AUR desktop action **Two screens
(X11)** selects X11 for a single launch after quitting the editor. Verify
the normal launcher separately.

For #3687 and #3689, run `scripts/run_linux_window_probe.sh wayland APP
EVIDENCE FLAG` once per row with a fresh evidence directory. Each run
starts its own Sway session with XWayland and two virtual outputs.

| Flag | Expected result |
| --- | --- |
| `--xwayland-audience` | A fixed assignment of the `ocideck-audience` role to the second output isolates drawing, navigation, native close handling and reuse. |
| `--xwayland-automatic` | Without a rule, slides appear on the 200% output. Pressing S twice swaps the two visible fullscreen windows and restores them with the same X11 IDs. |
| `--xwayland-swapped` | Without a rule, the editor starts on the 200% output and slides appear on the 100% output. |
| `--xwayland-fallback` | Without a rule or app access to `SWAYSOCK`, the misplaced window disappears. The original window shows the slide and Escape restores the editor. The log must contain exactly one placement error and no other errors. |

Both automatic placement runs also disconnect the audience output after
reuse. Only the original presenter may remain before Escape returns to the
editor. Inspect `session.json`, `presentation-displays.json` and the slide
screenshots together to check the selected outputs and the pixels shown.

To remove the workaround, confirm that the pinned stable Flutter engine
contains `8efc67209cec5790e967f7bb4b906442104a5d19` or an equivalent fix.
With the guard removed in a test build, run successive native Wayland
presentations on 100% and 200% displays. Present both a deck and a document and
close once with Escape and once with the audience window's close action.
Verify correct audience placement and fresh content, a visible editor that
repaints and accepts input after each close, and recovery after disconnecting
and reconnecting the audience display. Remove the workaround, the temporary
release note and the register entry together after the native proof passes.
Track the native checks in [OciDeck #3209](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3209).

### `make check-toolchain`
- **Upstream workaround review (#3219):** the register
  `tool/upstream_workarounds.json` records Linux Wayland presentation and scale
  workarounds, Impeller opt-outs on Linux and macOS, the macOS semantics
  backport and the tooltip traversal workaround. Each entry names the
  upstream issues, locally observed Flutter version, files that pin
  the workaround, removal reproduction, and the decision/date for the reviewed
  Flutter pin. The gate rejects an empty/invalid register, missing pin files,
  or a `reviewed_flutter` that differs from the current pin.
- **Live closure report:** public GitHub issue states are fetched concurrently
  with an eight-second deadline and no credentials. Every closed issue is
  reported with the retained-workaround decision and removal test; closures
  since the recorded review are marked explicitly. A timeout, rate limit or
  malformed reply is reported as unknown and falls back to the recorded state,
  preserving warnings for known closures. This advisory network failure does
  not invalidate an otherwise reproducible local toolchain. For an explicit
  offline run use `dart --disable-dart-dev tool/check_toolchain.dart
  --offline-upstream`; this cannot establish current upstream status.
- **Removal:** review the actual stable SDK contents and run the recorded
  reproduction without the workaround. A closed issue can mean a fix on master,
  an inactivity closure or a duplicate. When the stable fix and reproduction
  justify removal, remove the workaround, its guard and register entry together;
  otherwise update the recorded issue states and review decision for the new pin.
- **Runs:** `dart --disable-dart-dev tool/check_toolchain.dart`
- **Covers:** that the Flutter actually executing the gate — version, channel
  and repository — appears in [Toolchains of record](#toolchains-of-record).
  Every green gate is a statement about the toolchain that produced it; if that
  toolchain is not written down, "make check passes" is not reproducible, which
  is what `COMPLIANCE.md` QA.04 promises and what #598 reported.
- **Why it exists:** the drift was not noticed twice. The machine ran `3.44.2`
  from an unofficial channel while three documents named `3.44.6`; that was
  corrected by hand, and within a day it had drifted back. Nothing was looking.
  The defect is not which number runs — it is that the difference could be
  invisible.
- **What it enforces**, each failing on its own: channel `stable`; repository
  `https://github.com/flutter/flutter.git`; and the version *exactly* equal to
  the pin in `.tool-versions`. All three problems are reported in one run —
  whoever has to replace a toolchain wants the whole list, not one line per run.
  On top of that, once the toolchain is correct, it must also appear in
  [Toolchains of record](#toolchains-of-record), so a pin bump cannot leave this
  document behind.
- **And every place that names the version must agree** (#721). The claims live
  in `.tool-versions`, `README.md`, `CONTRIBUTING.md`, `BUILD.md`, this file,
  the setup and troubleshooting guides, and the mirror workflows that pin
  `flutter-version:`; `versionClaimPatterns` in `tool/check_toolchain.dart` is
  the list, and the gate prints how many claims in how many files it compared —
  repeating those counts here would be a number this document does not own.
  Raising the pin in one place and forgetting another is a silent failure: the
  documentation then promises something the machine does not do, which is how
  #598 started.
- **A bold version is a requirement; a code-quoted one is a quotation.** That
  distinction is what lets these documents keep telling their own history —
  "the machine ran 3.44.2 while three documents named `3.44.6`" must *not* move
  with the pin, or it becomes untrue. The patterns therefore match the claim
  form (`**Flutter X**`, `flutter-version: X`), never a bare number. A pattern
  that stops matching anything fails the gate too: a check that finds nothing is
  green for the wrong reason.
- **Why exactly, and not "3.44.x":** `dart format` reflows whitespace between
  releases. A green `make format-check` on a neighbouring patch release proves
  something about a different formatter than the one CI runs, which is the one
  symptom the pin exists for.
- **Failure means:** fix the machine, not the tool. Install the latest stable
  from the official archive (verify its SHA-256 against `releases_*.json` before
  unpacking) into `~/flutter`, then move every pin with it. If `~/flutter`
  already exists but does not win, check the `PATH` order in `~/.zshrc` — an
  entry added *before* Homebrew's line loses to it, which is precisely how two
  Flutters disagreed here unnoticed for weeks.

### `make check-linux-deps`
- **Runs:** `dart run tool/check_linux_pkgconfig.dart`
- **Covers:** every pkg-config module a Flutter plugin demands on Linux with
  `pkg_check_modules(... REQUIRED ...)`, re-derived from the resolved sources in
  `.dart_tool/package_config.json`, against the promises in
  `.github/linux-pkgconfig-modules.json`: which apt package provides it, which
  build environments must install it, and which runtime package the `.deb` and
  the AUR PKGBUILD must depend on.
- **Why it exists:** because v0.4.9 has no release. The nativeapi migration
  (#1741) brought in `cnativeapi`, which requires `ayatana-appindicator3-0.1` —
  the one of its four modules that `libgtk-3-dev` does not pull in. No gate
  builds the Linux desktop: they all run `flutter test`, and `flutter build
  linux` first appears in the release chain. So CMake failed there, before
  compiling a single file, the `linux` job failed, `publiceren` needs it, and the
  tag produced nothing. Every gate was green from the merge to the tag.
- **Both directions are fatal.** A module nobody installs is the failure above. A
  package nobody requires any more is a system library we still make our users
  install for a reason that no longer exists.
- **Comments do not count.** The prose that *explains* a package is not the line
  that installs it, so the comment half of every line is dropped before matching
  — otherwise deleting an apt argument while leaving its comment keeps the gate
  green.
- **A build environment is a composition.** The Forgejo release job installs part
  of what it needs and inherits the rest from the prebaked CI image, so each
  environment lists every file that may carry the package and one of them naming
  it is enough.
- **Ceiling:** pkg-config is how Flutter's Linux plugins ask for system
  libraries, not the only way anything can. `find_library`, `find_package`, a
  bare `#include` or a build script shelling out to a tool are invisible here.
  That half is covered by actually building: `.forgejo/workflows/linux-build.yml`
  now also runs after a merge to `main` when `pubspec.lock`, `pubspec.yaml`,
  `.tool-versions`, `linux/`, `third_party/` or the CI image changed — the
  inputs that can break a native build — instead of on every push, which is what
  #790 switched off for costing 17.5 minutes a time. That list is itself
  guarded: `test/linux_pkgconfig_manifest_test.dart` fails if one of those
  inputs disappears from the path filter, because a build that does not fire
  guards nothing. `.tool-versions` is in it because a *bare* Flutter pin bump
  touches neither pubspec file, and a new Flutter is a new compiler, engine and
  generated CMake.
- **Failure means:** add the module to the manifest with the package that
  provides it, install that package in the build environments the manifest
  lists, and — if the bundle links the library — name its runtime package in
  `scripts/package_linux.sh` and `packaging/aur/PKGBUILD`. The offline half of
  this invariant also runs inside the suite
  (`test/linux_pkgconfig_manifest_test.dart`), so a stale manifest fails with a
  readable message even where the pub cache is not populated.

### `make check-version-bump`
- **Runs:** `dart run tool/check_version_bump.dart`
- **Covers:** the `version:` in `pubspec.yaml` against the last release tag
  reachable from HEAD (`git describe --tags --abbrev=0 --match 'v*'`). From a
  released `X.Y.Z` the only legal next versions are the patch `X.Y.(Z+1)`, the
  minor `X.(Y+1).0` (patch reset) or the major `(X+1).0.0` (minor and patch
  reset). Anything else — carrying an old minor or patch across a major bump,
  jumping two axes at once — is refused.
- **Why it exists:** the version was once bumped `0.2.0 → 1.2.1` in a release
  commit, and the `v1.2.1` tag fired the whole release chain (four platforms, a
  published release, the live web) before anyone noticed it was meant to be
  `0.2.2`. `1.2.1` is not a step any release process produces; it is the
  signature of a typo or a stray find-replace. A single-axis rule catches
  exactly that class of mistake.
- **A no-op between releases.** When the pubspec version equals the baseline
  there is no bump in progress, so normal development and feature branches never
  trip it — it fires only on the commit that actually changes the version.
- **Deliberate exceptions are written down.** A conscious, one-off transition the
  canonical rule forbids (say, a correction that goes back down past a bad
  release) goes in `sanctionedTransitions` in `tool/check_version_bump.dart`, in
  the diff, with a reason. The one current entry is `1.2.1->0.3.0`: the
  accidental `v1.2.1` release is abandoned and the project deliberately returns
  below 1.0, continuing its 0.x line at 0.3.0. An accident has no entry there and
  fails; a decision does.
- **A shallow clone is skipped, not failed.** With no reachable tag the gate
  cannot know the baseline, so it prints a note and passes rather than fail a
  machine that simply lacks the history; a full clone and the release runner both
  carry the tags.
- **Failure means:** correct the version in `pubspec.yaml` (and
  `kOciDeckVersion` in `lib/services/export_metadata.dart` — see
  `version_consistency_test`), or, for a deliberate one-off, add the transition
  to `sanctionedTransitions` with a reason.

### `make check-sbom-version`
- **Runs:** `dart run tool/check_sbom_version.dart`
- **Covers:** that every committed SBOM file (`sbom/ocideck.cdx.json`,
  `sbom/ocideck.spdx.json`, `sbom/ocideck.sbom.md`) contains the current
  `pubspec.yaml` version *including the build number* (`X.Y.Z+B`). `make sbom`
  writes that string into all three at once, so a file that lacks it was not
  regenerated.
- **Why it exists:** the SBOM records the project version (the CRA mapping
  asks which version this inventory is for), so a version bump makes it stale.
  `sbom_test` already catches that — but only as a full regenerate-and-diff
  flutter test in `make check-registrations`, which
  is outside the fast `make check-static` subset. The `1.2.1 → 0.3.0` bump
  therefore passed the fast static gate green while the SBOM was still a version
  behind, and the drift only surfaced in the slower gate. This closes that gap
  with a cheap string check at the same fast tier; `sbom_test` still owns the
  full dependency-set freshness.
- **Why the build number too:** `make sbom` writes `X.Y.Z+B`, and the build
  number moves on a re-release even when `X.Y.Z` does not — so matching only the
  three-part version would let a stale SBOM through.
- **Failure means:** regenerate the SBOM and commit it — `make sbom` then
  `git add sbom/`.

### `make check-packages`
- **Runs:** `dart run tool/check_packages.dart`
- **Covers:** every package under `packages/` (first-party code that something
  other than the app must be able to share — today `ocideck_form_core`, the
  Flutter-free core of form documents, `docs/design/FORM_INTAKE.md` §4.10):
  `publish_to: none`; the package name equals its directory; **no dependency on
  the Flutter SDK** in any section; `environment.sdk` equals the root's; `LICENSE`
  is a byte copy of `LICENSE.md`; `lib/` imports or exports none of `dart:io`,
  `dart:ui`, `dart:html`, `dart:js*` or `package:flutter`; the app depends on the
  package via `path: packages/<name>`; no `lib/` file above the repo-wide
  1000-line ceiling (`maxFileLines`, imported from `check_conventions.dart`); no
  bare `catch (_)`; and **the cryptographic primitives** — `package:dartage`,
  `cryptography`, `pointycastle`, `pqcrypto` — are imported only by the files that are
  meant to touch them (`primitiveFiles`: `form_seal.dart` and the later
  `form_bundle.dart`, FORM_INTAKE.md §5.6). A hash (`package:crypto`) is not one.
- **Why it exists:** a shared core is only shareable if that is *checked*. One
  `import 'dart:io'` and the web form shell stops compiling; one `sdk: flutter`
  and a standalone Dart server cannot resolve it. `flutter analyze` at the root
  already fails a `package:flutter` import inside a package (the package's own
  pubspec does not offer it), and `dart format .` already reaches `packages/`, so
  neither is repeated. The conventions that `check_conventions.dart` applies to
  the app's `lib/` do not look under `packages/`, so the two that matter for a
  pure engine are repeated here. The primitives rule is what makes "the external
  review covers these files" true: a third file that "just needs a MAC" would be a
  second, unreviewed use of the age library.
- **Not covered, on purpose:** `print()` (the `avoid_print` lint in
  `package:lints/recommended` fails analysis), method length (files are small by
  design: one descriptor per field type) and user-visible text (the engine returns
  issue *codes*; the sentences live in the app's l10n).
- **Proof that it guards anything:** `test/check_packages_tool_test.dart` plants
  each violation and the boundary cases, and is silent on the real repository;
  every rule was also checked against a mutant that disables it.
- **Failure means:** a shared core stopped being shareable — the output names the
  package, the file and the rule.

### `make test-packages`
- **Runs:** per package under `packages/`: `dart pub get --enforce-lockfile`,
  `dart --enable-vm-service=0 test --test-randomize-ordering-seed random --coverage=coverage`,
  `coverage:format_coverage` to `coverage/lcov.info`, then
  `dart run tool/package_coverage.dart --package=<dir> --min=90 --per-file-floor=60`
  (`PACKAGE_COVERAGE_MIN` and `PACKAGE_PER_FILE_FLOOR` override the floors).
- **Covers:** the package's own tests (the app's `flutter test` does not run them),
  and three floors: the **average** line coverage; **every `lib/` file is in at
  least one test** — lcov omits a file no test imports, so such a file is not 0%, it
  is outside the fraction and no percentage can see it (a barrel file of only
  `library`/`export` has nothing to execute and is exempt); and a **floor per file**,
  because a file a test imports but never calls hides inside a healthy average.
- **Why a tool of its own:** `tool/coverage_summary.dart` is tied to the app's
  `lib/` and carries a ratchet of historical exceptions; a new package starts with
  none. The pure function `packageCoverageProblems` is tested by
  `test/package_coverage_tool_test.dart` (planted violations, boundaries, and four
  mutants — one of which revealed a missing test).
- **Wired into:** `make check` and `make check-no-coverage`. It is a *test*
  target (it needs `pub get` and a compile), so it is not in `check-static`; the
  static half is `check-packages`.
- **Failure means:** a package test failed, the package's `pubspec.lock` drifted
  (run `dart pub get` in the package and commit it), or coverage fell below a floor.

Coverage uses the test runner's loopback VM service. The command starts that
service before loading parallel suites. This avoids the observed startup failure
in #3297, where a suite's WebSocket closed before its HTTP header arrived. All
tests, random ordering and coverage floors remain required; a failed connection
still fails the gate.

### `make test-age-interop`
- **Runs:** `GOBIN=.dart_tool/age-bin go install filippo.io/age/cmd/age@$(AGE_VERSION)` (default
  `v1.3.2`, override with `AGE_VERSION=…`), checks that the built binary is that version, then
  `dart test test/form_seal_interop_test.dart` in `packages/ocideck_form_core` with `AGE_BIN` pointing
  at it.
- **Covers:** the phase 3 gate item of `docs/design/FORM_INTAKE.md` §12 — interoperability of the
  sealing layer with the **reference** `age`: a package sealed here opens there and the other way
  round (200 KiB, several chunks); two recipients, each opening it on both sides; a key that is not a
  recipient opens nothing on either side; a changed or cut-short file (a payload bit, the last byte, a
  header bit, cut short, cut at a chunk boundary) is refused by both; and what the reference seals at
  every edge of a 64 KiB chunk (0, 1, 65 535, 65 536, 65 537, 131 071, 131 072, 131 073 bytes) opens
  here.
- **Needs** Go and the network (the module and, if needed, a newer Go toolchain are fetched). The
  binary lands in `.dart_tool/`, which git ignores; nothing is installed system-wide.
- **Not in any other target, on purpose:** the test **reports "NOT RUN" when the binary is absent**
  (`markTestSkipped`), which is why `make check` — which has no `age` — shows those cases as skipped
  and never as passed. This target is the way to turn them into a result.
- **Failure means:** the two implementations disagree. Read the failing case before anything else; the
  reference is the specification's author's.

### OciServe contractpoort (`test/ociserve_api_drift_test.dart`)
- **Runs:** `flutter test test/ociserve_api_drift_test.dart` (in
  `make check-registrations` en de handmatige `static-gate`).
- **Covers:** dat elke route die `ociserve_gateway.dart` of
  `ociserve_intake_respondent.dart` aanroept bestaat in de gepinde
  OpenAPI-spec van OciServe, met de juiste methode, het juiste
  securityscheme en de responsvelden die OciDeck uitleest. Een verwijderde,
  hernoemde of hervormde route in OciServe laat deze poort rood worden —
  vóórdat een gebruiker een kapotte endpoint raakt.
- **Pinned spec:** `test/fixtures/ociserve_openapi.yaml`, gekopieerd van
  `brenno/OciServe` op commit `d2e0dc7cbfd24c4b4f59b9f1b887c6917491f2df`
  (capabilitycatalogus v10, met het Managed Intake-contract uit ADR 0016).
- **Omgekeerde richting (#2430):** de poort kijkt ook de andere kant op.
  `inOciDeckSurface` markeert het deelnemersoppervlak van de spec —
  `/me/`-routes, participant-eigen `participants/{}/…`-paden en de publieke
  registratie-, intake- en auth-routes. Elke route in dat oppervlak die
  `gatewayRoutes` niet aanroept moet in `unusedSpecRoutes` staan, mét reden.
  Een nieuwe `/me/`-route in een pin-update maakt de poort dus rood tot hij
  is aangesloten of bewust uitgezonderd, en een uitzondering die niet meer
  in de spec staat of inmiddels wél wordt aangeroepen, faalt op zichzelf.
- **Pin bijwerken:**
  1. Kopieer `docs/openapi.yaml` uit de OciServe-repo naar
     `test/fixtures/ociserve_openapi.yaml`.
  2. Noteer de OciServe commit-SHA in `pinnedOciServeCommit` bovenaan de
     test en werk `pinnedOciServeSpecSha256` bij met de SHA-256 van het
     nieuwe specbestand (`shasum -a 256 test/fixtures/ociserve_openapi.yaml`).
  3. Voeg nieuwe gateway-routes toe aan `gatewayRoutes` in de test als de
     gateway er een heeft bijgekregen.
  4. Route in het deelnemersoppervlak die OciDeck (nog) bewust niet
     aanroept? Zet hem in `unusedSpecRoutes` met de reden — anders blijft
     de poort rood. Haal de regel weg zodra de route is aangesloten.
  5. Draai `flutter test test/ociserve_api_drift_test.dart` — groen betekent
     dat de client en de spec nog kloppen.
- **Failure means:** OciServe heeft een route verwijderd, hernoemd of
  hervormd die OciDeck aanroept. Werk de pin bij (hierboven) of pas de
  gateway aan.

### `make test-app-journey`

The native file journey starts the production UI stall monitor after the first
frame. It checks the isolated diagnostic log after each clean app exit and
retains detected warnings with their work labels in the process evidence.
Run the same journey with `OCIDECK_APP_JOURNEY_INJECT_STALL=1` to exercise the
failure path. The run should fail on the labelled negative-control warning.

- **Runs:** `python3 tool/app_journey.py` under the native gate lock. The short
  PR set runs the existing lifecycle harness in two separate app processes.
  `FULL=true` adds the six-process roundtrip, a forced-exit recovery scenario,
  and the document-navigation profile on every platform. Windows also runs WebView2 focus,
  keyboard scenario and a local MP4 decode/play/pause/seek probe. Live provider
  acceptance remains an explicit separate diagnostic. The baseline-ref comparison remains a
  separate manual diagnostic; automatic navigation needs no baseline.
- **Automatic lanes:** `.forgejo/workflows/app-journey.yml` runs one journey per
  platform for PRs to main that change native app or journey inputs. The full
  journey runs nightly at 03:27 UTC. Linux uses the pinned build
  image and an ordinary desktop user under Xvfb with a D-Bus session; macOS uses the registered Mac
  host and its pinned semantics-build wrapper. On Apple Silicon the journey
  builds an arm64 app for that host. Each macOS job copies the SDK
  into its own temporary directory (copy-on-write on APFS), restores the known
  backport files from the pinned Git objects there, and removes only the copied
  SDK lock. Cache/worktree containment and a clean SDK diff are checked. The
  shared SDK and its owner lock are untouched; the job copy is always removed.
  Windows runs on the GitHub build
  mirror at every branch push (short) and nightly at 03:17 UTC (full).
  Pawprint reads the public mirror API and accepts only the same SHA, branch,
  trigger, workflow and successful mode-specific job. No dispatch credential
  is passed to PR code. Missing, cancelled or failed runs fail the lane after
  a bounded wait; an old green run cannot substitute.
- **Manual full diagnostics:** run `make test-app-journey FULL=true` locally.
  For the full cross-platform CI set on a workbranch, first dispatch the mirror's
  `windows-app-journey.yml` with `full=true`, then dispatch Pawprint's
  `app-journey.yml` on that branch with `full=true`. A normal manual Pawprint
  dispatch waits for the automatic short Windows branch-push run.
- **Evidence:** `build/app-journey/journey.json` records the source SHA, dirty
  state, selected mode, each scenario result and duration. Scenario logs,
  per-process persistence/exit results, navigation measurements and Windows
  video/runtime evidence are retained for seven days, including on failure.
  A non-zero child exit, timeout, missing new driver report or failed mirror job
  fails the lane. `test/app_journey_test.py` exercises those failure boundaries
  with a real failing child process and a stale evidence counterexample.
- **Trust and availability:** the persistent Mac runs same-repository PR heads;
  fork commits first need a maintainer branch on Pawprint. The Windows bridge
  reports that requirement as a failure rather than a green skip. An offline
  Mac queues the PR check. Automatic video uses synthetic local media and real
  WebView2 input; `OCIDECK_LIVE_VIDEO_PROBE=false` explicitly omits the external
  YouTube test. The existing manual `video_only=true` diagnostic keeps live
  YouTube enabled by default and retains provider refusals as failures. These native
  lanes complement the local `make check-full` and do not replace it.

### `make test-desktop-smoke`

- **Runs:** `tool/run_desktop_smoke.dart` with `flutter drive --profile`,
  `integration_test/desktop_lifecycle_test.dart` and
  `test_driver/desktop_lifecycle_driver.dart` on the host desktop platform.
  `DEVICE=macos`, `DEVICE=linux` or `DEVICE=windows` makes the intended host
  explicit. Linux needs a display; CI uses `xvfb-run -a`.
- **Covers:** open a real Markdown fixture in `OciDeckApp`, add and edit a slide
  through the production notifier, save to disk, close the first app process,
  start another app process and reopen the same file. After collecting the
  assertions, the driver asks for native shutdown through
  Cmd+Q on macOS or the native close hook on Linux/Windows. It checks distinct
  PIDs and that the first process actually stopped; JSON reports are retained in
  `build/desktop-smoke/`, with source SHA and working-tree state. Successful
  fixture directories are removed; a failed run logs its retained synthetic
  fixture path for diagnosis. Settings and support paths are isolated to a temporary
  directory; the window, codecs and disk IO are real. This does not exercise
  native open/save file choosers or the full production startup sequence.
- **macOS close guard:** a test-only Objective-C dylib dispatches the real
  Cmd+Q key equivalent through the AppKit menu on its main thread. No Flutter
  exit callback is mocked and no quit bypass is enabled. Dirty work must show
  the save warning; Cancel must retain both slides and the dirty state.
  A native `atexit` marker distinguishes clean termination from a crash or a
  forced stop. Removing the production exit listener must make this probe fail.
  AppKit event dispatch needs no Accessibility permission; physical keyboard
  delivery and logout remain separate OS-level acceptance work.
- **CI:** the short lifecycle scenario runs on matching PRs in `app-journey.yml`;
  the expanded roundtrip runs nightly on all three platforms. Windows uses the
  build mirror's automatic branch-push workflow, and Pawprint waits for the run
  of the exact PR-head SHA. Reports upload even on failure. The
  macOS job builds the profile app with the pinned SDK and reuses it for both
  driver launches. After Flutter unmounts the test tree, the harness
  reattaches the real shell around its same
  live provider state; this keeps the production exit listener present for the
  driver’s post-result native shutdown.
- **Linux final exit:** after the saved-work guard and cleanup, `quitApp` uses
  Flutter's GTK application-exit platform call. The lifecycle driver checks
  the app's exit status from its parent process before opening another instance.
  For each normal Linux exit, compare the PID-specific `linux_close` events
  in the phase JSON with `<phase>.json.native.log`. After restoring the shell,
  a new raster frame must reach the requested frame number. The next GTK
  after-paint must match the physical Flutter view size. The window then
  detaches before application shutdown. The weak notifications distinguish
  live objects from disposed ones without retaining the view or engine.
  Flutter 3.50.4 detaches windows in `quit_application` before calling
  `g_application_quit`. The window, view and engine can all still be live
  at shutdown. A missing event, size mismatch or unexpected process status
  fails the probe. Forced recovery crashes keep their separate exit checks.
  The journey runs in a private headless Wayland session using Flutter's Skia
  software renderer. OpenGL teardown in the headless sessions reproduced
  an LLVM raster-thread crash with llvmpipe on Xvfb and Wayland, and a crash
  in the Flutter GTK library with softpipe on Xvfb (#3628). The separate start
  and window checks exercise the default renderers on Wayland and X11. The
  native close guard is registered before GTK shows the first frame, and the
  real app probe asserts that the hook exists at that point (#3287).
- **Scope:** this builds and drives real app engines, so it is a separate native
  gate, not part of the widget-only `make check-full`. Run it locally before
  merging changes to desktop lifecycle behavior. A successful unit suite or
  golden run cannot replace it (#3207).

### `make test-desktop-roundtrip`

- **Runs:** the shared desktop driver with `--roundtrip` on macOS, Linux or
  Windows. It builds one real app and uses six separate processes for authoring,
  reopening Markdown, reopening a renamed file, reopening a moved project,
  reopening the Save-as copy and importing the portable `.ocideck` package.
- **Authored input:** start with an empty deck and add every `SlideType`, with
  filled, type-appropriate content, notes, custom classes and anchors. Capture
  expected values from the app model before saving or exporting. The comparison
  reads every persistent field through the same typed getter inventory as
  `check-roundtrip-field-parity`; transient IDs/projection flags/render pages
  retain the exclusions documented there. New fixture types and fields cannot
  silently disappear from the comparison.
- **Assets:** images, gallery order/alt text, audio, video and captions are
  compared by content SHA-256, allowing the path changes required by package
  import. Linked charts compare the hydrated spec and the CSV bytes. Fixtures
  use canonical storage values for derived editor metadata and CSV formatting;
  expected values are never obtained by serializing/reparsing the fixture.
- **File operations:** rename the actual `.md` to a name with spaces and `.MD`,
  then move that file and its project companions to another directory. Each
  restart discovers the new path through the production library scan and opens
  it through `TabsNotifier`. Save as uses `DeckNotifier.saveAs`, checks the new
  origin and preserves the original file bytes. The package is opened only
  after both source projects have been deleted from the synthetic test root;
  missing package assets cannot be rescued by the original files.
- **Boundary:** the test selects the Save-as destination through FileService's
  existing injected picker; writing, asset relocation, rereading and native
  shutdown are real. This includes the macOS correction that honors an explicit
  picker while preserving the default native picker. Physical file-dialog
  interaction and full `main()` bootstrap remain separate acceptance work.
- **Save-as regression:** the native run exposed skipped relative media and
  images. They now travel from the original project into the destination using
  the existing containment, size and collision guards. Relative paths in the
  same project retain the ordinary-save fast path.
- **Evidence:** `build/desktop-roundtrip/` contains per-process JSON with source
  commit, working-tree state, field comparison count and native exit evidence.
  The CI platform jobs use this expanded scenario, including the macOS dirty
  Cmd+Q guard from the basic smoke test. The basic two-process target remains
  available for focused lifecycle work.
- **Regression:** removing the free-Markdown type token introduced by
  `a81f4c37d` must fail this real app journey on the reopened slide's type/body
  (#3109, #3208). A green codec-only test does not replace this native run.

### `make check-collab-field-parity`
- **Runs:** `dart run tool/check_collab_field_parity.dart`
- **Covers:** that every `final` field declared on `class Slide` is in exactly
  one of three places — the `SlideField` enum (it syncs on edit), the
  `deliberatelyNotSynced` map (a written decision, with its reason beside it),
  or `unsyncedBaseline` (known debt, a ratchet that may shrink but never grow).
  It also refuses a `SlideField` entry that no `Slide` field backs, and an entry
  in either list for a field that no longer exists.
- **Why it exists:** two parity tests already guard the collaboration surface —
  `deck_op_test` asserts every `SlideField` has a case, `collab_codec_test`
  asserts the codec maps every `SlideField` — and **both look the same way**.
  They answer "is everything *in* the enum handled?"; neither answers "is every
  syncable field *in* the enum?". Adding a field to `Slide` therefore lowered no
  gate at all. That is how `imageZoom` was missed for two weeks (#1803): the op
  model landed on 2026-07-30 with `imageSize` and all four focal fields, the
  zoom was added to `Slide` on 2026-08-12, and a changed panel zoom silently
  never reached the other client while a *newly inserted* slide carried it
  fine — an asymmetry that makes the bug hard to reproduce on purpose.
- **Failure means:** classify the field. Sync it (`SlideField` +
  `slideFieldValue` + `applyOp` + the codec kind map + a case in
  `test/deck_op_test.dart`), or record in `tool/check_collab_field_parity.dart`
  why it is excluded. Choosing to leave debt is allowed; leaving the choice
  unmade is not.

### `make check-roundtrip-field-parity`
- **Runs:** `dart run tool/check_roundtrip_field_parity.dart` and the inventory
  and real storage assertions in `roundtrip_field_parity_test.dart` and
  `persistence_field_roundtrip_test.dart`. Part of the shared `STATIC_GATES`.
- **Covers:** every instance field declared on `Slide` and `ThemeProfile`,
  including initialized and mutable fields. The AST inventory reads the same
  typed fixture/getter map that the tests execute; mentioning a field in a
  comment or asserting a default does not count. Each case must set and read
  its named property, differ from its baseline, and survive actual storage.
  Slide cases save/reopen twice; profile cases use JSON and the portable
  `.ocideckstyle` codec, then reopen a document and resolve its named style.
  Document style properties live on `ThemeProfile`; Markdown documents store
  the profile selection rather than embedding its properties.
- **Deliberate exclusions:** parse-time `id`, the two privacy projection flags,
  and render-only `renderPage`. Dedicated tests prove their reset/filtering
  behavior while retaining authored content. The explained exclusions are in
  the tool. The accepted debt baseline starts at zero and cannot grow.
- **Failure means:** add a meaningful non-default case and its serializer/parser
  support, or explain a deliberately transient field. Stale entries, duplicate
  cases and conflicting classifications also fail. Adding an unsaved model
  field is covered by a regression test of the inventory itself (#3217).
- **Scope:** per-field persistence in a valid context, not every combination of
  field values, slide types, or profile settings. Existing content-loss and
  fuzz tests remain necessary for interactions and boundary values.

### `make check-translated-mermaid`
- **Runs:** `dart run tool/check_translated_mermaid.dart`
- **Covers:** every generated `docs/NAME.<lang>.md` variant — for each
  ` ```mermaid ` block it compares the body byte-for-byte against the same block
  in the English base `docs/NAME.md`, and fails on an identical (untranslated)
  one. Genuinely language-neutral diagrams (only node IDs, numbers, arrows) are
  exempted through the explicit `languageNeutralMermaidBlocks` whitelist, which is
  empty today.
- **Why it exists:** the translated docs are generated by
  `tool/translate_docs.dart`, which hands the whole
  Markdown body to an external translator. Like every sane translator it leaves
  fenced code blocks untouched so it cannot break their syntax — and a `mermaid`
  block *is* a code block, so its label text stays in the source language while
  the prose around it is translated. A Dutch reader then saw an English diagram in
  the middle of the Dutch guide (#1278). This gate catches that whole class, for
  every current and future language.
- **Why not machine-translate the labels instead:** mermaid has a dozen node
  shapes and a different text syntax per diagram type, interleaved with lines that
  must *not* be touched (`classDef`, `style`, `click`, `linkStyle`). A partial
  extractor would be exactly the fragile parser that corrupts a diagram — the risk
  the translator sidesteps by skipping code blocks. So the labels are translated by
  hand and this gate forces that pass.
- **Failure means:** translate the diagram's label text by hand in the named
  variant, keeping the node IDs and mermaid syntax intact; or, if the diagram
  genuinely carries no prose, add its body to `languageNeutralMermaidBlocks` in
  `tool/check_translated_mermaid.dart`.

### `make check-untranslated-templates`
- **Runs:** `dart run tool/check_untranslated_templates.dart`
- **Covers:** every `assets/templates/<id>.<lang>.md`. A line counts as
  untranslated when it stands verbatim in the English base **and** does not stand
  verbatim in the Dutch source, and carries at least `minimumWords` (currently
  **2**) words of three or more Latin letters. Ratchet: `untranslatedBaseline`
  (currently **0**).
- **Why it exists:** `tool/template_l10n_po.dart` peels only five things out of a
  template — `title:`, `# `, `## `, bullets and table rows. Everything else
  travels along as a `raw` segment, so whatever the English base said the
  translation kept saying. That was not theory: 47 raw lines in twelve templates
  stood in English in every translated language but Spanish and Greek, nine
  templates carried English answers,
  chart series and meter labels inside their ` ```question `, ` ```chart ` and
  ` ```cockpit ` blocks, and four templates carried English text inside embedded
  HTML. The three l10n gates never saw any of it — they watch
  `lib/l10n/translations/`, not `assets/`.
- **Why Dutch is the yardstick and not English alone:** Dutch is the source
  language of the content, so a line that is identical in Dutch is the authored
  form rather than a gap. That one rule silences the SIPOC table head (which
  spells the acronym), `Destination METAR/TAF`, `ATIS / QNH`, `Sterile cockpit`,
  `Check-out`, the language-neutral mermaid diagram in `technical`, and
  `**Scope object:**` — which `FindingSpec` parses as a key and must stay English.
- **Failure means:** translate the named line in place, or — if the English words
  genuinely are that language's words — add the `(language, line)` pair to
  `allowedCognates` in `tool/check_untranslated_templates.dart` with the reason.
  `--list` prints every hit.

### `make translate-docs-check`
- **Runs:** `dart run tool/translate_docs.dart --check`
- **Covers** the user guide in every registered interface language and the
  detailed documentation in English and Dutch. The gate checks that each
  expected file exists, is registered as an asset and carries the source
  headings and numbered sections. It also checks the user guide’s platform
  order and link targets. It rejects unsupported or dangling variants and
  translations of excluded documents such as `PRIVACY.md`.
- **When a check fails**, update the affected translation and its asset entry
  in the same change. Maintain the user guide alongside its variants.
  `make translate-docs` generates Dutch variants of detailed documents where
  a hand-maintained version has not been registered.

### `make test`
- **Runs:** `flutter test --test-randomize-ordering-seed random --exclude-tags 'golden || benchmark || codec-matrix'`
  — the full unit/widget suite under `test/`, in a randomised order so no test can
  silently depend on another running first. `make test-benchmarks` runs the scaling
  benchmarks afterwards. Use `make test-golden` for visual regression tests. The
  `codec-matrix` installation probes require explicit paths to installed tools and
  fixtures. [Decoder probe](TRANSCRIPTION_FORMATS.md) · [Speech probe](TRANSCRIPTION_RELEASE_MATRIX.md)
- **Covers:** Markdown round-trip, preview/rendering, export, providers/state,
  services, the presenter, localization, and more.
- **Failure means:** inspect the named failing test file and case in the output.
  If it only fails for some seeds, you have an order-dependent test — the seed is
  printed at the top of the run so you can reproduce it.
- **The native face scan is tested separately, not under `make check`.** The image
  privacy check (recognisable faces on slide images) runs on OpenCV through dartcv4
  2.x's native layer, and that layer does **not** load under a bare `flutter test`
  on the Dart VM (its `@Native` code-assets are not built for the test VM). So under
  `make check` those tests assert the contract and skip the native detection,
  reporting `~2`.

  The real native run is `integration_test/native_face_scan_test.dart`, which drives
  the app on a real desktop platform where the native assets load. Locally:
  `flutter test integration_test/native_face_scan_test.dart -d macos` (needs `cmake`
  on your PATH; the Android SDK's cmake works). In CI it runs on all three desktop
  platforms — Linux in the gate via `xvfb`, macOS and Windows in the matrix (#899) —
  and fails loudly if the detector is unavailable, rather than skipping. That is the
  test that caught the broken `objdetect` build in #898.

  In dezelfde geest draait `integration_test/document_pdf_graphics_test.dart` de échte renderers achter de tekeningen in een document-PDF: mermaid en MathJax wonen in een verborgen WebView, en die bestaat onder `flutter test` niet — daar valt alles stil terug op de bron, dus een groene suite zegt daar niets over de functie zelf. Draaien met `flutter test integration_test/document_pdf_graphics_test.dart -d macos`. Hij schrijft de PDF naar de tijdelijke map, zodat er ook met eigen ogen naar te kijken valt.

  En `integration_test/diagnostics_log_test.dart` (#2618) draait het logbestand als echte app in de échte app-supportmap: mijlpalen, eerste frame, een kunstmatige blokkade van 800 ms die één stallregel oplevert, en een nette afsluiting die de sessiemarkering weghaalt. De unit-tests (`test/log_file_test.dart`, `test/log_sink_test.dart`, `test/ui_stall_watch_test.dart`) bewijzen rotatie, sanering en de melder in een tijdelijke map; wat ze niet zien, is Windows — `%APPDATA%`, de virusscanner, hernoemen over een bestaand bestand. Daarom draait de spiegel-CI hem op macOS en Windows. De Windows-rookproef in `release.yml` leunt erop: hij wacht tot 60 s op de mijlpaal `opstart: eerste frame` in het geïnstalleerde logbestand en zet het log bij een fout in het releaselog — een proces dat leeft maar nooit een frame tekent, is voor de gebruiker "de app start niet".

### `make coverage`
- **Runs:** `flutter test --coverage --test-randomize-ordering-seed random --exclude-tags 'golden || benchmark || codec-matrix'`
  then `dart run tool/coverage_summary.dart --min=80 --require-instrumented` and `make test-benchmarks`.
- **Covers:** two things. (1) Line coverage across every `lib/` file a test
  imports. (2) That there **is** such a test for every `lib/` file.
- **Failure means:** coverage dropped below the floor (`--min` in the Makefile
  recipe, currently **80%**), **or** a `lib/` file is in no test at all.
- **Why (2) exists:** lcov only records files a test imported, so a file no test
  touches is not 0% — it is absent from the denominator altogether. Add a
  brand-new, wholly untested file and the percentage does not move a hair: the
  one case a coverage floor exists to catch is the one case it structurally
  cannot see. `--require-instrumented` enumerates `lib/` from disk instead and
  fails on any file missing from the report. The 92 files legitimately absent
  (counted 2026-08-30) are baselined in `uncoveredBaseline` with a reason each
  — platform halves / conditional-import facades (the VM test runner cannot load
  `dart:js_interop` code at all), files with no executable lines (`export`
  barrels, enums, const data tables), the per-language finding-template data
  tables under `lib/services/finding_templates/`, and one user-approved native
  binding (`meeting_media_core_webrtc.dart`, which needs a real device).
  *(Corrected 2026-08-15: this page still carried 60, the count from an earlier
  stand of the list.)* It is a **ratchet**: it may shrink, and the run prints a
  tip when a baselined file becomes covered — but only when that file also
  clears the per-file floor. A baselined file can sit in the report and still
  run almost none of its own lines; dropping *that* one from the list would trip
  `--per-file-floor` on the next run, so the run names it separately as
  something a test has to fix first.
- Since this supersedes `make test` (same suite, one run, plus the floor),
  `make check` depends on **`coverage`** rather than `test`.

### `make coverage-per-file`
- **Runs:** `dart run tool/coverage_summary.dart --per-file-floor`, over the
  report `make coverage` just wrote — no second test run.
- **Covers:** the worst case *per file* instead of the average: how many `lib/`
  files execute less than `perFileFloorPercent` (currently **34%**) of their own
  lines. The floor is a ratchet: it was raised on 2026-07-29, after tests were
  written for every file that sat below the new bar. *(Corrected 2026-07-30:
  this page still carried the starting value from 2026-07-21 after that
  raise.)*
- **Failure means:** at least one file sits below that floor. Write a test for
  it, or — only when it is a platform half or has no executable lines — put it
  in `uncoveredBaseline` with a reason.
- **Why it exists:** being in the denominator is not being executed. A test that
  imports a file without ever calling into it keeps that file in the report at
  0%, and an 80% average absorbs it without a ripple — on 2026-07-21 twenty-two
  `lib/` files were in exactly that state, 1.219 lines between them, and they
  passed both gates above. Neither the floor nor `--require-instrumented` can
  see this: one looks at the mean, the other only at whether a file is mentioned
  anywhere.
- **No budget, and no allow-list.** Until 2026-07-22 this gate carried a
  `filesBelowFloorBudget` counting how many files were allowed below the floor:
  39 at the start, then 21, then 0. A number that reads zero is a number
  somebody can raise; a gate that fails on *every* file below the floor is not.
  So the budget is gone: anything that drops below the floor is a test to
  write, not a number to adjust. The only escape is `uncoveredBaseline`, and that is a list
  with a reason per line — reserved for platform halves, files with no
  executable lines at all, and the one user-approved native binding that cannot
  run in a headless VM. This gate skips that list, so a file on it is not
  floored; that is also why the leave-the-list tip refuses to recommend dropping
  a baselined file that would land below the floor the moment it left.

### `make check-no-coverage`
- **Runs:** every static gate that `make check` runs, then `make test` instead
  of `make coverage` + `make coverage-per-file`. The full suite still runs, in
  randomised order; only the instrumentation is gone.
- **Covers:** exactly `make check` minus the two coverage floors.
- **Where it is used:** the pre-tag candidate gate in
  `.forgejo/workflows/release.yml` and manual `.forgejo/workflows/ci.yml`.
  **Do not use it in place of `make check` in your own working copy.**
- **Why it exists:** `flutter test --coverage` keeps a VM-Service connection
  open per test until the run ends, and that is both the slowest phase and the
  one that parallelises worst. Measured on the runner (task 661): 33 min 49 s of
  a 46-minute gate went to that single phase — on four cores of a 2018 Xeon. On
  a developer machine the same difference is small enough not to notice, which
  is exactly why it had to be measured on the runner rather than guessed at
  here.
- **How much it actually saves — less than that 74% suggests.** The suite still
  has to run; only the instrumentation goes. Measured locally: `make test` is
  112 s wall / 595 s CPU against `make coverage` at 147 s / 971 s — −24% wall,
  −39% CPU. On four cores the run is CPU-bound, so the wall saving approaches
  that −39%: an estimated 33 min 49 s → ~21 min, about **13 minutes off a
  46-minute gate**. Real, but not a step change; the machine itself is the
  factor of ten (see [Continuous integration](#continuous-integration)).
- **What it gives up, stated plainly:** the coverage floor and the per-file
  floor are not enforced in CI at all any more. They are unchanged and still
  mandatory — in `make check`, on the committer's machine, before `main`. This
  is a relocation, not a relaxation, and it only holds because the merge gate
  was already local (see the top of this document).

### `make check-static`
- **Runs:** exactly `$(STATIC_GATES)` — the same static gates `make check` runs,
  and nothing else: no `make test`, no coverage.
- **Covers:** formatting, static analysis, the toolchain, conventions, the
  privacy projection boundary, method length, dead-code, hardcoded visible text,
  comment language and improvement templates. Seconds each; no test-suite compile.
- **Where it is used:** `.forgejo/workflows/static-gate.yml`, on **every pull
  request** (#1118). It is the part of the gate fast enough to run per pull
  request on the server without the clock argument that moved the full gate to a
  tag.
- **Why it exists:** while the full candidate gate runs before tagging and the Linux
  gate runs nightly or on demand, these static ratchets ran nowhere between releases — so
  `main` drifted silently red (files, classes, a method and registrations over
  their ceiling, uncaught until someone tried to land a fix on top, #1118). This
  target puts the fast half of the gate back on the pull request, where an
  overrun is still an edit rather than history.
- **What it gives up, stated plainly:** the full test suite, the coverage floor
  and the per-file floor. Those are unchanged and still mandatory — in
  `make check`, on the committer's machine, before `main`. It is a safety net in
  front of that gate, not a replacement for it.

---

## Security & licence compliance

### `make licenses`
- **Runs:** `dart run tool/check_licenses.dart`
- **Covers:** the licence of every resolved Dart/Flutter package (direct +
  transitive).
- **Failure means:** a dependency uses an unrecognised or non-open-source
  licence — review it. See [`LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md) for
  the policy and the allow-list.

### `make sbom` / `make sbom-verify`
- **Runs:** `dart run tool/generate_sbom.dart` (and `--check` for `sbom-verify`).
- **Covers:** the Software Bill of Materials as described in the EU Cyber
  Resilience Act
  (Reg. (EU) 2024/2847, Annex I Part II §1). `make sbom` regenerates
  `sbom/ocideck.cdx.json` (CycloneDX 1.6) and `sbom/ocideck.spdx.json`
  (SPDX 2.3) from the files that are already the source of truth. `make
  sbom-verify` regenerates in memory and fails if the committed SBOM drifted
  (volatile timestamp/serial fields are normalised out first). The suite also
  fails if a component ends up in no dependency relation at all, or if a
  resolved Dart package carries no supplier — the two gaps that made the
  document look complete while it was not.
- **Failure means:** dependencies changed but the SBOM wasn't regenerated —
  run `make sbom` and commit the result. See [`SBOM.md`](SBOM.md) for the
  format, the covered components, and the CRA mapping.

### `make deps-check`
- **Runs:** `dart run tool/check_bundled_js.dart`
- **Covers:** the **vendored JavaScript bundles** inlined into the HTML export —
  marked, highlight.js, DOMPurify, Mermaid, and MathJax. It verifies two things:
  1. **Integrity** — each file's SHA-256 still matches
     `assets/web_export/MANIFEST.json`.
  2. **Known vulnerabilities** — it queries the [OSV](https://osv.dev) database
     for CVEs in the pinned versions.
- **Failure means:** a bundle drifted from the manifest (re-pin and refresh the
  manifest), or a pinned version now has a known vulnerability (upgrade it and
  refresh the manifest). This is the safe path to upgrade those bundles.

### `make catalogs-outdated` (advisory)
- **Runs:** `dart run tool/check_reference_data.dart --advisory`
- **Covers:** dezelfde bronnen als de blokkerende variant in `make deps-check` —
  WSTG, MASTG, MASWE, CWE, MIAUW en CVSS — maar dan zonder de build te breken.
- **Waarom apart:** het zijn twee verschillende vragen op twee verschillende
  momenten. De poort in `deps-check` vraagt *mag dit gemerged worden?*, en daar
  is verouderd terecht een blokkade. Dit doel vraagt *weet ik wat ik ga
  inpakken?*, en dat hoort vóór een release-build. Daar zou falen juist verkeerd
  zijn: een nieuwe upstreamversie is geen defect in wat je bouwt, en een controle
  die de release afbreekt wordt binnen twee releases weggevlagd — precies de
  zichtbaarheid kwijt die het doel was.
- **Draait vanzelf** als eerste stap van `scripts/build_release.sh`
  (`make build-release`), vóór de builds, zodat de melding niet onder twintig
  minuten compileruitvoer verdwijnt.
- **Exit 2 (geen netwerk) breekt de release niet**, maar zegt wel dát er niet
  gekeken is. Stilte mag hier niet als goedkeuring lezen.
- **Daarna:** `make refresh-catalogs` (→ `scripts/refresh_catalogs.sh`) haalt op
  wat upstream nú heeft — de doelversie komt uit dezelfde probes als deze
  controle, dus verversing en poort praten nooit over verschillende versies — en
  legt die versie meteen vast in de catalogus én in `docs/LICENSE_COMPLIANCE.md`
  (`tool/record_catalog_version.dart`). Eén commando maakt de melding dus weg.
  Dat was niet altijd zo: de Makefile haalde de bron op met een vastgezette
  versie en liet het bijschrijven aan jou, waardoor "werk bij met
  `make refresh-catalogs`" een advies was dat de melding niet kón wegnemen.
  `make refresh-lexicon` doet hetzelfde voor het gezondheidslexicon uit Orphanet.
- **In een release rijdt een verschoven momentopname vanzelf mee.**
  `scripts/release_auto.sh` ververst in fase 1 zelf wanneer upstream bewoog zónder
  dat de gegenereerde catalogus verandert — dan is het administratie, en het wordt
  een eigen commit op de release-branch. Raakt de verversing wél een gegenereerd
  deel, dan stopt de keten: dat verandert waar een rapport naar verwijst.
- **Meet wat je meedraagt.** Een bron met een commitdatum-probe krijgt een
  `probePath`: het pad waar onze generator uit leest. Zonder dat pad telt elke
  commit in andermans repository als veroudering — MASWE stond zo een release in
  de weg om een build-workflow die geen enkele zwakheid raakte.
  `reference_standards_test` dwingt het pad nu in beide richtingen af.
- **Stable én development zijn verschillende feiten.** WSTG en MASTG blijven
  op hun officiële, citeerbare release gebundeld; MASWE doet dat sinds v1.0.0
  ook. `make check-owasp-catalog-sources` resolveert daarnaast hun bewegende
  `master`/`main`-branches naar exacte commit-SHA's en valideert de paden,
  minimale invoerschema's en CC-BY-SA-licentie. Daarmee wordt bleeding edge
  zichtbaar zonder haar stil tot een release te promoveren. De controle draait
  blokkerend vóór `make check-release`; in `make catalogs-outdated` is dezelfde
  informatie adviserend.
- **Twee soorten bron, twee soorten melding.** Een standaard die verouderd is,
  laat de poort in `deps-check` vallen. Een bron met `advisory: true` in
  `lib/services/reference_standards.dart` meldt zich wél maar blokkeert nooit —
  dat is voor **detectielexicons**. Die brengen maandelijks uit, en bij een
  lexicon *vuurt* elke term, dus een verversing kost een termdiff lezen en de
  vals-positievencorpus opnieuw wegen. Een poort die daarop rood wordt, staat
  binnen twee maanden permanent rood en gaat uit.

### `make check-owasp-catalog-sources`

- **Runs:** `dart run tool/check_owasp_catalog_sources.dart`.
- **Covers:** de officiële release én de ontwikkelbranch van WSTG, MASTG en
  MASWE. Iedere ref wordt via een minimale Git-fetch op een exacte commit-SHA
  vastgezet. De poort controleert vervolgens de bronpaden, herkenbare records,
  het WSTG-JSON-schema en de CC-BY-SA-4.0-licentie.
- **Failure means:** upstream heeft een map, schema of licentie gewijzigd en de
  lokale generator kan niet meer aantoonbaar dezelfde soort catalogus maken.
  Werk het bronmanifest of de generator bij vóór de release.
- **Development is geen release:** een nieuwe commit op `master` of `main` is
  zichtbaar in de tabel, maar maakt de stabiele bundel niet verouderd. Zo blijft
  de offline catalogus citeerbaar, terwijl veranderingen vóór de volgende
  officiële versie wel vroeg worden gezien.
- **In de keten:** blokkerend en vóór de lange `check-full` in
  `make check-release`; adviserend als onderdeel van `make catalogs-outdated`.

### `make check-web`
- **Runs:** `make build-web`, then `dart run tool/check_web_hardening.dart`,
  `dart --disable-dart-dev tool/pack_web_release.dart --check` and
  `dart run tool/check_bundled_docs_fresh.dart build/web`.
- **Covers:** three things about the built `build/web`.

  *Hardening* — a strict CSP in `index.html` (`script-src 'self'
  'wasm-unsafe-eval'`, no `unsafe-inline`/`unsafe-eval`, `connect-src 'self'
  https: wss: blob:` — `wss:` is the videocalls module's signalling
  socket (#2544); `blob:` is *required*, not tolerated: without it a dropped
  file cannot be read back and drag-and-drop dies silently,
  `object-src 'none'`, `form-action 'none'` — that last one does *not* fall back
  to `default-src`, so it is asserted separately), CanvasKit **self-hosted**
  (local wasm + the `useLocalCanvasKit` flag), and the UI font **bundled** — so
  the running app pulls zero third-party origins. It also walks `web/` and
  asserts that **every** entry reached `build/web`, minus what `nietUitleveren`
  deliberately drops. Those files are copied by `flutter build web` rather than
  placed by the packing step, so a test on the source file cannot see whether
  they survived — and #1888's dotfile sweep proved they might not: it removed
  `.htaccess` (header-form hardening, #849) and `.well-known/security.txt` (the
  RFC 9116 disclosure address) from the bundle, and only the first was pinned by
  name, so the reporting address vanished with no gate going red. Deriving the
  list from `web/` instead of naming files covers whatever is added there next.

  *Release artefacts* — that `LICENSE.md`, `THIRD_PARTY_NOTICES.md` and the
  three SBOM files are in the bundle, and that `SHA256SUMS` describes exactly
  the files that are there. It complains about a file that was **added** after
  packing as loudly as about one that changed, which is the case that actually
  bites: a later build step that drops something in would otherwise fall outside
  the list unnoticed.

  *Bundled docs fresh* — every Markdown asset declared in `pubspec.yaml` (the
  in-app documentation) matches its `docs/`/root source **byte for byte** in the
  built bundle. The docs are plain assets, so a *clean* build always carries the
  current text; but the project deliberately avoids `flutter clean` and the
  forge's macOS runner is persistent, so an *incremental* build could ship stale
  documentation while everything else is current. `check_bundled_docs_fresh.dart`
  closes that gap by construction, naming any file that is stale or missing. It
  rewrites nothing — the fix is a clean rebuild.
- **Failure means:** a change weakened the CSP, re-introduced a CDN/font fetch,
  dropped `.htaccess` or `security.txt` from the bundle, moved something in the
  bundle after it was sealed, or an incremental build shipped documentation
  older than `docs/`; the scripts list every broken invariant. See [`BUILD.md`](BUILD.md) for the hardened build and for what the
  checksum list does and does not prove.
- **Note:** the packing logic itself is tested in
  `test/pack_web_release_test.dart`, which runs in `make check` — so a broken
  checksum list surfaces without waiting for a web build. That file also mirrors
  the real `web/` tree into a stand-in bundle and asserts nothing from it is
  swept away, which puts the invariant in the ordinary local gate. #1888 merged
  green precisely because its own test used a
  hand-built bundle that happened to contain none of the files it broke.
  `make check-full` runs the whole target — a real `flutter build web` — locally;
  [`web-gate.yml`](#forgejoworkflowsweb-gateyml--automatic-browser-acceptance-3212)
  can repeat it on Linux when deliberately requested.

### `make deps-outdated` (advisory)
- **Runs:** `flutter pub outdated`
- **Covers:** dependency freshness only. **Advisory** — it may need network
  access and an outdated package is not in itself a regression. Not part of the
  required gate.

### `make sast`
- **Runs:** `semgrep scan --config semgrep/ocideck.yaml --metrics=off --error`
  over `lib/`, `tool/` and `test/`. Needs the `semgrep` binary
  (`brew install semgrep`).
- **What "SAST" means here, precisely.** Three project-specific rules and no
  vendored community ruleset. That is narrower than the label suggests, and the
  narrowness is the point: a community pack for Dart barely exists, and
  `--config auto` would fetch rules over the network at scan time. Read this as
  "three invariants a parser can check", not as "a general static analysis
  sweep" — the general sweep is `flutter analyze --fatal-infos` plus the
  purpose-built gates above. *(Stated 2026-07-22, because the word SAST reads
  wider than the ruleset is.)*
- **Covers:** three invariants that the Dart-specific tools do not check —
  certificate validation being overridden outside `net_guard.dart`, a subprocess
  started outside the git layer (it escapes NetGuard), and a non-cryptographic
  `Random()` bound to a name that says "secret".
- **Rules are local and committed**, in [`semgrep/ocideck.yaml`](../semgrep/ocideck.yaml).
  Deliberately not `--config auto`: that fetches rules over the network at scan
  time and reports metrics. Local rules keep the gate offline and reproducible,
  the same reason `deps-verify-offline` exists.
- **Why Semgrep at all**, given `check_conventions.dart` already knows the AST:
  because it parses, and grep does not. Writing these rules, a grep for
  `badCertificateCallback` returned three hits in `lib/` — all three inside doc
  comments explaining the pinning design. Semgrep returns none, and flags only a
  real assignment. The ruleset is scoped to that difference and does not repeat
  the existing gates.
- **Failure means:** a rule matched. Read it before silencing it; each rule is
  deliberately narrow (the randomness rule keys on the *variable name* so a
  `Random()` for an animation stays quiet).
- **Both directions are tested:** zero findings across the whole of `lib/`,
  `tool/` and `test/` on `main`, and three findings on a file with planted
  violations — with the commented-out equivalents correctly ignored.

  *(Corrected 2026-08-30: this read "627 files", undated, while the three
  directories held 2,211 Dart files. A file count that moves with every commit
  says nothing a reader can use — the scope does, so the scope is what is stated.
  The `uncoveredBaseline` count above kept its number because a reader compares
  it against the list in `coverage_summary.dart`, but it now carries the date it
  was counted.)*

### `make check-secrets`
- **Runs:** `gitleaks` over the working tree and over all history, then
  `trufflehog` over both, with `--redact` / `--no-verification`. Needs both
  binaries (`brew install gitleaks trufflehog`).
- **Covers:** credential-shaped strings anywhere in the repository, including
  commits that added a secret and later removed it. Two scanners rather than
  one because they disagree usefully: gitleaks matches entropy and rule
  patterns, trufflehog carries per-provider detectors.
- **Failure means:** something outside the allowlist looks like a credential, or
  a scanner binary is missing. Triage by hand — do not silence a finding without
  reading it.
- **Required before a PR.** Wired into `check-full`, deliberately **not** into
  `check`: the everyday gate cannot assume external binaries are installed.
- **Verification is off on purpose.** Trufflehog would otherwise send candidate
  secrets to the issuing service to see whether they are live — outbound traffic
  carrying credentials to third parties, which contradicts the project's own
  premise. Verify a single finding by hand if it ever matters.
- **What is excluded, and the price:** see [`.gitleaks.toml`](../.gitleaks.toml)
  and [`.trufflehogignore`](../.trufflehogignore). Generated output (`build/`,
  `.dart_tool/`) is skipped as noise. The OciWacht detection corpus —
  `lib/services/privacy/privacy_digital_rules.dart` and the `test/privacy_*`
  fixtures — is skipped because those files exist precisely to hold
  credential-shaped values. The price is real and is stated in the config: a
  genuine secret placed in one of those files would not be caught, and would not
  stand out visually either.

### `make shellcheck`
- **Runs:** `shellcheck scripts/*.sh` at the default severity, so nothing is
  filtered out. Needs the `shellcheck` binary (`brew install shellcheck`).
- **Covers:** every committed shell script — today
  [`scripts/build_release.sh`](../scripts/build_release.sh) and
  [`scripts/regenerate_icons.sh`](../scripts/regenerate_icons.sh). Both are
  clean, which is why the gate could be added with no baseline and no
  exemptions.
- **Why it exists.** Dart in this repository passes a compiler, an analyzer at
  `--fatal-infos`, and eight purpose-built gates. Shell passed nothing. That
  asymmetry was fine while there was one script that only a release manager ran
  by hand; it stopped being fine when a second script started producing
  committed artefacts. ShellCheck catches the classics that only bite on the day
  it matters: an unquoted variable that splits on a path with a space, a glob
  that silently matches nothing, an exit code swallowed by a pipe.
- **Failure means:** ShellCheck found a defect, or the binary is missing. Read
  the finding; it links to a wiki page explaining the case.
- **Wired into `check-full`, deliberately not into `check`** — same reason as
  `sast` and `check-secrets`: the everyday gate cannot assume external binaries.
- **Both directions are tested:** zero findings over both scripts, and a genuine
  failure (exit non-zero, SC2086 reported) on a planted unquoted expansion. That
  second half is not a formality. The first plant tried — a variable assigned a
  literal path and then used unquoted — produced *no* finding, because
  ShellCheck tracks the value and knows the expansion is safe. A gate proven only
  against a plant it was never going to catch proves nothing.

### `make dast` (advisory)
- **Runs:** an OWASP ZAP **baseline** (passive) scan in a container against a
  served build. Without arguments it runs `make build-web`, serves `build/web`
  on `DAST_PORT` (default 8091), scans, and tears the server down. Point it at a
  real instance with `make dast DAST_URL=https://…`.
- **Needs** a container runtime. On macOS: `brew install colima docker && colima
  start`. Docker Desktop also works but is proprietary; colima is the
  open-source equivalent and is what this was built against. The ZAP Homebrew
  cask is *not* an option — it fails the macOS Gatekeeper check and is scheduled
  for removal. If colima is installed but its VM is stopped, both this target
  and `make check-release` start it automatically (`colima start` is
  idempotent — a no-op with a warning if it's already running) rather than
  requiring a separate step before every tag.
- **Advisory, not a gate — but part of the pre-tag pass.** It stays out of
  `check`/`check-full`, but [`make check-release`](#make-check-release) runs it
  once, advisory and non-blocking, against the live host — the quality slag you
  run before the release candidate is tagged. That timing is the point: a finding
  before the tag can still hold back a release, whereas a scan after deploy only
  speaks once the site is already live. A finding is for a human to weigh and, if
  real, file as an issue (this is how #849 came to be). Only if no container
  runtime is reachable even after the auto-start attempt does the step skip
  itself, with a clear message.
- **Be honest about what it can see.** The CSP is already pinned exactly by
  [`make check-web`](#make-check-web) from the meta tag, so ZAP does not improve
  on that. Its spider cannot traverse the UI — CanvasKit paints into a canvas,
  so there are no links or forms to follow and only the initial load is
  observed. Against the local server, most header findings are about *that
  server*.
- **What it silences, and nothing more:** [`zap/baseline.conf`](../zap/baseline.conf)
  ignores exactly three rules, all pure artefacts of `python3 -m http.server`
  (leaked `Server` version, its cache headers, and the "Modern Web Application"
  observation). Everything a real host would have to answer for — CSP delivered
  as a header, `Permissions-Policy`, `Cross-Origin-Embedder-Policy`,
  anti-clickjacking, `X-Content-Type-Options` — stays visible on purpose, so the
  list still says something the day this is published somewhere.
- **Known noisy:** rule 10027 (*Information Disclosure — Suspicious Comments*)
  fires on the vendored export libraries, not on our own `index.html`. It is
  left visible rather than silenced, because silencing a rule nobody has read is
  how a scanner stops being worth running.
- **Its first run earned its keep:** it found that the CSP has no `form-action`
  directive, which does *not* fall back to `default-src`. `frame-ancestors` is a
  different matter — it is present but browsers ignore it in a `<meta>` tag, and
  `web/index.html` already documents exactly that.

### `make trivy` (advisory)
- **Runs:** `trivy fs --config trivy.yaml .` (needs the external
  [`trivy`](https://trivy.dev) binary; `brew install trivy` on macOS).
- **Covers:** known **CVEs in the resolved Dart packages** (`pubspec.lock`) —
  which `make licenses` checks for licence but not for vulnerabilities — plus a
  **committed-secret sweep** over the repo. Scanners and scope are pinned in
  [`trivy.yaml`](../trivy.yaml).
- **Advisory** and deliberately **not** wired into `check`/`check-full`: the
  gate can't assume the `trivy` binary is installed, and Dart/pub advisory
  coverage is still thin, so a finding is a prompt to review rather than a build
  break. Container/IaC scanners are omitted — OciDeck ships no images or IaC.

### `make check-pins` (advisory)
- **Runs:** `dart run tool/check_pinned_versions.dart` (`--offline` validates the
  manifest without hitting the network).
- **Covers:** every third-party CI version pinned to an **exact** value in
  [`.github/pinned-ci-versions.json`](../.github/pinned-ci-versions.json), in two
  kinds that age identically while looking nothing alike in a workflow:
  - **actions** — `uses: owner/repo@vX.Y.Z` (currently `aquasecurity/trivy-action`);
  - **tools** — a scanner binary a `run:` block downloads by version
    (`gitleaks`, `trufflehog`, `semgrep`), pinned since #799/#800.

  It asks each upstream for its latest version and flags anything behind — the
  CI analogue of `make deps-check`. Two sources, because the three scanners do
  not ship the same way: a GitHub release carries `tag_name`, PyPI carries
  `info.version`. Semgrep is read from PyPI and not from its GitHub release,
  because the workflow installs it with `pip`; "latest" has to mean the latest
  version that install path can actually reach. Actions on a floating major tag
  (`@v4`, `@v2`) auto-update and are intentionally not tracked, and Flutter is
  absent because its version already has one source (`.tool-versions`, guarded by
  [`make check-toolchain`](#make-check-toolchain)).
- **Why the scanners belong here** (#802): a pin without a freshness monitor rots
  silently, and for a secret scanner that is not cosmetic. One that stands still
  keeps exiting 0 while missing the credential shapes invented after it — green
  because it did not know what to look for, the same failure mode as a history
  scan on a shallow clone.
- **Advisory** and not part of the gate (it needs network access and a bump is a
  prompt, not a regression). When it reports a newer release, bump the version in
  **every** workflow that carries it *and* in the manifest, in the same commit.
- **That the manifest still matches the workflows is a separate question, and it
  *is* a hard gate.** `test/pinned_versions_manifest_test.dart` runs in the suite,
  offline, and fails on a version that drifted between the manifest and a
  workflow, on the two workflows disagreeing with each other, and — the one that
  matters most — on any `*_VERSION:` pin appearing in `.github/workflows/` or
  `.forgejo/workflows/` that the manifest does not list. Without that last check
  the manifest could go stale by *omission*: add a fourth scanner, forget the
  manifest, and nothing watches it.

---

## Enforced behaviours worth calling out

- **Localization is enforced by a test.** `test/app_localizations_test.dart`
  fails if any `context.l10n.d('Nederlandse brontekst')` string lacks a
  translation in **every** supported language (Dutch is the source, so each of
  the other **30** languages needs an entry). Use `make add-l10n SPEC=…` to insert
  a string into every per-language file in `lib/l10n/translations/` at once, or
  `make test` goes red.
- **Path / SSRF guards** are covered by `test/asset_path_guard_test.dart`,
  `test/project_path_security_test.dart`, and the net-guard tests — they keep
  deck-supplied paths and URLs from escaping the project or reaching internal
  hosts.
- **HTML-export sanitisation** is covered by `test/export_sanitization_test.dart`:
  the export carries a strict, nonce-based CSP (no `unsafe-inline`/`unsafe-eval`,
  `object-src 'none'`) and any `</script>` an untrusted deck injects is escaped
  so it can't break out of the inert markdown data holder.
- **Class-level guards** catch whole bug *families*, not just known cases:
  - `test/network_sink_guard_test.dart` — a source scan that fails if any
    egress primitive appears outside the files that apply `NetGuard`, so a new
    sink cannot reintroduce SSRF. It covers `NetworkImage` /
    `VideoPlayerController.networkUrl`, raw `HttpClient`, **and** the other ways
    to open a socket: `package:http`, `package:dio`, `Socket`, `SecureSocket`,
    `WebSocket`, `RawDatagramSocket`. That last group was added after the guard
    was found to scan for `HttpClient(` alone — which made its own promise
    ("a new raw client fails this test") untrue for every other primitive: an
    `http.get(deckSuppliedUrl)` anywhere in `lib/` passed every gate untouched.
  - `test/markdown_roundtrip_fuzz_test.dart` — an adversarial corpus (pipe,
    `-->`, `<br>`, backslash, HTML metachars, newlines) through every lossless
    field, so a new escaping bug fails instead of silently losing author text.
  - the `ThemeProfile.fromJson` fuzz in `test/settings_provider_test.dart` —
    every style colour must read back as `#RRGGBB` and every font as a
    whitelisted family, blocking CSS/HTML injection via an imported theme.
  - `test/style_profile_export_test.dart` — the standalone `.ocideckstyle`
    carrier of that same profile: a file without the format marker, with an
    unsupported version, or over the size cap is refused rather than half-read;
    an embedded logo is accepted only on its magic bytes (a declared MIME type
    is ignored); a bare `logoPath` from someone else's disk is dropped; and a
    crafted colour in a file still comes back neutralised — so the hardened gate
    is proven on the carrier that actually crosses machines.
  - `test/privacy_scan_redact_parity_test.dart` — the privacy scanner, the
    projection and the redaction manifest each name their fields by hand, in
    three files the compiler never connects. This test holds the three lists
    against each other, so a field that is scanned but not redacted (which
    leaves the user a finding that *Redact* cannot clear, while the value still
    exports) fails by name instead of shipping.
  - `test/privacy_region_coverage_test.dart` — every country pack you can switch
    on has at least one rule, and every rule hangs on a pack you can switch on.
    Both directions matter: a pack with no rules lets "nobody looked" read as
    "nothing found", and a rule outside every pack never runs at all.
  - `test/log_no_content_test.dart` — a source scan of `lib/` for the shapes
    that put deck or file *contents* into a log message (a collection joined,
    taken from, or sliced into the text). It cannot judge a lone variable that
    happens to hold a cell value; it does catch the pattern that actually did it.
  - `test/trademark_notices_test.dart` — every brand OciDeck carries as a
    *feature* sits in an enum (`VideoSourceKind`, `WebdavServerKind`), so the
    test holds those enums against the trademark table in
    `THIRD_PARTY_NOTICES.md`: a new embed provider or WebDAV flavour fails here
    before its brand name can reach the interface unattributed. It also requires
    each branded row to disclaim affiliation, because naming only the owner
    leaves the suggestion of a partnership standing.
  - `test/pinned_versions_manifest_test.dart` — the three scanner versions are
    written out in **two** workflow files, so a bump has three places to land and
    two of them are easy to forget. This holds
    [`.github/pinned-ci-versions.json`](../.github/pinned-ci-versions.json)
    against both workflows in every direction, including the one that has no
    author to remember it: any `*_VERSION:` pin in either workflow directory that
    the manifest does not list fails here. A pin nothing monitors ages silently
    (#802), and for a secret scanner that means green because it did not know
    what to look for.
  - `test/explain_suite_failure_test.dart` — the load-failure explanation
    described under [When the gate fails on something that is not your
    change](#when-the-gate-fails-on-something-that-is-not-your-change) hangs off
    **every** `flutter test` line in the `Makefile`, and nothing but this test
    notices a new line that skips it. Its first duty is the opposite of
    reassurance: a file that fails to load because it does not compile must be
    reported as a *real* failure, never filed under the known one — otherwise
    the explanation sends someone away from a genuine bug while the tests in
    that file quietly do not run. It also holds the two wiring properties that
    would fail expensively and in silence: the `||` branch must still `exit 1`
    (or a red suite turns green because printing the explanation succeeded), and
    `clean-test-cache` must not reach past `build/test_cache` (a `rm -rf build`
    takes the compiled native layer that dartcv4's build hooks produced with it,
    forcing a slow OpenCV recompile on the next platform build).

### Targeted test groups

For focused work, run only the relevant slice instead of the whole suite:

| Target | Covers |
| --- | --- |
| `make test-contracts` | Markdown generation/parsing, save-load round-trips, field migration |
| `make test-preview`   | Slide rendering, footers, TLP, inline Markdown, charts/text styles |
| `make test-export`    | PDF/PPTX export and project file-save behaviour |
| `make test-state`     | Providers, undo/redo, search/replace, settings, recovery |
| `make test-services`  | Image, caption, and description sidecar services |
| `make test-presenter` | Fullscreen presenter navigation and keyboard shortcuts |

### Manual tools (not gates)

- **`make mutate`** — a lightweight mutation check for the *dead/untested
  boolean-operand* bug class that `dart analyze` and line coverage both miss
  (an `||`/`&&` operand that can never be true — the line is still hit via
  another operand). It forces each `String.startsWith`/`endsWith` predicate in a
  target file to false and reruns the given tests; a **surviving** mutant is a
  dead or untested predicate to review. Slow and triage-heavy, so it stays out of
  `make check`. Override the target: `make mutate FILE=lib/services/markdown_service.dart TESTS="test/markdown_round_trip_test.dart"`.
- **`make test-golden`** — visual-regression goldens for the slide renderer
  (`test/golden/`). Renders **every slide type** through
  `SlidePreviewWidget` (the
  widget behind the editor preview, presenter, thumbnails and the PDF/PPTX
  raster) with the default flutter-test font, so the PNGs catch layout /
  structure / colour regressions (elements moving, resizing, disappearing, wrong
  theme colours) without depending on glyph rendering. The PNGs are pixel- and
  **platform-specific**, so they are tagged `golden` and **excluded from the
  default suite** — run them on **one** platform. `make test-golden` compares;
  `make test-golden UPDATE=1` accepts an intentional visual change. The target
  runs `flutter test test/golden --tags golden`, so it loads only the golden
  directory. Keep golden-tagged tests there; `macos_gate_concurrency_test.dart`
  guards literal tags outside that directory. On macOS, the workflow
  compares committed PNGs for matching PRs from repository branches and
  matching pushes to `main`. PR checks are advisory because the Mac host is
  sometimes offline. A fork needs a maintainer branch to use that host.
  The release candidate compares the exact commit before tagging.

  Linux and Windows have no pixel-golden suite. Flutter's test font does not
  make platform rasterisation and text fallback identical, so the Mac PNGs
  would give unreliable comparisons there. Both platforms have native app
  journeys and ordinary widget assertions, which do not compare rendered
  pixels.

  *Corrected 2026-07-22 (#617): this said "each slide type" while the file
  covered **eight** of the 24 types there were then. Everything built after the
  first round — chart, cockpit, timeline, scorecard, finding, checklist, scopeMatrix, discoveries,
  findingsSummary, question — had no visual regression test at all, so a theme
  change could shift their layout with nothing turning red. The loop is now over
  `SlideType.values`, which also means a new type gets its golden without anyone
  remembering to add one. (Corrected again 2026-08-30: the sentence above still
  read "every one of the 24 slide types" while the enum had reached 32. A loop
  over `SlideType.values` needs no count beside it.)*

- **`make clean-test-cache`** — deletes `build/test_cache` and nothing else.
  `flutter test` keeps an incremental kernel cache there
  (`build/test_cache/build/<hash>.cache.dill.track.dill`, around 120 MB on this
  project); this removes it, at the cost of one full recompile on the next
  suite run. Reach for it when a `Failed to load` survives a re-run — see
  [below](#when-the-gate-fails-on-something-that-is-not-your-change).
  Deliberately *not* `flutter clean`: `build/` also holds the compiled native layer
  (dartcv4/OpenCV, built through the native-assets hooks), and a clean forces a slow
  recompile on the next platform build.

---

## When the gate fails on something that is not your change

The [timing-sensitive test register](TEST_RELIABILITY.md) records known
timing dependencies and how to investigate an intermittent result.


### `Failed to load "…_test.dart"` followed by a type-cast error

**The signature** (#798) — the named test file differs from run to run:

```
Failed to load "test/<varies>_test.dart":
type '_Map<String, dynamic>' is not a subtype of type 'List<dynamic>' in type cast
```

This is a failure to **load** a test file, not a failure inside it: the tests in
that file never ran, and they are not in the pass count either. The tell is that
the named test is green when you run it on its own.

**What to do:** re-run. If it comes back, `make clean-test-cache && make check`
— and then read the last paragraph of this section, because a persistent one
would be new information.

**Where it actually comes from.** The throwing line is known:

```
stream_channel/lib/src/multi_channel.dart:143
    _inner!.stream.cast<List>().listen(...)
```

`MultiChannel` multiplexes several logical channels over one connection, so
every frame on that connection has to be a `[id, payload]` **list**. A bare
`List` in a cast is `List<dynamic>` to the VM — which is why the message reads
exactly like that, and why the stack is
`CastStreamSubscription._onData` with nothing but `dart:async` frames above it.
So a JSON **object** arrived on a wire that only carries frames. In `flutter
test` that wire is the one between the tool and the test process
(`_pipeHarnessToRemote`, `packages/flutter_tools/lib/src/test/flutter_platform.dart`),
which is JSON over a WebSocket.

**So it has nothing to do with a damaged kernel cache.** That was the first
suspect and it is wrong — see the ruled-out table below. What the two 2026-07-24
incidents and the one reproduced while writing this have in common is *load*:
all three were in the `coverage` phase, the heaviest and most concurrent one,
and the reproduction happened while a second `flutter test` was running on the
same machine. Three occurrences is not a sample either, so that is where the
knowledge currently stops: the failing line is certain, the trigger is not.

Clearing the cache "fixing" it is consistent with this — a full recompile
changes the timing of the whole run — but so is simply running again.

**What is known about the cache itself**, since it was the first suspect and
someone will suspect it again: `flutter test` writes it, nothing in this
repository configures it, and its filename is a hash of **only** the
dart-defines and the extra front-end options
(`getDefaultCachedKernelPath`, `packages/flutter_tools/lib/src/bundle.dart`).
The Flutter version and the package resolution are *not* part of it, so the same
cache file is reused across an SDK upgrade or a dependency change. Worth knowing;
not the cause here.

**What was ruled out.** Three ways of damaging the cache were tried against a
real run of this suite, and `flutter test` shrugged off all three — it fell back
to a full compile and passed:

| Damage | Result |
| --- | --- |
| Truncated to half its length | green |
| ~2,800 bytes flipped mid-file | green |
| Replaced by a valid dill compiled from a different source tree | green |

So the naive reading — "the file got corrupted" — does not hold. Whatever this
is, it is not a broken cache file that the compiler chokes on. Nobody needs to
repeat these three experiments.

**If it happens again, keep the evidence.** The *trigger* is not diagnosed, and
a re-run destroys the state it happened in. Three things, none of which takes a
minute:

1. `cp build/test-report.json /tmp/report-<datum>.json` — the machine-readable
   report of the failed run, which names the file and carries the stack;
2. the full terminal output, not the tail — the suite position and the
   surrounding test names are the load signal;
3. what else was running. The one thread across all three known occurrences is a
   busy machine, so `uptime` and whether a second `flutter test` was going are
   worth more here than anything about the tree.

**Upstream.** Two relevant reports, neither of them this bug:

- [flutter/flutter#49351](https://github.com/flutter/flutter/issues/49351) —
  the same error *shape* (`'…' is not a subtype of type 'List<dynamic>' in type
  cast`), also blamed on a carried-over `.dill.track.dill`. Closed in 2020: the
  cause turned out to be a **package version difference** between two
  environments, not a cache defect. Worth knowing because the cache was the red
  herring there too.
- [flutter/flutter#128563](https://github.com/flutter/flutter/issues/128563) —
  **open**. `flutter test`'s sibling cache under `build/` is not invalidated when
  Flutter changes the format it holds, and the report's own conclusion is that
  the only remedy is to clear it and that it is not obvious that this is what is
  needed. Different cache, same complaint as this section.

**You should not have to remember any of this.** Every `flutter test` in the
`Makefile` carries two things: `$(SUITE_REPORT)`, which writes a machine-readable
report to `build/test-report.json` **alongside** the normal terminal output, and
`$(ON_SUITE_FAILURE)`, which on a red suite runs
[`tool/explain_suite_failure.dart`](../tool/explain_suite_failure.dart) over that
report. It names the files that failed to *load*, and says whether that is the
known channel failure above or a genuine one.

Three properties, in the order they matter:

- **It cannot hide a real problem.** A file that does not compile is also a load
  failure, and it is reported as a real one — with the sentence that otherwise
  goes missing, that the tests in it did not run and are not in the count.
  `test/explain_suite_failure_test.dart` asserts exactly that, for a missing
  `main`, a compilation failure, and an unrelated type-cast error.
- **It cannot swallow the result.** It reads a side channel; the terminal output
  streams past untouched and the exit code is still the suite's.
- **It stays quiet.** No load failure, no output — an ordinary red test gets no
  extra paragraph.

Why a report rather than filtering the output: piping `flutter test` costs it the
single updating progress line and turns a run into thousands of lines. The gate
would be worse to watch in exchange for a message you see twice a year.

`test/explain_suite_failure_test.dart` also holds the wiring: a new `flutter
test` line that skips either variable fails, and so does a `clean-test-cache`
that reaches beyond `build/test_cache`.

---

## Escaped bugs reviewed in November 2026

The [bug closure procedure](../CONTRIBUTING.md#closing-a-bug-that-escaped-to-users)
was checked against eight reports submitted by accounts other than the
maintainer and labelled `bug` in Pawprint, using the created-date window
2026-10-25 through 2026-11-25 UTC. The original issue cited thirteen reports
without a list or a query. The sample below uses the eight tracker records
identified with these explicit filters.

| Report | Where it should have been caught |
| --- | --- |
| [#2612] | A documentation render check. The section was present in the source, but the raw-text tag hid it on Forgejo. The Markdown raw-text tag check now covers that input. |
| [#2660] | A browser journey with a real style edit and image input. The automatic browser probe added in #3212 now exercises a logo change. |
| [#2899] | Native pointer interaction on a Wayland compositor. Successful startup with a window establishes neither input delivery nor behaviour on Sway. |
| [#3106] | Compositor-driven resizing with a scale change. The Linux X11 and Wayland startup probes establish the backend and first frame. Live scale changes need separate coverage. |
| [#3145] | File discovery with a renamed deck in a linked library directory. The scan regression checks the symlink case. |
| [#3148] | An AppImage consumer job with a clean dependency environment and a required app frame. The earlier image supplied the missing library. See #3197–#3199. |
| [#3149] | Closing a real extended-desktop presentation with Escape. The bounded-channel regression proves the control returns when the audience channel is stuck. |
| [#3150] | Native presentation with extended displays and a display disappearing during placement. The snapshot regression in #3216 covers Dart decisions, and native multi-display acceptance is tracked in #3209. |

The recurring gap in this sample is native desktop behaviour after startup.
Four reports concern live compositor, input or display changes. See
[#3209](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3209) for the
extended-display scenario.

[#2612]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/2612
[#2660]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/2660
[#2899]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/2899
[#3106]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3106
[#3145]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3145
[#3148]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3148
[#3149]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3149
[#3150]: https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/3150

## Continuous integration

Pawprint’s registered Actions runners read `.forgejo/workflows/`. The GitHub
mirror runs the Windows release/build and test jobs. The maintainer runs the
full local checks as described in [CONTRIBUTING.md](../CONTRIBUTING.md).

### Main branch protection

The [versioned main rule](../.forgejo/main-branch-protection.json) records the
expected settings. Use `make check-branch-protection` with a Pawprint
administrator login in `tea`, `OCIDECK_FORGE_TOKEN`, or the configured
`forgejo-pawprint-api` keychain entry. It reads the rule and reports differences.
The repository keeps DCO sign-off and release-artifact signatures. Git commit
signatures remain optional while there is no maintained set of verified
contributor and automation signing keys. Review that decision when key
management is in place for both.

### Pawprint workflow triggers

This table records when a workflow starts. The release workflow is dispatched
by the release script, and candidate success gates tagging. Pull-request jobs
report results before a merge. The main-branch rule determines whether their
status is required.

The app journey, Linux start probe, macOS goldens, browser acceptance and
native build workflows use path filters for automatic runs. Documentation-only
changes, including package READMEs, skip these builds and tests. Markdown
product templates under `assets/` still count as app input. The PR secret scan
also covers documentation commits. A matching push to `main` replaces an older
automatic run of the Linux start probe, macOS goldens or browser acceptance
on `main`. Manual runs have their own concurrency groups. Scheduled runs and
release candidates follow their own workflows and triggers.

<!-- BEGIN PAWPRINT WORKFLOW TRIGGERS -->

| Workflow | Trigger on Pawprint | When it runs |
| --- | --- | --- |
| [`app-journey.yml`](../.forgejo/workflows/app-journey.yml) | `pull_request` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `linux/**`, `macos/**`, `windows/**`, `native/**`, `.forgejo/ci-image/**`, `.forgejo/workflows/app-journey.yml`, `.github/workflows/windows-app-journey.yml`, `dart_test.yaml`, `tool/app_journey.py`, `tool/run_desktop_smoke.dart`, `integration_test/desktop_lifecycle_test.dart`, `integration_test/document_navigation_profile_test.dart`, `integration_test/windows_video_navigation_test.dart`, `integration_test/support/**`, `test/support/**`, `test_driver/**`, `scripts/gate_lock.sh`, `scripts/run_linux_wayland_session.sh`, `scripts/prepare_linux_probe.sh`, `scripts/verify_linux_ci_image.sh`, `scripts/prepare_macos_app_journey_sdk.sh`, `scripts/wait_windows_app_journey.py`, `scripts/prepare_windows_video.ps1`, `test/app_journey_test.py`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic before merge |
| [`app-journey.yml`](../.forgejo/workflows/app-journey.yml) | `schedule` · `27 3 * * *` | Automatic on the default branch, on schedule |
| [`app-journey.yml`](../.forgejo/workflows/app-journey.yml) | `workflow_dispatch` | On demand |
| [`ci-image-scans.yml`](../.forgejo/workflows/ci-image-scans.yml) | `workflow_dispatch` | On demand |
| [`ci-image-scans.yml`](../.forgejo/workflows/ci-image-scans.yml) | `push` · `branches` `main` · `paths` `.forgejo/ci-image/scans.Dockerfile`, `.forgejo/workflows/ci-image-scans.yml`, `.github/pinned-ci-versions.json` | Automatic on push to main |
| [`ci-image.yml`](../.forgejo/workflows/ci-image.yml) | `workflow_dispatch` | On demand |
| [`ci-image.yml`](../.forgejo/workflows/ci-image.yml) | `push` · `branches` `main` · `paths` `.forgejo/ci-image/Dockerfile`, `.forgejo/workflows/ci-image.yml`, `.tool-versions` | Automatic on push to main |
| [`ci.yml`](../.forgejo/workflows/ci.yml) | `workflow_dispatch` | On demand |
| [`debian13-build.yml`](../.forgejo/workflows/debian13-build.yml) | `workflow_dispatch` | On demand |
| [`debian13-build.yml`](../.forgejo/workflows/debian13-build.yml) | `push` · `branches` `main` · `paths` `.forgejo/workflows/debian13-build.yml`, `scripts/debian13_builder/**`, `scripts/build_debian13_release.sh`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `!**/*.md` | Automatic on push to main |
| [`linux-build.yml`](../.forgejo/workflows/linux-build.yml) | `workflow_dispatch` | On demand |
| [`linux-build.yml`](../.forgejo/workflows/linux-build.yml) | `push` · `branches` `main` · `paths` `pubspec.yaml`, `pubspec.lock`, `linux/**`, `third_party/**`, `native/audio_tools/**`, `.tool-versions`, `.forgejo/ci-image/**`, `.forgejo/workflows/linux-build.yml`, `scripts/package_linux.sh`, `scripts/flatpak*.py`, `scripts/linux_source_bundle.py`, `scripts/apt_source_download.py`, `packaging/linux/**`, `!**/*.md` | Automatic on push to main |
| [`linux-extra.yml`](../.forgejo/workflows/linux-extra.yml) | `workflow_dispatch` | On demand |
| [`linux-gate.yml`](../.forgejo/workflows/linux-gate.yml) | `workflow_dispatch` | On demand |
| [`linux-gate.yml`](../.forgejo/workflows/linux-gate.yml) | `schedule` · `11 2 * * *` | Automatic on the default branch, on schedule |
| [`linux-start-smoke.yml`](../.forgejo/workflows/linux-start-smoke.yml) | `workflow_dispatch` | On demand |
| [`linux-start-smoke.yml`](../.forgejo/workflows/linux-start-smoke.yml) | `push` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `linux/**`, `native/**`, `packaging/linux/**`, `Makefile`, `.forgejo/ci-image/**`, `.forgejo/workflows/linux-start-smoke.yml`, `scripts/prepare_linux_probe.sh`, `scripts/verify_linux_ci_image.sh`, `scripts/run_linux_window_probe.sh`, `scripts/linux_window_probe.py`, `scripts/linux_start_probe.sh`, `scripts/linux_startup_log.py`, `scripts/linux_wayland_log.py`, `scripts/run_release_linux_build.sh`, `scripts/wayland_probe_pointer.c`, `tool/check_toolchain.dart`, `tool/check_upstream_workarounds.dart`, `test/linux_session_workflow_test.dart`, `test/fixtures/linux_presentation_window.cc`, `test/linux_probes_test.py`, `test/release_linux_sessions_test.py`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic on push to main |
| [`linux-start-smoke.yml`](../.forgejo/workflows/linux-start-smoke.yml) | `pull_request` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `linux/**`, `native/**`, `packaging/linux/**`, `Makefile`, `.forgejo/ci-image/**`, `.forgejo/workflows/linux-start-smoke.yml`, `scripts/prepare_linux_probe.sh`, `scripts/verify_linux_ci_image.sh`, `scripts/run_linux_window_probe.sh`, `scripts/linux_window_probe.py`, `scripts/linux_start_probe.sh`, `scripts/linux_startup_log.py`, `scripts/linux_wayland_log.py`, `scripts/run_release_linux_build.sh`, `scripts/wayland_probe_pointer.c`, `tool/check_toolchain.dart`, `tool/check_upstream_workarounds.dart`, `test/linux_session_workflow_test.dart`, `test/fixtures/linux_presentation_window.cc`, `test/linux_probes_test.py`, `test/release_linux_sessions_test.py`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic before merge |
| [`linux-worker.yml`](../.forgejo/workflows/linux-worker.yml) | `push` · `branches` `codex/release-candidate-v*` | Automatic on matching push |
| [`macos-build.yml`](../.forgejo/workflows/macos-build.yml) | `workflow_dispatch` | On demand |
| [`macos-build.yml`](../.forgejo/workflows/macos-build.yml) | `push` · `branches` `main` · `paths` `pubspec.yaml`, `pubspec.lock`, `macos/**`, `third_party/**`, `.tool-versions`, `.forgejo/workflows/macos-build.yml`, `scripts/macos_window_probe.swift`, `scripts/audience_probe.py`, `scripts/macos_audience_probe.py`, `scripts/macos_audience_window.swift`, `lib/platform/beamer_link_io.dart`, `scripts/notarize_macos.sh`, `scripts/bundle_media_decoder.sh`, `scripts/build_media_decoder.sh`, `tool/check_macos_architectures.py`, `Makefile`, `!**/*.md` | Automatic on push to main |
| [`macos-gate.yml`](../.forgejo/workflows/macos-gate.yml) | `workflow_dispatch` | On demand |
| [`macos-gate.yml`](../.forgejo/workflows/macos-gate.yml) | `pull_request` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `macos/**`, `native/**`, `Makefile`, `dart_test.yaml`, `test/golden/**`, `test/flutter_test_config.dart`, `test/support/**`, `test/meetings/fakes/**`, `test/openkat_wizard_test_fakes.dart`, `test/slide_fixtures.dart`, `scripts/prune_stale_hook_cache.sh`, `.forgejo/workflows/macos-gate.yml`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic before merge |
| [`macos-gate.yml`](../.forgejo/workflows/macos-gate.yml) | `push` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `macos/**`, `native/**`, `Makefile`, `dart_test.yaml`, `test/golden/**`, `test/flutter_test_config.dart`, `test/support/**`, `test/meetings/fakes/**`, `test/openkat_wizard_test_fakes.dart`, `test/slide_fixtures.dart`, `scripts/prune_stale_hook_cache.sh`, `.forgejo/workflows/macos-gate.yml`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic on push to main |
| [`macos-signing-preflight.yml`](../.forgejo/workflows/macos-signing-preflight.yml) | `workflow_dispatch` | On demand |
| [`publish-apt.yml`](../.forgejo/workflows/publish-apt.yml) | `workflow_dispatch` | On demand |
| [`release-channel.yml`](../.forgejo/workflows/release-channel.yml) | `workflow_dispatch` | On demand |
| [`release.yml`](../.forgejo/workflows/release.yml) | `workflow_dispatch` | On demand |
| [`scans.yml`](../.forgejo/workflows/scans.yml) | `workflow_dispatch` | On demand |
| [`scans.yml`](../.forgejo/workflows/scans.yml) | `pull_request_target` · `branches` `main` | Automatic before merge |
| [`static-gate.yml`](../.forgejo/workflows/static-gate.yml) | `workflow_dispatch` | On demand |
| [`tap-mirror-check.yml`](../.forgejo/workflows/tap-mirror-check.yml) | `schedule` · `17 5 * * *` | Automatic on the default branch, on schedule |
| [`tap-mirror-check.yml`](../.forgejo/workflows/tap-mirror-check.yml) | `workflow_dispatch` | On demand |
| [`time-degrading-checks.yml`](../.forgejo/workflows/time-degrading-checks.yml) | `schedule` · `33 5 * * *` | Automatic on the default branch, on schedule |
| [`time-degrading-checks.yml`](../.forgejo/workflows/time-degrading-checks.yml) | `workflow_dispatch` | On demand |
| [`toolchain-rehearsal.yml`](../.forgejo/workflows/toolchain-rehearsal.yml) | `pull_request` · `paths` `.tool-versions`, `.forgejo/workflows/toolchain-rehearsal.yml` | Automatic before merge |
| [`web-gate.yml`](../.forgejo/workflows/web-gate.yml) | `workflow_dispatch` | On demand |
| [`web-gate.yml`](../.forgejo/workflows/web-gate.yml) | `push` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `web/**`, `Makefile`, `dart_test.yaml`, `native/whisper_wasm/**`, `sbom/**`, `scripts/prune_stale_hook_cache.sh`, `tool/web-wasm-check/**`, `tool/release_size_limits.json`, `tool/*web*.dart`, `tool/*sbom*.dart`, `tool/check_bundled_js.dart`, `tool/check_toolchain.dart`, `tool/check_upstream_workarounds.dart`, `tool/check_bundled_docs_fresh.dart`, `test/flutter_test_config.dart`, `test/web_gate_triggers_test.dart`, `.forgejo/ci-image/**`, `.forgejo/workflows/web-gate.yml`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic on push to main |
| [`web-gate.yml`](../.forgejo/workflows/web-gate.yml) | `pull_request` · `branches` `main` · `paths` `lib/**`, `packages/**`, `third_party/**`, `assets/**`, `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `web/**`, `Makefile`, `dart_test.yaml`, `native/whisper_wasm/**`, `sbom/**`, `scripts/prune_stale_hook_cache.sh`, `tool/web-wasm-check/**`, `tool/release_size_limits.json`, `tool/*web*.dart`, `tool/*sbom*.dart`, `tool/check_bundled_js.dart`, `tool/check_toolchain.dart`, `tool/check_upstream_workarounds.dart`, `tool/check_bundled_docs_fresh.dart`, `test/flutter_test_config.dart`, `test/web_gate_triggers_test.dart`, `.forgejo/ci-image/**`, `.forgejo/workflows/web-gate.yml`, `!**/*.md`, `assets/templates/**`, `assets/document_templates/**`, `assets/improvement/**` | Automatic before merge |
| [`website-downloads.yml`](../.forgejo/workflows/website-downloads.yml) | `workflow_dispatch` | On demand |

<!-- END PAWPRINT WORKFLOW TRIGGERS -->

### `.forgejo/workflows/ci.yml` — manual diagnostic gate
- **gate** — available through `workflow_dispatch` on the registered Mac
  runner; runs `make check-no-coverage` with the pinned toolchain. It no longer
  runs automatically on a release tag. The candidate gate in `release.yml`
  runs that check and `make test-golden` before a tag can be created.
- The Linux suite remains in `linux-gate.yml`, nightly and on demand. The
  release script checks its exact `main` commit before preparing a release.

**Diagnostics (#2969).** Dependency resolution, the gate and the Python source
checks run through `tool/ci_gate.py`. Each command keeps redacted stdout/stderr,
a configurable heartbeat (`--heartbeat-seconds`, default `30`) and an
atomically updated status JSON under
`build/ci-diagnostics/`. The status records child/wrapper exit codes, signals,
last output and quiet time; no environment dump is collected. Known credential
values from the environment and Authorization headers are masked before writing
logs or status. Normal failures retain their nonzero exit; there are no retries.
SIGTERM/SIGINT are forwarded to the command group and an unresponsive child is
killed after ten seconds. Release-script tests use verbose unittest output, so
the last started case is visible. The workflow uploads diagnostics with
`if: always()`.

A whole-host loss or SIGKILL cannot run cleanup or upload an artifact. In that
case a retained `running` status/heartbeat without terminal status is evidence
of an interrupted or incomplete run, not proof of a particular failing test.
Recover the files from the runner workspace and correlate task/server logs;
do not replace the original failure with a successful retry.

The original unexplained run [6383](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/6383)
(API 14003, job 30078, task 17037) failed on
`4f49137d851f3b94d36a3e16dd92a3b381eda59b`. Its 14,526-byte job log ends at
18:01:11.972 UTC on 16 November 2026; the server records failure at 18:16:13 UTC.
The available local main-runner log ends before that date, and the reserve log
has no correlated entry for task 17037. Nearby DNS errors do not establish its
cause. The separately retained [run 6384](https://pawprint.vigilis.online/LibreKAT/Ocideck/actions/runs/6384)
(API 14011, job 30093, task 17056) completed successfully on the **same commit**
at 21:38:05 UTC. These are two distinct observations; the first cause remains
explicitly unexplained. Local subprocess regressions exercise success, failure,
SIGTERM, forced termination, missing executables and secret redaction. They do
not simulate a physical runner or server outage.

### `.forgejo/workflows/scans.yml` — secret scan on PRs, full scan on demand

- **Pull requests to `main`.** Forgejo runs the workflow from the target branch
  on open, update and reopen. The runner fetches and verifies the event’s PR
  head, then feeds the incoming git history to gitleaks and TruffleHog using
  target-branch rules. The scan neither checks out nor executes PR code.
  Raw scanner output stays out of the public log. A finding fails the job.
- **On demand and locally.** Manual dispatch runs both `make check-secrets`
  (working tree and full history) and `make sast`. The maintainer records the
  full local result because `main` has no required status checks.
- **Exposed credential.** If a real credential reached a branch, PR, log or
  any other shared surface, treat it as exposed. Revoke and rotate it with
  its owner, check the issuer’s usage records, remove it from the change and
  rerun the scan. Report facts through the [private reporting route](../SECURITY.md#reporting-a-vulnerability)
  and keep the value out of tickets and logs. Removing it from a later commit
  leaves earlier copies in history.
- **What it used to cost, and why it is now prebaked.** The first runs (#778)
  measured about three minutes, against 19 seconds of actual scanning — nearly
  all of it *installing* the scanners into a bare image. The obvious lever, an
  `actions/cache` on the two binaries and the semgrep venv the way
  `linux-gate.yml` caches the toolchain, was **deliberately refused** for a reason
  specific to this job: a cache restore would replace a sha256-verified download
  *of a security scanner* with an artifact written by an earlier run.
  `linux-gate.yml` accepts that trade for the toolchain because `check-toolchain`
  re-checks the restored tree; there was no equivalent re-check for a restored
  scanner binary, so caching would quietly spend the very property #778 was after
  — that green means the same thing over time.
- **The prebaked scan image answers that objection instead of dodging it.** The
  scanners now come baked into
  `pawprint.vigilis.online/librekat/ocideck-scans:<pins>` (see the
  `ci-image-scans.yml` section), which removes the per-run install *and* the
  three network fetches. It is defensible only because it closes the exact gap the
  cache left open, on two points: (1) the sha256 verification is not gone but
  moved to **build time** (in `scans.Dockerfile`), and (2) the workflow regains
  the missing re-check — a first step, *"baked scanner versions == the pins"*,
  asserts fail-closed that the image carries what the pins say, the precise
  equivalent of `check-toolchain` for Flutter. A lagging or mistagged image falls
  over there, before anything is scanned, so green still means the same thing over
  time. The image tag *is* the three pins, so a bump cannot ride an old image
  silently; `ci-image-scans.yml` republishes on a pin change.
- **The network problem this also removes.** Three downloads on every pull request
  were three chances per run at a failure that had nothing to do with this
  repository, and on 2026-07-24 that happened twice in one afternoon: `curl: (22)
  … error: 504`, half a second after checkout, with `make check-secrets` and `make
  sast` green locally on the same commit. With the scanners baked in there is no
  per-run download to fail; a superseded run still cancels rather than reporting
  failure. Both matter for one reason: a red tick on a security gate that is not a
  finding teaches you to ignore the next one.
- **Why the manual route uses Linux.** The Mac has all three scanners installed
  already; the value of an on-demand rerun is precisely a different environment.
- **Two things here are load-bearing and easy to lose.** It checks out with
  `fetch-depth: 0`: `actions/checkout` clones one commit deep by default, and
  both history passes then look at almost nothing and report green. Measured
  rather than asserted — on a repository where a secret was committed and later
  deleted, the full clone exits 1 (gitleaks) and 183 (trufflehog) while the
  shallow clone of that same repository exits 0 twice. And the three scanner pins
  still live in the workflow's `env` block — no longer as download parameters (the
  download, sha256-verified against the published manifest, now happens once at
  image-build time in `scans.Dockerfile`) but as the *expected values* the
  fail-closed re-check asserts the baked binaries against. That `test -n "$SHA"` in
  the build-time verification earns its line, though not for the reason first given
  here (#800): the claim that `grep … | sha256sum -c -` passes *silently* on an
  empty match does not hold on GNU coreutils — measured on 9.5, and the image runs
  9.4 off the same codebase. An empty match ends in "no properly formatted checksum
  lines found" and exit 1. What the line buys is a readable failure: without it, a
  renamed release asset surfaces as a complaint about `sha256sum`'s *input*, and
  the reader debugs the verification instead of the asset name.
- **Counter-tested, because a scan job that sees nothing looks exactly like a
  clean repository.** With a randomly generated AWS-shaped key pair planted in
  the working tree, `make check-secrets` exits non-zero and names the leak; with
  the same pair only in history and the working tree clean, both history passes
  still fail.

### `.forgejo/workflows/static-gate.yml` — the static gate, on demand
- **static-gate** — runs on the prebaked CI image
  (`pawprint.vigilis.online/librekat/ocideck-ci:flutter-<pin>`, same as
  `linux-gate.yml`), so the OS, node, build-toolchain and the pinned,
  sha256-verified Flutter (+ precache) are baked in — no per-run install. Only the
  repo-coupled artifacts (`~/.pub-cache` and the dartcv OpenCV build) stay on
  `actions/cache`. Then `flutter pub get`, [`make check-static`](#make-check-static)
  (`$(STATIC_GATES)`) **and `make check-registrations`** — the handful of *fast*
  registration/invariant tests (#1123). The image tag *is* the pin, so a stale
  image fails `check-toolchain` (fail-closed) rather than drifting silently — see
  the `ci-image.yml` section.
- **Why `check-registrations` too (#1123).** `check-static` catches the *static*
  drift (file/class/method size, formatting, hardcoded text) but the
  registration gates — new lib file in `SOURCE_MAP`, new docs registered, SBOM
  fresh vs `pubspec`, new `l10n.d` string translated, (since #1208) the
  Windows installer still packaging what it claims to, and (since #2042) the
  OciServe routes matching the pinned OpenAPI spec — **are tests**, so they
  ran nowhere before the merge and that class (e.g. `source_map_coverage_test`)
  could still land red. These are plain tests (no widget render), seconds
  each, in the same job.
  The set is derived, not maintained (#3218): an invariant *test* marks itself
  with `@Tags(['registration'])` above `library;` — the same mechanism the
  suite uses for `golden` and `benchmark` — and `check-registrations` runs
  `flutter test test --tags registration`. There is no second list that can go
  stale. The direction a tag cannot see is guarded by
  `test/registration_tag_test.dart`: a `*_test.dart` *naming* itself
  `registration`/`invariant` without the tag fails it, so a forgotten marking
  does not become a silent gap again. The full suite and the
  coverage floors still stay in `make check`.
- **Why it remains.** It is a reproducible second environment for diagnosing a
  local/static discrepancy without copying commands out of the Makefile. Normal
  prevention is local `make check-full` on the PR head.
- **Why only the static subset.** The full suite and the coverage floors cost
  tens of minutes on this container — the very reason the gate moved to a tag
  (#796) — while the static gates are seconds each. The coverage floor and the
  per-file floor stay in `make check` on the committer's machine, before `main`;
  this workflow deliberately does not run them, and says so in its own header.
- **Why the Linux container, not the Mac.** A manual diagnostic is most useful
  in a second environment. `check-toolchain` runs
  unchanged inside `make check-static`, so the pinned official stable is enforced
  here too — a prebuilt Flutter image with channel `[user-branch]` would fail it,
  exactly as in `linux-gate.yml`.
- **A superseded run cancels** (`concurrency`, `cancel-in-progress`): the gate
  reads the whole tree at the newest commit, so a later run covers everything an
  aborted one would have seen.

### `.forgejo/workflows/web-gate.yml` — automatic browser acceptance (#3212)

- Runs on matching pull requests and pushes to `main`, and on manual dispatch.
  Inputs include `lib/`, `web/`, assets/packages, pubspec/lock, Flutter pin,
  Makefile, the browser harness and its workflow. The trigger inventory test
  prevents the gate silently becoming manual-only again.
- On same-repository PRs, main and manual runs the built bundle also exercises
  [OciServe Files](../tool/web-wasm-check/ociserve/README.md) in Chromium and
  WebKit. Both web release workflows use the same pinned fixture. Forks keep
  the standalone Chromium check without access to the private checkout.
- The job timeout is 90 minutes. The previous cap was 60 minutes. Issue #3738
  records that under shared-runner load the job ran about 57 minutes and then
  failed while copying artefacts through docker-in-docker.
  `test/web_gate_triggers_test.dart` keeps `timeout-minutes` from falling
  below 90.
- Builds and hardens the real release bundle with `make check-web`, then runs
  `make check-web-browser` using the exact Playwright/Chromium pin in
  `tool/web-wasm-check/package-lock.json`. Browser acceptance also belongs to
  `make check-full`, after the web build. Install its local prerequisites once:
  `npm ci --prefix tool/web-wasm-check`, then from that directory
  `npx playwright install chromium` (Linux CI uses `--with-deps`).
- Each compiler/renderer mode (auto WASM, JavaScript fallback, single-thread)
  opens a local Markdown file through the real chooser, loads a nested URL deck
  and its relative image, downloads Markdown and reopens those bytes beside the
  image, then changes the style logo through Design, saves the profile and
  verifies the embedded image bytes in real style downloads before and after
  reopening the menu. Flutter's accessibility entry point supplies selectors;
  normal pointer/file-chooser/download operations exercise the product.
- The public intake probe follows a real HTTP 303 into the compiled app, crosses
  the licence screen in a fresh profile, and repeats with the licence already
  accepted. It opens a fixture form at desktop and touch viewport sizes. The
  intake response is a synthetic HTTPS contract fixture. To run it with WebKit
  as well, install `webkit` with Playwright and use
  `node tool/web-wasm-check/intake_start.cjs build/web chromium,webkit`.
- The app is served only under `/ocideck/`; root-relative bootstrap/asset paths
  fail. The server uses the shipped CSP, isolation and MIME rules. Startup and
  the complete journey reject every `console.error`, uncaught page error and
  HTTP error. No error allowlist is used. The empty shipped optional config
  avoids two real startup 404s that the expanded probe exposed.
- Opening the shipped `index.html` with `file://` must explain HTTP hosting,
  produce no console errors and never start Flutter. A real-browser countertest
  removes the protocol guard from a temporary copy of the bundle: CORS/module
  console errors must then make the same check fail (#2661). A separate live
  browser test verifies that a standalone `console.error` fails even without a
  thrown exception or crashed page.
- CI retains screenshots and logs in `build/web-browser/` on success and failure.
  The browser uses fresh contexts and synthetic decks/logos; it never reads a
  user's project. Compiler, renderer, worker and zero-third-party-startup-request checks
  retain their startup scope. Later journey requests are recorded separately;
  the existing dynamic-font fallback exception in SECURITY_DESIGN still applies.

### `.forgejo/workflows/linux-extra.yml` — on demand

Choose `source` to check the release channels and Python code, or `flutter`
for the unit and widget suite. The `extra` route uses the MacBook's Linux
VM or the standby runner on Pawprint. A separate job on Pawprint watches the
same run and can repeat an interrupted check on the original commit. Inspect
both job results, as the first failure remains visible. Choose `pawprint`
to compare with the regular Docker runner. These diagnostics are independent
of the required release gates. See [runner operations](RELEASE_OPERATIONS.md).

### `.forgejo/workflows/linux-worker.yml` — release candidate push

The MacBook VM runs a deterministic portion of the Linux test files.
Both required Linux suite jobs remain on Pawprint. Each server job runs
its share of the extra work if the worker has no verified result on the
same source. The worker runs independently so a sleeping laptop cannot
block the required jobs. See [runner operations](RELEASE_OPERATIONS.md).

### `.forgejo/workflows/linux-gate.yml` — nightly `schedule` **and on demand** (`workflow_dispatch`)
- **gate-linux** — the gate that `ci.yml` used to be, now on the prebaked CI
  image (`pawprint.vigilis.online/librekat/ocideck-ci:flutter-<pin>`, same as
  `static-gate.yml`): the OS, node, build-toolchain and the **official**,
  sha256-verified pinned Flutter (+ precache) are baked in, so there is no per-run
  install. `~/.pub-cache` and the dartcv OpenCV build stay on `actions/cache`. Then
  `flutter pub get` and `make check-no-coverage`. Provenance is unchanged — the
  sha256 check moved to image-build time — and `check-toolchain` still runs on the
  baked Flutter, so a *prebuilt third-party* image (the cirruslabs one shipped
  channel `[user-branch]`) still falls over on it; our own image carries only the
  pinned stable release. The tag *is* the pin, so a stale image fails fail-closed.
- **When it runs:** nightly, when deliberately dispatched, and automatically by
  `release_auto.sh` when the current `main` tip has no run yet. Dispatch it
  yourself when a change touches paths, subprocesses or `git` invocations.
- **Why it runs at all:** `static-gate.yml` is available for static diagnosis and
  **not** the test suite, so a registration gate that is *a test*
  (`source_map_coverage_test`, the docs-registration, SBOM and l10n invariants)
  could land red on `main` — and between releases nothing else runs the full
  suite. One scheduled run on the tip keeps `main` from sitting **silently**
  red. It is a **detection** net, not prevention: no merge is blocked. The
  coverage floor still stays out (`check-no-coverage`); it belongs on the
  committer's machine (see above).
- **Why nightly and not per merge, measured 2026-09-03.** This trigger has moved
  twice and both times for the same reason: this gate is the most expensive
  tenant of the slowest runner. #1123 also ran it per PR — the suite twice per
  change, the PR run being the expensive one — and that was reverted. What
  remained was `push: [main]`, one full run per merge, and the numbers do not
  carry it. At 7.6 merges a day against a median of 51 minutes it cost about
  **6.5 hours of runner time a day** on a capacity-1 runner. What it returned
  over 24 days: **zero** product regressions; **one** genuinely red `main` (a
  test left stale by #1777, which also failed on macOS and Windows, so a local
  `make check` caught it just as well); and **twelve** alarms about tests that
  guessed at time instead of waiting for a condition. That last class was real
  and only visible because this machine is slow — but #1911 put a ratchet on
  `Future.delayed` in `test/` over it, so it is now stopped at the source.
- **What the change costs, hardop.** Attribution. A red night points at the
  commits of that night instead of at one merge. That is cheap to recover — the
  failing test names itself and there are only a handful of commits — and it
  buys back the queue: this gate shares one host with the capacity-4 lane, so
  an actively dispatched diagnostic run can still wait behind it,
  and with `block_on_outdated_branch` on, a green PR base ages faster the longer
  that queue is.
- **Concurrency.** Scoped by event, so a manual dispatch and the nightly run
  never cancel each other. `cancel-in-progress: false` (#1890) stays: an aborted
  run reports as "failure / Has been cancelled" rather than "skipped", and those
  hide real failures. Since the trigger moved off `push`, runs no longer stack
  in the first place.
- **How long the run itself takes, measured 2026-09-03** against `action_run` on
  the forge, over the 61 runs of the ten days before the trigger moved: a median
  of **51 minutes**, **66** at the 90th percentile. That is roughly double what
  it was — over the ten days before those, the median was 29 minutes — and it
  stepped up around 2026-08-23 without this workflow changing. CI run volume *fell* over
  the same period, so host contention does not explain it; the cause is in the
  tree and has not been traced to a commit. **This claim decays while the tree
  stands still**: the suite grows, the runner does not, and no gate measures the
  duration itself. `make check-dated-claims` guards that the claim carries a
  date and that this paragraph has not been rewritten out from under the
  register — it cannot tell you the number is still true. Re-measure rather than
  trust it.

### `.forgejo/workflows/ci-image.yml` — the prebaked Linux CI image (`workflow_dispatch` + on pin/Dockerfile change)

The three Linux workflows above each run in a bare `ubuntu:24.04` and rebuild
the same environment every run: install the apt build-tools, fetch and unpack
the official Flutter, precache the Linux desktop artifacts. That is identical
work with an identical result — so it is baked once instead of repeated. This
workflow builds `.forgejo/ci-image/Dockerfile` and pushes it to the project's
own Forgejo registry as
`pawprint.vigilis.online/librekat/ocideck-ci:flutter-<pin>`.

- **What the image carries:** the *slow-changing* toolchain — the OS, the fixed
  apt `.deb` list, the pinned Flutter (official stable, sha256-verified **at
  build time** against the release manifest), and `flutter precache --linux`.
  What it deliberately does **not** carry: the repo-coupled artifacts (pub
  packages, the dartcv OpenCV build), which move with `pubspec.lock` and stay on
  `actions/cache` in the gate workflows — a toolchain image must not need a
  rebuild on every dependency change.
- **Provenance is unchanged.** The sha256 verification the gates did at download
  time moved into the image build; `check-toolchain` still runs *in the gate* on
  the baked Flutter and still demands channel `stable`, official origin and
  equality with the pin. An image carrying anything else falls over on the same
  gate that once rejected the cirruslabs image.
- **Pin coupling.** The Flutter version is a build-arg read from `.tool-versions`,
  and the image tag *is* that version (`flutter-<pin>`). A pin bump publishes a
  new tag; the workflow fires automatically on a change to the Dockerfile or
  `.tool-versions`, so the image cannot silently lag the pin. The gate workflows
  reference that same tag (see the follow-up that switches them over).
- **Trust boundary.** Same as the runner and the existing `actions/cache`: our
  own job builds the image on our own runner and pushes it to our own registry —
  no new party.
- **One-time setup** (either route): for the workflow, a repo secret
  `CI_IMAGE_TOKEN` (a Forgejo token with `write:package`) **and** a repo variable
  `CI_IMAGE_USER` (the token owner's login — the workflow logs in as that user,
  not as whoever triggered the run); **or** `make ci-image-publish` from a machine
  with docker/colima (it uses your own `docker login` and cross-builds
  `linux/amd64`, since the runner is amd64). Then set the published package to
  **public** so the gate workflows can pull it without credentials (fase 2 may
  instead configure pull-credentials on the runner — see below). Until the image
  exists and the gates are switched over (a separate PR), the gates keep
  installing the toolchain per run as before — introducing the image cannot break
  CI on its own.
- **Reaching the daemon from inside the job.** These publish jobs run *inside*
  the dind sidecar, on a per-run `WORKFLOW-<hash>` network whose gateway **is** the
  dind daemon (it listens on all interfaces). That address differs per run, so it
  cannot be written down in advance — and `DOCKER_HOST` is not a usable channel
  either: the runner config injects
  `runner.envs.DOCKER_HOST=tcp://docker-in-docker:2375`, and that injection
  **overrides** a job-level `env:`. The alias itself only exists on the *outer*
  compose network, so every docker call died on
  `lookup docker-in-docker … no such host`. That is why this workflow had never
  once gone green and both images have always been published by hand — a gap that
  only surfaced when a release stalled on it. The job now reads its own default
  gateway (`ip route`) into a step output and passes it as `-H` on every docker
  call: a CLI flag beats the environment, whatever the runner injects.
  `test/ci_image_docker_host_test.dart` keeps a bare `docker` call from creeping
  back in.
- **Two conditions the follow-up (fase 2) must honour** (raised by the
  kernwaardenbewaker on #1141): (1) **continuity** — a `container: image:` pointing
  at the registry is a hard dependency; a registry outage or an accidentally
  *private* package would stop the gate job from starting, where fase 1 needs no
  registry. Fase 2 must degrade to per-run install (or configure runner
  pull-credentials so *private* still works), not to a blocked CI. (2)
  **single-source pin↔tag** — an `image:` field cannot interpolate the pin at
  runtime, so the tag is hardcoded in the gate workflow; a pin bump must update
  `.tool-versions` **and** the gate tag in the same commit, and the ordering must
  ensure `ci-image` has published the new tag before a gate tries to pull it, so a
  bump cannot race `main` red.

### `.forgejo/workflows/ci-image-scans.yml` — the prebaked scan image (`workflow_dispatch` + on pin/Dockerfile change)

The sibling of `ci-image.yml`, for the *scanner* image rather than the Flutter
toolchain. `scans.yml` ran on a bare `ubuntu:24.04` and rebuilt its environment
every pull request — apt tools plus three scanners fetched from the net. This
workflow bakes those into
`pawprint.vigilis.online/librekat/ocideck-scans:<pins>` and pushes it to the
project's own Forgejo registry from `.forgejo/ci-image/scans.Dockerfile`.

- **Why a second image and workflow, not a job added to `ci-image.yml`.** `on.push.paths`
  is per workflow, not per job. One workflow carrying both images would rebuild the
  scanner image on every Flutter bump and the toolchain image on every scanner bump.
  Two files keep each trigger sharp: an image rebuilds only when *that* image changes.
- **What the image carries:** the three scanners — gitleaks and trufflehog
  (release tarballs, sha256-verified **at build time** against their published
  manifests) and semgrep (a pinned pip venv). No repo-coupled artifacts, so a
  dependency change never rebuilds it.
- **Why baking is defensible here where an `actions/cache` was refused.** See the
  `scans.yml` section: the cache objection was that it removed the sha256
  verification with no re-check. Baking keeps the verification (moved to build
  time) *and* adds the re-check `scans.yml` runs in the gate — *"baked scanner
  versions == the pins"*, fail-closed, the equivalent of `check-toolchain`.
- **Pin coupling, single-source.** The three versions are read at build time from
  `.github/pinned-ci-versions.json` — the one manifest `check-pins` monitors for
  staleness and `pinned_versions_manifest_test` keeps equal to the `env` block in
  `scans.yml`. They are **not** written into this workflow as `*_VERSION:` lines
  (that would be an unmonitored second copy); it reads them with `jq`. The image
  tag *is* the three pins (`gl<gitleaks>-th<trufflehog>-sg<semgrep>`), so a bump
  publishes a new tag, and the workflow fires automatically on a change to the
  Dockerfile or the manifest — the image cannot silently lag the pins.
- **Trust boundary and one-time setup** are identical to `ci-image.yml`: our own
  job builds on our own runner and pushes to our own registry; it needs the same
  `CI_IMAGE_TOKEN` secret and `CI_IMAGE_USER` variable, or the manual route
  `make ci-image-scans-publish` from a machine with docker/colima. Set the
  published package to **public** so `scans.yml` can pull it without credentials.
  The publish guard fails red on the canonical repo (and on any manual
  dispatch) when the token is absent — green must mean the image exists
  (#2301); only an explicit fork context may skip green. The workflow also
  verifies the pushed tag back from the registry (`manifest inspect`) as a
  postcondition.
- **Publish the image once by hand when you introduce or re-point it — Forgejo
  will not do it for you (#1168).** A newly added `push`-triggered workflow does
  **not** run on the commit that introduces it, so merging the PR that adds this
  image (or bumps the pin so the tag changes) does not build the image. Until you
  **dispatch `ci-image-scans.yml` manually** (or run `make ci-image-scans-publish`),
  the tag `scans.yml` references does not exist, and a manual scan dispatch
  fails in seconds with `docker pull … not found`. This is exactly how
  #1150 left the scan gate red for a day — branches predating it still ran the old
  per-run install and passed, which disguised a hard breakage as a ~50% flake
  (#1168). After the first publish, pin bumps *do* rebuild automatically, because
  the `push` trigger covers `.github/pinned-ci-versions.json`. The same one-time
  dispatch applies to `ci-image.yml`.

### `.forgejo/workflows/linux-build.yml` — on demand, **and after a merge that can break the native build**
- **build-linux** — the same digest-pinned CI image as the release builder,
  with the official SDK verified when the image is built. `make check-toolchain`
  checks the running SDK before package installation or dependency resolution;
  a stale image fails against `.tool-versions`. Only the additional desktop and
  packaging libraries are installed per run; the compiler, Node, GTK and Flutter
  are already present. Pub resolution enforces the lockfile and the native
  OpenCV cache is shared with the release builder. The existing
  `bash scripts/run_release_linux_build.sh make build-linux` path limits the actual
  Ninja invocation to two jobs, builds Whisper, verifies the SBOM and checks
  `check_bundled_docs_fresh.dart build/linux` using direct Dart execution (the
  same freshness gate
  `check-web` runs — a persistent runner's incremental build must not ship docs
  older than `docs/`), and uploads the bundle as the `ocideck-linux-x64` run
  artifact. SBOM and documentation checks do not start native hooks; package
  building and all four clean-distribution consumer probes remain required.
  The build keeps `timeout-minutes: 240`; #3100 removes repeated toolchain setup
  rather than extending that limit. This is a build, not a gate: it proves the
  Linux target compiles and
  packages, nothing more. #790 took it off every push to `main` — 17.5 minutes
  of runner time per merge. Historically, the mirror release built all three
  platforms only after a `v*` tag. That argument held for the *packaging* and
  not for the *building*: no gate builds a desktop app, so a native break first
  surfaced at tag time, which is exactly how `v0.4.9` ended up with no release
  (see [`make check-linux-deps`](#make-check-linux-deps)). It therefore runs
  again after a merge to `main`, but only when `pubspec.yaml`, `pubspec.lock`,
  `.tool-versions`, `linux/`, `third_party/` or the CI image changed — the
  inputs that can break a native build. Ordinary Dart work does not trigger it.
  Start it by hand when you want a bundle without cutting a tag.

### `.forgejo/workflows/macos-build.yml` — on demand, **and after a merge that can break the native build**
- **build-macos** — runs on a registered **Mac** runner (`runs-on: macos`,
  host mode), not on the server: Apple licenses macOS for Apple hardware only,
  so there is no macOS job the Linux server could legitimately run. The job
  uses the Mac's own pinned toolchain (the one `check-toolchain` already
  guards), builds `flutter build macos --release`, then runs
  `check_bundled_docs_fresh.dart build/macos` (the persistent Mac runner is
  exactly where an incremental build could carry stale docs), and uploads the
  `.app` (zipped with `ditto`, which preserves what a plain zip destroys) as the
  `ocideck-macos` run artifact. Like the Linux build it also runs after a merge
  to `main` that touched `pubspec.yaml`, `pubspec.lock`, `.tool-versions`,
  `macos/` or `third_party/` — the same reasoning, the same failure it prevents.
  When no Mac runner is online the run waits.
- With the `desktop_window` input, the interactive job also starts the hidden
  audience process, checks placement, sends slide updates and closes it.
  To check the actual slide colours on an unlocked desktop, run
  `python3 scripts/macos_audience_probe.py <path-to-OciDeck.app>`.

### `.forgejo/workflows/toolchain-rehearsal.yml` — on a pull request that changes `.tool-versions`
- **rehearsal** — dispatches the mirror's full `ci.yml` against *this branch*
  and waits for it, so a Flutter bump is rehearsed on all three platforms
  **before** the merge instead of discovered at tag time. The forge's own gates
  run `flutter test` on Linux and macOS; they build nothing and they never see
  Windows. A toolchain bump is the one change that can break the build on all
  three at once — a different compiler, a different engine, different generated
  build files — so it is the one change worth an hour of mirror CI up front.
- It uses the same `GH_DISPATCH_TOKEN` the release chain uses to start the
  Windows build. A pull request from a fork has no secrets: the job then warns
  and exits 0 rather than turning red for something the contributor cannot fix.
- **Advisory.** This run shows as its own status. The main-branch rule has no required status checks.

### `.github/workflows/windows-native-check.yml` — after a merge that can break the native build
- **build** — `flutter build windows --release` on the mirror, with the pinned
  toolchain, when `pubspec.yaml`, `pubspec.lock`, `.tool-versions`, `windows/`
  or `third_party/` changed. Windows is the platform with no machine on this
  forge, so without this the first Windows build of a change was the release
  chain — and Windows has the same history as Linux here (an MSVC clash with
  dartcv4's prebuilt OpenCV once forced a `windows-2022` pin, #870).
- The audience probe checks that the Windows presenter retains focus while
  the audience window opens, covers the requested monitor and reopens.
  CI skips pixel sampling. On an unlocked desktop with two monitors, run
  `python scripts/windows_audience_probe.py build/windows/x64/runner/Release/ocideck.exe`
  and check for `distinct target=True` and `pixels=verified`.
- The job discards the test build. The candidate bundle is built by
  `release.yml` before tagging.

The three path filters are themselves guarded by
`test/native_build_triggers_test.dart`: a build that no longer fires guards
nothing, and that must not be able to happen quietly. `.tool-versions` is on
every list because a *bare* pin bump touches neither pubspec file.

### `.github/workflows/windows-test-check.yml` — the test suite on Windows, weekly
- **test** — `flutter test --test-randomize-ordering-seed random
  --exclude-tags golden` on `windows-2022`, once a week over `main` (Monday
  06:47 UTC) plus `workflow_dispatch`. It is the Windows twin of the Forgejo
  [`linux-gate.yml`](#forgejoworkflowslinux-gateyml--nightly-schedule-and-on-demand-workflow_dispatch)
  nightly. The weekly run detects problems early; before a release tag, the
  release script dispatches this same suite on the exact merge commit and
  requires a green result. The job limit includes room for cold-start and
  post-job cleanup.
- **Why it exists.** For years the suite saw Windows only on a `v*` tag (the
  `ci.yml` matrix below), while the local gate and both Forgejo gates run on
  macOS or Linux. Three release tags in a row (v0.6.3–v0.6.5) went red on
  tests that compare a code-built path against a `'${dir.path}/file'` literal
  — green everywhere `/` is the separator, broken where `p.join` emits `\`.
  The same class cost v0.6.8 the Linux gate (`mktemp -t` without X's).
  `make check-conventions` now refuses both shapes at the source, and this
  run is the early alarm for whatever slips past a ratchet.
- **Why weekly rather than per merge.** A full suite run per merge was already
  refused once (#1123, see `linux-gate.yml`): ~6.5 h/day on a capacity-1
  runner for zero found regressions. On hosted minutes the cost is only time,
  but a red run per merge would still just fill the last committer's mailbox —
  a break found within a week is still found long before the next tag.
- The `windows-2022` pin follows the same MSVC/dartcv4 reason as the
  `ci.yml` matrix and `release.yml` (#788), and its `flutter-version` literal
  is asserted against `.tool-versions` by `check_toolchain`, like every
  workflow that names one.

### `.forgejo/workflows/release.yml` — candidate first, publication second
The release script dispatches `mode=candidate` on `main` with the future version
and exact merge commit. The Mac gate checks the canonical version, runs
`make check-no-coverage` and `make test-golden`, then the workflow builds and
checks web, Linux, Debian 13, macOS and Windows artifacts and runs consumer
tests. It stores the 13 release assets, `SHA256SUMS` and a manifest as one
candidate archive. A failed build or check leaves the version untagged.

The script downloads and verifies that archive before creating an annotated
tag containing `Candidate-Run: <run id>`. The tag-triggered run validates the
annotation, version and commit, then publishes the archived bytes as a draft
Forgejo release. It does not rebuild the platforms. The local script signs
`SHA256SUMS`, makes the release public and updates the web demo, download page
and Homebrew tap. If publication stops after tagging, `--resume vX.Y.Z` retries
with the same tag and candidate; a pushed tag must never be moved.

### `.github/workflows/release.yml` — Windows candidate on the mirror
The Forgejo candidate dispatches the Windows build on the exact `main` commit.
GitHub stores its zip, installer and cohort as an Actions artifact for the
forge to fetch and verify before tagging. A subsequent tag push validates the
version and does not rebuild or publish a separate GitHub release asset.

**Installed Windows open probe (added 2026-11-11).** The installer smoke step
also runs `scripts/windows_open_probe.ps1` against the installed `ocideck.exe`,
before uninstalling and producing the cohort attestation. It uses Windows UI
Automation to invoke Ctrl+O, the in-app Browse action and the native file dialog;
it cancels once, then opens both a Markdown presentation and an OciDeck package.
Each contains 48 slides, a portable style, CRLF and a UTF-8 BOM; input paths
include spaces and an accent. A fresh title must appear in the editor, and
source hashes must remain unchanged. A running process or first frame alone
does not pass this probe.

The worker has a four-minute outer process deadline, so a stalled UI Automation
provider cannot occupy the release job indefinitely. Missing native controls,
missing editor evidence or a timeout fail the candidate; there is no skip or
`continue-on-error`. Screenshots, UI Automation trees, generated fixtures and
result/error JSON are uploaded as `windows-open-probe`, also on failure.
This runs on a disposable interactive Windows runner with English or Dutch UI.
It does not simulate OneDrive faults or prove every filesystem error case.
Local checks of fixture generation and release wiring use
`python3 -m unittest discover -s test -p 'release_windows_open_probe_test.py'`;
they do not substitute for the Windows execution and its evidence artifact.

### `.github/workflows/ci.yml` — manual diagnostics on the mirror
- **Trigger:** `workflow_dispatch` only. The full mirror pipeline can be
  started on a branch for diagnosis without consuming a release tag. The
  release candidate's own Mac, Linux and Windows checks gate publication.
- **Gate (Linux)** — `runs-on: ubuntu-latest`: `flutter pub get
  --enforce-lockfile`, then `make format-check`, `make analyze`,
  `make check-conventions`, `make check-audience-boundary`,
  `make check-method-length`, `make check-dead-code`,
  [`make check-secrets`](#make-check-secrets), [`make sast`](#make-sast),
  `make coverage` (with the line-coverage floor), `make licenses`,
  `make sbom-verify`, and `make deps-check`. Uploads the coverage report.
- **The three scanners are pinned, and the checkout is deep** (#800). Until
  2026-07-24 this job installed gitleaks and trufflehog by piping an install
  script fetched from a *branch tip* into `sh`, and semgrep with no version at
  all — unverified code from a moving pointer, setting up tools that silently
  redefined what green meant. They now come from a pinned release, sha256-checked
  against the published manifest, in the same shape the Flutter tarball already
  used in [`linux-gate.yml`](#forgejoworkflowslinux-gateyml--nightly-schedule-and-on-demand-workflow_dispatch)
  — `test -n "$SHA"` included, so a renamed release asset fails loudly instead of
  turning the check into a complaint about `sha256sum`'s input. The checkout also
  gained `fetch-depth: 0`: two of the four passes in `make check-secrets` read
  *history*, and a one-commit clone lets them report green on almost nothing.
  Both were already right in
  [`scans.yml`](#forgejoworkflowsscansyml--secret-scan-on-prs-full-scan-on-demand)
  (#799); only this mirror definition lagged.
- **Test matrix (macOS + Windows)** — runs `flutter test
  --test-randomize-ordering-seed random` on the other two desktop OSes to catch
  platform-specific (path, `Platform.isX`) regressions the Linux gate would miss.
  `make` is not reliably present on the Windows runner, so this job calls Flutter
  directly.
- **Web hardening (Linux)** — `make check-web`: builds the web bundle and asserts
  its hardening invariants, that the release artefacts travel with it and
  `SHA256SUMS` still matches, and that the bundled documentation in the build is
  byte-for-byte fresh against `docs/`.
- **Docs links (Linux)** — `lychee --offline` validates internal Markdown links
  across the repo (external URLs are skipped so it can't flake).
- **Supply-chain (Linux, advisory)** — the [`trivy-action`](https://github.com/aquasecurity/trivy-action)
  runs the same `make trivy` scan (Dart-dep CVEs + committed secrets) with
  `exit-code: 0`, so it surfaces findings without blocking merges.

CI does **not** build native binaries here; it validates formatting, analysis,
tests, and the web bundle's hardening, which are platform-independent.

See [`BUILD.md`](BUILD.md) for the matching local `make build-*` targets, and
[Cutting a release](BUILD.md#cutting-a-release) for the whole tag sequence.

---

## Version pin

The local gate and GitHub workflows pin **Flutter 3.50.4 (stable)**, recorded in
`.tool-versions` (asdf) and `.github/workflows/*.yml`. The pin matters mainly for
**`dart format`**: its
line-wrapping output changes between releases, so an unpinned local toolchain — or
a separately installed standalone Dart used instead of the Flutter-bundled one —
can disagree with CI on formatting. Keep your local Flutter on the pinned version
and use its bundled `dart` (or bump the pin in `.tool-versions` + the GitHub
workflows and reformat the tree in one mechanical commit).

### Toolchains of record

A green gate is a statement about the toolchain that produced it. If that
toolchain is not written down, "make check passes" is not reproducible — which
is what [#598](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues/598)
reported and what `COMPLIANCE.md` QA.04 promises. So every toolchain the gate
actually runs on is listed here, deviations included.

| Where | `flutter --version` | Against the pin |
| --- | --- | --- |
| Maintainer machine (macOS arm64) | `3.50.4 • stable • https://github.com/flutter/flutter.git` | matches |
| CI (GitHub Actions, all jobs) | `3.50.4 • stable • https://github.com/flutter/flutter.git` | matches |

The maintainer machine runs the complete local checks. Pawprint and the
Windows mirror run the subsets listed under [Continuous integration](#continuous-integration).

**Resolved 2026-07-23 (#598).** Until that day it reported
`3.44.2 • [user-branch] • unknown source`, with binaries under
`/opt/homebrew/Caskroom/flutter/3.29.0/` — a third version number again — while
`.tool-versions`, README, `BUILD.md` and both workflows all named a pinned
release. Every green gate this project rested on was produced by a build from an
unofficial channel that nobody else could reproduce.

It now runs the official stable SDK, installed from the release archive
published by `storage.googleapis.com/flutter_infra_release` and verified against
the SHA-256 in that channel's own release index before unpacking. The Homebrew
cask that used to shadow it is still installed but no longer first on `PATH`:
the line in `~/.zshrc` that adds `~/flutter/bin` now sits last, because a `PATH`
entry added *before* Homebrew's is not a `PATH` entry that wins. That ordering
was the whole reason two Flutters could disagree unnoticed.

**The pin follows the latest stable, not the other way round.** LibreKAT
publishes security tooling, so the toolchain tracks the current stable release
rather than whichever version was pinned first. When a newer stable appears the
pin moves up — `.tool-versions`, `README.md`, `BUILD.md`, `CONTRIBUTING.md` and
both workflows — and the gate is re-run, because `dart format` reflows between
releases and that reflow is the pin's only real symptom.

**`make check-toolchain` keeps this honest.** It fails when the running
toolchain is not in the table above, so the table cannot quietly fall out of
step with reality again — which is exactly what happened twice before it
existed. It deliberately does **not** demand equality with the pin: that would
make the only development machine unable to run the gate at all, and a gate that
blocks everything gets switched off rather than fixed. A deviation is printed
loudly on every run instead.

### Full-gate shell checker

`make check-full` checks ShellCheck **0.11.0** before the expensive test suite.
Use the same version locally and on the validation worker; distribution packages
may still provide 0.9.0 and produce different findings. The official Linux x64
0.11.0 archive SHA-256 is
`8c3be12b05d5c177a04c29e3c78ce89ac86f1595681cab149b65b97c4e227198`.
Verify this digest before installing the archive; a version mismatch is an
environment failure, not a reason to suppress findings.

### Isolated scaling measurements (#2967)

`make test` and `make coverage` run functional tests in parallel, then invoke
`make test-benchmarks` as a separate required step. It selects every test
tagged `benchmark` under `test/` and runs them serially without coverage. The 300-page content-preservation test remains in the parallel
instrumented suite. The GitHub Windows and platform-matrix test commands use the
same separation. A benchmark failure still fails the gate; this is not a retry
or an optional check. Invoke `make test-benchmarks` on its own for diagnosis.
