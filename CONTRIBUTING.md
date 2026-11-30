# Contributing to OciDeck

> **Status:** procedure, current — the practical half of contributing · **Status last reviewed:** 2026-11-08 · **Published by:** Stichting LibreKAT

Thanks for your interest in improving OciDeck! This document explains how to set
up the project, the quality bar, and how to propose changes.

> **There are two contributing documents, and this is the practical one.** This
> file covers the commands: the quality gate, the individual `make` targets, the
> localisation tooling, and what to run before a push. Its companion,
> [`docs/CONTRIBUTING_GUIDELINES.md`](docs/CONTRIBUTING_GUIDELINES.md), covers
> the process around them — issue reporting, review, branch naming, the (absent)
> release process, and the Code of Conduct — and is shipped inside the app as a
> readable document, which this file is not. Neither replaces the other.
> *(Noted 2026-07-22: the two had grown apart without either mentioning that the
> other existed.)*

By contributing you agree that your contributions are licensed under the project
licence, the **European Union Public Licence v. 1.2 (EUPL-1.2)** — see
[`LICENSE.md`](LICENSE.md).

**Sign off every commit.** This project uses the
[Developer Certificate of Origin](dco.txt): a short, standard statement that you
wrote the change, or have the right to submit it, under the project licence. You
certify it per commit by adding a `Signed-off-by` line, which `git` writes for
you:

```bash
git commit -s
```

The line must carry your real name and an email you can be reached at
(`Signed-off-by: Jane Doe <jane@example.org>`). That is the whole ceremony —
no separate agreement to sign, no account, no CLA. Missing the sign-off is the
one thing that will hold a pull request even when the code is fine; `git commit
--amend -s` or `git rebase --signoff` fixes a branch after the fact.

To sign off your own commits automatically, set the exact name and email you
use as both author and committer. If you use `core.hooksPath` or already have a
`prepare-commit-msg` hook, keep that setup and have it call
`scripts/dco-prepare-commit-msg.sh` with the original arguments. With the default
hooks directory and no existing hook, install it with these commands:

```bash
hooks_dir="$(git rev-parse --path-format=absolute --git-common-dir)/hooks"
mkdir -p "$hooks_dir"
install -m 755 scripts/dco-prepare-commit-msg.sh "$hooks_dir/prepare-commit-msg"
git config --local ocideck.dcoSigner 'Jane Doe <jane@example.org>'
```

The configured identity is local to this repository and shared by its linked
worktrees. The hook preserves existing trailers and skips commits whose author
or committer differs from that identity. After changing your Git name or email,
explicitly update `ocideck.dcoSigner` as well.

*(Adopted 2026-07-23, #594. A sentence in a document was the weakest contributor
agreement the open-source world recognises and left no per-commit record; the
DCO is the lightest thing that fixes both, and it is what `AUTHORS.md` now
relies on when it says contributors keep copyright in their own work.)*

On Apple Silicon use the pinned **native ARM64 Flutter SDK**, ahead of other
SDKs in `PATH`. A matching version number alone does not establish matching
architecture: an x64 SDK under Rosetta can hang subprocess-based checks. Inspect
`bin/cache/dart-sdk/bin/dart` with `file` and rerun with the native SDK if needed.
*(Documented 2026-11-08.)*

## Prerequisites

- **Flutter 3.50.0** (stable), from the official channel, using the `dart`
  bundled with it. `.tool-versions` pins it, `make check-toolchain` enforces it,
  and the rule is deliberately strict: the exact version, channel `stable`, and
  the SDK's repository must be `https://github.com/flutter/flutter.git`.

  **One Flutter per machine, not one per project.** Install it in `~/flutter`
  from the archive published by `storage.googleapis.com/flutter_infra_release`,
  and verify the SHA-256 against that channel's own `releases_*.json` before
  unpacking. Do not use the Homebrew cask: it reports a different version number
  in `--version` than in its own install path, and if it sits earlier on `PATH`
  it silently shadows the SDK you meant to use. That is not hypothetical — it is
  what #598 turned out to be.

  **The pin follows the latest stable, not the other way round.** When a newer
  stable is released, the SDK is upgraded and then every pin moves with it:
  `.tool-versions`, `README.md`, [`docs/BUILD.md`](docs/BUILD.md), this file,
  and both workflow files. Then the gate is re-run, because `dart format`
  reflows whitespace between releases — that reflow is the pin's one real
  symptom, and it shows up as `make format-check` failing on files you never
  touched.

  Every bump also reviews `tool/upstream_workarounds.json`. For each active
  workaround, check the linked upstream issues, confirm whether the fix is in
  the new stable SDK, run the recorded reproduction without the workaround,
  and record the decision, review date and `reviewed_flutter`. Remove obsolete
  workarounds and their pins together. `make check-toolchain` rejects an older
  review version and reports closed upstream issues; closure alone is not proof
  that a stable release contains the fix.

  *Tightened 2026-07-23 (#598). Between 22 and 23 July this read "3.44.x", on
  the reasoning that demanding an exact version was stricter than the
  maintainer's own machine met. That was solving the wrong problem: the answer
  to a maintainer machine on an unreproducible build is to fix the machine, not
  to relax the rule for everyone else. The machine now runs the pinned official
  stable, so the rule can be what it should have been.*
- A desktop target enabled: **macOS**, **Windows**, or **Linux**.
- `make` (the `Makefile` is the entry point for all quality checks).

See [`docs/BUILD.md`](docs/BUILD.md) for platform-specific build notes (including
the vendored plugin forks).

## Setup

```sh
make setup            # flutter pub get
flutter run -d macos  # or -d windows / -d linux
```

## Developing AI features with an assistant

Use the repository-owned
[`ocideck-ai-integration` skill](.agents/skills/ocideck-ai-integration/SKILL.md)
when changing model integrations or AI-assisted drafting. It points to the
actual client, consent gate, consumers and regression tests rather than
introducing a second AI backend.

Flutter 3.50's bundled Dart supports `dart mcp-server`. A development client can
launch that command over stdio for diagnostics, symbols, tests and inspection
of a designated debug app. Resolve `dart` from the pinned Flutter SDK and use
[the official setup guide](https://docs.flutter.dev/ai/get-started) for the chosen
client. Global plugin configuration is a developer choice; this repository does
not install plugins or start a model server. Hot reload/restart belongs to the
debug app used for the task. Avoid ordinary protocol logging of project/runtime
data. The application itself does not gain an MCP endpoint from this setup.

The [Flutter 3.50 AI assessment](docs/design/AI_ASSIST.md#11-flutter-350-assessment-2026-11-18)
records the Genkit/MediaPipe opportunities, platform limits and current decisions.

## Browser acceptance prerequisites

Install the locked browser tools once with `npm ci --prefix tool/web-wasm-check`,
then run `npx playwright install chromium` in that directory. On Linux use
`--with-deps` when installing into a CI image. `make check-full` now runs the real
browser journey after building the web bundle; missing browser tools are fatal.

## The quality gate

Before merging, the maintainer runs `make check-full` on the exact commit and
records the result in the pull request. This is a maintainer agreement.
Pawprint blocks direct pushes and enforces an up-to-date branch, with no
required status checks. Its independent PR scan checks incoming commits for
secrets. The full secret/SAST, static and web workflows remain available on
demand. Advisory macOS visual comparisons run on repository PRs and `main`.
The nightly Linux suite, platform build jobs and candidate checks provide
additional results. In the historical comparison
recorded in #790, the former per-PR gate took 22 minutes on the forge and
2.5 minutes on the maintainer’s machine.

```sh
make check-full       # complete pre-merge gate, including scans, web build and browser acceptance
```

Individual steps:

| Command | What it does |
| --- | --- |
| `make format` | Rewrites Dart files with `dart format`. |
| `make format-check` | Fails if any file needs formatting. |
| `make analyze` | `flutter analyze --fatal-infos` (analyzer + lints + strict type checks). |
| `make check-conventions` | No `print()`; no raw control bytes; the bare `catch (_)`, raw-colour, layering, file-size and class-size ratchets may not grow. |
| `make check-roundtrip-field-parity` | Every Slide/ThemeProfile field has a non-default storage assertion or a reasoned transient exclusion; includes document style selection. |
| `make test-app-journey` | Shared short native PR journey; `FULL=true` runs the nightly persistence, navigation and Windows video set. |
| `make test-desktop-roundtrip` | All slide types and persistent fields through Markdown/package storage and rename/move/Save as in six app processes. Run for storage/file-operation changes. |
| `make test-desktop-smoke` | Two real app processes: open/add/save/close/reopen; native Cmd+Q dirty-work guard on macOS. Run for desktop lifecycle changes. |
| `make test` | The full test suite (randomised order). |
| `make coverage` | The suite with coverage: enforces the 80% floor **and** that every `lib/` file is in some test. Part of `make check`. |
| `make licenses` | Verify every dependency uses an open-source licence. |
| `make deps-check` | Verify the vendored export JS bundles (integrity + known CVEs via OSV). |
| `make check-web` | Build the web bundle and assert its hardening (CSP, self-hosted, fonts). |
| `make check-full` | `check` plus licences, bundled-JS, web hardening, and a freshness report. |

*(Corrected 2026-07-22: the coverage row said "the 78% floor". The `Makefile`
runs `coverage_summary.dart --min=80`, and `docs/CHECKS.md`,
`docs/CONTRIBUTING_GUIDELINES.md` and `docs/DEVELOPMENT_SETUP_GUIDE.md` already
said 80 — this file was the one that had drifted. The floor is a ratchet that
gets raised as coverage improves, so when a document and the `Makefile`
disagree, the `Makefile` is the answer.)*

See [`docs/CHECKS.md`](docs/CHECKS.md) for the full reference — what each check
covers, when Pawprint runs it, and what the branch rule enforces.

Targeted test groups for focused work:

| Target | Covers |
| --- | --- |
| `make test-contracts` | Markdown generation/parsing, save-load round-trips, migration |
| `make test-preview` | Slide rendering, footers, TLP, inline Markdown, charts |
| `make test-export` | PDF/PPTX export and project file-save behaviour |
| `make test-state` | Providers, undo/redo, search/replace, settings, recovery |
| `make test-services` | Image, caption, description sidecar services |
| `make test-presenter` | Fullscreen presenter navigation and shortcuts |

## Coding guidelines

- **Formatting & analysis must pass clean** (`make check`). No analyzer warnings.
- **Architecture**: skim [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) before
  larger changes. Keep the Marp Markdown the single source of truth; anything
  that isn't plain Marp belongs in a sidecar (see the file format).
- **Localization is enforced.** UI strings go through `context.l10n.d('Nederlandse
  brontekst')`. The test `test/app_localizations_test.dart` fails if a literal
  `.d('…')` string lacks a translation in **every** supported language (Dutch is
  the source; all 30 other languages need an entry). Rather than hand-editing 30
  files, write the translations into a small JSON spec and run
  `make add-l10n SPEC=…` — it inserts them into each language's additions overlay,
  `dart format`s the result, skips anything already present, and whitelists any
  `"unchanged"` loanwords (see `tool/add_l10n.dart` for the format). Validate with
  `make l10n-check`. A loanword kept identical in every language (e.g. `Heatmap`)
  goes in the spec's `unchanged` list instead of being translated.

  **If you are not the maintainer, you are not expected to produce 30
  translations.** The list includes Maltese, Irish, Frisian, Papiamento and
  Latin; nobody has all of those. **Supply Dutch and English, leave the
  other 29 blank, and say so in the pull request — the maintainer fills them in
  before merge.** The gate is non-negotiable about the *end state*, not about
  who does which part of it. *(Added 2026-07-22: this was the single rule most
  likely to turn a first contribution into a last one, because a contributor met
  it as a failing build rather than as a stated division of labour.)*

  **Correcting one language is a different job, and it has its own route.**
  Everything above is about *adding* a string. If you are a native speaker who
  wants to fix wording that is wrong, clumsy or machine-flavoured, you do not
  need Dart and you do not need the other 29 languages:

  ```bash
  make l10n-export LANG_=ga OUT=my-irish.json   # 2,261 strings, flat JSON
  # …edit the values in any editor. The keys are the Dutch source sentences,
  # so you always see what you are translating.
  make l10n-import LANG_=ga IN=my-irish.json    # writes them back, formatted
  ```

  (`LANG_`, not `LANG` — make inherits your shell's environment, and `LANG` is
  almost always already set to your locale.)

  A pull request that touches **one** language file and adds no keys is welcome
  on its own; it does not need to wait for anything else. The importer refuses a
  file that introduces an unknown key, on purpose — a new string belongs with
  the code that uses it and must land in all 30 languages at once, which is what
  `add_l10n.dart` enforces. *(Added 2026-07-22, #633: the strings live in 31
  Dart `part` files of roughly 3,000 lines each, and that was the whole barrier
  — it pushed away exactly the contribution this project needs most, native
  review of 30 languages, and toward more machine translation.)*
- **Loading must make progress while the UI animates or stops delivering frames.**
  Yield between CPU batches with `Future<void>.delayed(Duration.zero)`; an idle
  scheduler task can wait forever while a spinner or caret is active. The
  conventions gate rejects scheduler tasks without an explicit `animation` or
  `touch` priority. Work that needs an actual painted frame uses
  `waitForUiFrame` (`lib/utils/ui_frame.dart`), which requests a frame and has a
  deadline. Export reports a timeout; quitting can finish after saved work is
  safe. Never use a timeout to bypass privacy or classification checks.
  Raster image preloads use `preloadExportImage`, with a separate deadline per
  image and listener cleanup on timeout; wrapping `precacheImage` in a timeout
  leaves its listener behind. Report the image timeout and allow another export.
  Regression tests must exercise the production worker with an active ticker,
  including decks beyond the batch boundary (20/21/41 slides), and simulate
  missing frames without pumping them. A test-mode shortcut or
  `pumpAndSettle` alone does not establish that loading completes in production.
- **Comment language: Dutch or English, but never both in one comment.**
  *(Gated since 2026-07-23, #518: `make check-comment-language`, a ratchet
  (`mixedCommentBaseline`). It covers plain `//` comments only — see below for
  why dartdoc is out.)*
  The codebase is bilingual and stays that way. Measured over `lib/` (2026-07-22):
  of the ~3,100 comment blocks of three lines or more, 71% are Dutch, 28% are
  English, and **1% mix the two inside a single block**. So the convention the
  code already follows is not "one language for the project" but "one language
  per comment": pick the one that fits, and finish the thought in it.
  - Dutch is the working language and the default for new comments — the
    reasoning, the commit messages and the design documents are Dutch, and a
    *why* is easier to write well in the language you think in.
  - English is equally acceptable, and is the natural choice where the
    surrounding vocabulary is English anyway: a reference to a spec or standard,
    a file whose comments are already English.
  - **New public types in `lib/models/` and `lib/services/` get English
    dartdoc.** That is the layer `dart doc`, pub.dev and the IDE hover show —
    the only part of this codebase an outsider reads without reading the code.
    The rule is deliberately about *new* types and those two directories.
    Measured on 2026-07-22, 278 of the 484 documented public types across
    `lib/` lean Dutch, and translating them is explicitly forbidden by the rule
    below; a clause claiming otherwise would describe an intention rather than a
    practice. *(Corrected 2026-07-22: this said English was "the natural choice"
    for "API doc comments on a public type", which read as a rule the tree does
    not follow. No automated ceiling enforces the new rule yet — a language
    heuristic that is wrong 5% of the time is a worse gate than none.)*
    *(2026-07-23, #518: that judgement stands for this clause and is why
    `check-comment-language` skips dartdoc entirely. Measured over `lib/`, an
    English summary line above Dutch reasoning is 37 of 47 raw hits — it is the
    form this very clause asks for, so a gate that flagged it would be fining
    the guide. The mixing rule above is a different question and is gated: it
    only speaks when both languages are unmistakably present.)*
  - **Do not rewrite existing comments only to change their language.** That is
    thousands of lines of pure noise, it changes no behaviour, and it puts your
    name on every line of `git blame` for reasoning somebody else worked out.
    When you edit a comment, follow the language of the block you are editing.
  - This says nothing about *identifiers*, which are English throughout, or
    about user-visible text, which has its own rule (see localization above).
    *(True since 2026-07-22, #636. `SlideCategory` carried Dutch values —
    `algemeen` and `informatieveiligheid` — forty lines below `SlideType` in
    `lib/models/slide.dart`, the first file anyone opens to understand the data
    model. It was the one place this sentence was demonstrably untrue, which
    cost the rest of an otherwise accurate paragraph its authority. Renaming was
    safe because the enum is never serialised; after publication it would have
    been a breaking change for everyone with a branch open.)*
- **Tests**: add or update tests for behaviour you change — especially the
  Markdown round-trip and any file-format change.
- **New top-level surfaces get an overflow-stress entry.** A `RenderFlex`
  overflow surfaces only when a widget is actually laid out too small, so a
  screen that no test pumps at an extreme size can overflow unseen. When you add
  a top-level screen, dialog or panel, register it in
  [`test/overflow_stress_test.dart`](test/overflow_stress_test.dart): one entry,
  and it is rendered against several demanding viewports (narrow, short) at the
  200% interface-text ceiling (WCAG 1.4.4), failing on the first overflow. *(Added
  2026-08-03: the welcome screen reached `main` overflowing by 266px at 200% text,
  because it slipped in through a direct push that bypassed the pull-request gate.
  The stress gate closes that class of bug — but only for the surfaces that are
  registered, so registering yours is the whole point.)*
- **File format**: if you change how anything is stored, update
  [`docs/FILE_FORMAT.md`](docs/FILE_FORMAT.md) in the same change.

## Proposing changes

1. Fork <https://pawprint.vigilis.online/LibreKAT/Ocideck> and branch from the
   default branch; keep each branch/PR focused on one topic. (Registration on
   the forge is open. If you have push rights you can branch directly, but the
   fork route is the one an outside contributor takes.)
2. Write clear commit messages (imperative subject, a short body explaining the
   *why*).
3. Make sure `make check-full` is green and record the tested commit in the PR.
4. Open a pull request describing the change and linking any related issue. Fill
   in the PR template checklist.

## Who reviews this, and who does not

*Added 2026-07-22. Written down because a reader deserves it before relying on
this project, and because a checklist that hides its weakest row teaches you to
distrust the rows that are true.*

**There is one active maintainer.** [`AUTHORS.md`](AUTHORS.md) lists one person
under Contributors, and that is accurate. Changes are merged by their author.
The forge has runners for release, scheduled and platform-specific checks, but
the pre-merge gate runs on the maintainer's machine. That is a bus factor of one, and it is the largest
single risk in this project — larger than anything a scanner has reported.

**When a change starts as someone else's contribution, the credit is explicit.**
If a pull request from an outside contributor is taken over and landed by the
maintainer — cherry-picked, rebased or reworked before merge — the CHANGELOG
entry names them with a word of thanks, and they are added to
[`CONTRIBUTORS.md`](CONTRIBUTORS.md) if not already there. The commit authorship
is preserved (a cherry-pick keeps the original author; otherwise a
`Co-authored-by` trailer), but the changelog is where a reader looks, not the
commit graph — so that is where the acknowledgement has to be visible.
*(Added 2026-08-04.)*

**What stands in for peer review**, and it is not nothing:

- `make check` must be green before a merge: analysis with `--fatal-infos`, the
  full test suite, conventions, method length, file and class size, dead code,
  the privacy projection boundary, a coverage floor and a per-file coverage
  floor. See [`docs/CHECKS.md`](docs/CHECKS.md).
- The ratchets only move one way. A baseline that is allowed to grow is not a
  baseline, and several of them are at zero.
- `make sast` and `make check-secrets` exist as separate gates.
- **Mutation testing is narrower than the word suggests, so here is its exact
  scope.** `tool/mutation_check.dart` applies **one** operator — it negates each
  `String.startsWith` / `.endsWith` predicate — and `make mutate-parsers` points
  it at **seven files**, the Markdown parsers and serialisers. There are 309
  such predicates across 96 files in `lib/`. There is no condition, boundary-value
  or return-value mutant. It is manual and not part of `make check`. Last run
  2026-07-22: **51 mutants across all seven files, no survivors.** *(Added
  2026-07-22: this line called mutation testing a "gate" without qualification,
  which invites the reader to upgrade the 86.2% line coverage into evidence of
  assertion strength that one operator over seven files does not provide.)*

  *Corrected 2026-07-22 (#660): the previous run reported 26 mutants and one
  survivor. Both numbers were an artefact. The sweep ran one `make` line per
  file and therefore stopped at the first failure, so five of the seven files
  never ran — "26 mutants" was a count of the part that got as far as running.
  The survivor itself was not dead code either: the `ocideck_checklist_scope:`
  predicate is covered, by `test/checklist_spec_test.dart`, which was not in
  the list of tests that sweep re-ran. The target now runs all seven and fails
  at the end, so the number is the whole picture rather than the prefix before
  the first problem.*
- Everything lands through a pull request with a written description, so the
  reasoning is reviewable after the fact even when nobody reviewed it before.

**None of that is four eyes, and it is worth saying so precisely because it is
not the same thing.** A machine reviews what a machine can review. It does not
notice that a design is wrong, that a promise in the interface overstates what
the code does, or that a feature should not exist.

**The gap runs one way.** If *you* send a pull request, it is reviewed by a human
who is not its author — the maintainer. It is only the maintainer's own changes
that go in unreviewed. That asymmetry is worth knowing in both directions.

**What changes with a second maintainer.** Self-merge stops, and every change
needs a review by a non-author. That is not a policy waiting to be written; it is
the point at which the row above becomes tickable, and this section gets
rewritten rather than extended.

## Reporting bugs and requesting features

Use the issue templates in the [Forgejo tracker](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues). For **security issues, do not open a public
issue** — follow [`SECURITY.md`](SECURITY.md).


### Closing a bug that escaped to users

Fill in **Where should this have been caught?** in the issue before closing
it. Link the fix and verification evidence. Record the first applicable case.

- **Existing check missed it.** Identify the check and the missing assertion,
  input or platform. Record how the check now detects the failure.
- **Existing check ran too late.** Identify when it ran and where it can give
  timely feedback. Record the timing gap if it remains.
- **Coverage gap.** Name the missing check or record the concrete gap and
  why it remains open.

For a recurring failure, name and count the related cases before choosing a
regression test. Record the search or inventory used to get the count, what
you inspected and any unavailable cases. This can be the complete set of
call sites, slide types, platforms, or release formats that share the failed
condition. Keep the evidence in the issue so it is searchable and the scope
can be checked in review.
