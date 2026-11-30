# OciDeck — Documentation

> **Status:** index of this folder, current · **Status last reviewed:** 2026-11-30 · **Published by:** Stichting LibreKAT

OciDeck is a privacy-first Marp presentation builder for desktop and web, with
no required editing backend. Optional integrations contact the services you
choose. This folder holds the project documentation. Start here and jump to
what you need.

> **Status:** alpha — releases are tagged; the releases feed on the forge
> carries the latest. See
> [MIGRATION_GUIDE.md](MIGRATION_GUIDE.md) and
> [`../SECURITY.md`](../SECURITY.md) under *Supported versions*.
>
> *(Corrected 2026-07-28: this said "unreleased. No release has ever been
> tagged" — true until `0.1.0` on 2026-07-25, stale since.)*
>
> *(Corrected 2026-07-22: this line read "pre-release (currently 0.1.0)", which
> reads as a version claim and contradicted both documents named above.)*

## For users

| Document | What it covers |
|---|---|
| [User guide](USER_HANDBOOK.md) | Install OciDeck, work with files, present and share. [Choose a language](#user-guide-languages). |
| Feature reference | Detailed instructions for individual features. [English](USER_GUIDE.md) · [Nederlands](USER_GUIDE.nl.md) · [Frysk](USER_GUIDE.fy.md) · [Deutsch](USER_GUIDE.de.md). |
| [SHORTCUTS.md](SHORTCUTS.md) | Keyboard shortcuts. |
| [FAQ.md](FAQ.md) | Common questions about features, security, and privacy. |
| [PRIVACY.md](PRIVACY.md) | What data stays local, what leaves only on your action, and how. |
| [ACCESSIBILITY.md](ACCESSIBILITY.md) | What is accessible, and — the longer half — what is not. |
| [TROUBLESHOOTING_GUIDE.md](TROUBLESHOOTING_GUIDE.md) | Fixes for common problems. |
| [TRANSCRIPTION_SETUP.md](TRANSCRIPTION_SETUP.md) | Recording and transcription per platform: permissions, models, server routes, and the evidence behind each claim. |
| [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md) | What is not there yet, in one list, so you do not meet it one surprise at a time. |
| [FILE_FORMAT.md](FILE_FORMAT.md) | The on-disk Markdown/Marp format — the stable contract. |

## User guide languages

In OciDeck, the guide follows the language you select under **Settings → General**. On Pawprint, choose your language below.

- [Bahasa Indonesia](USER_HANDBOOK.id.md)
- [Dansk](USER_HANDBOOK.da.md)
- [Deutsch](USER_HANDBOOK.de.md)
- [Eesti](USER_HANDBOOK.et.md)
- [English](USER_HANDBOOK.md)
- [Español](USER_HANDBOOK.es.md)
- [Français](USER_HANDBOOK.fr.md)
- [Frysk](USER_HANDBOOK.fy.md)
- [Gaeilge](USER_HANDBOOK.ga.md)
- [Hrvatski](USER_HANDBOOK.hr.md)
- [Italiano](USER_HANDBOOK.it.md)
- [Latina](USER_HANDBOOK.la.md)
- [Latviešu](USER_HANDBOOK.lv.md)
- [Lietuvių](USER_HANDBOOK.lt.md)
- [Magyar](USER_HANDBOOK.hu.md)
- [Malti](USER_HANDBOOK.mt.md)
- [Nederlands](USER_HANDBOOK.nl.md)
- [Papiamento](USER_HANDBOOK.pap.md)
- [Polski](USER_HANDBOOK.pl.md)
- [Português](USER_HANDBOOK.pt.md)
- [Română](USER_HANDBOOK.ro.md)
- [Schwiizerdütsch](USER_HANDBOOK.gsw.md)
- [Slovenčina](USER_HANDBOOK.sk.md)
- [Slovenščina](USER_HANDBOOK.sl.md)
- [Suomi](USER_HANDBOOK.fi.md)
- [Svenska](USER_HANDBOOK.sv.md)
- [Türkçe](USER_HANDBOOK.tr.md)
- [Čeština](USER_HANDBOOK.cs.md)
- [Ελληνικά](USER_HANDBOOK.el.md)
- [Български](USER_HANDBOOK.bg.md)
- [Українська](USER_HANDBOOK.uk.md)

## For contributors & developers

| Document | What it covers |
|---|---|
| [CONTRIBUTING_GUIDELINES.md](CONTRIBUTING_GUIDELINES.md) | How to contribute: workflow, code style, testing. |
| [DEVELOPMENT_SETUP_GUIDE.md](DEVELOPMENT_SETUP_GUIDE.md) | Setting up a dev environment per platform. |
| [ARCHITECTURE.md](ARCHITECTURE.md) | System architecture and layering. |
| [SOURCE_MAP.md](SOURCE_MAP.md) | Where things live in `lib/`. |
| [API_DOCUMENTATION.md](API_DOCUMENTATION.md) | Key internal APIs, models, services, and providers. |
| [RELEASE_OPERATIONS.md](RELEASE_OPERATIONS.md) | Independent release channels, stop/resume operations and publication evidence. |
| [BUILD.md](BUILD.md) | Build targets and the version pin. |
| [CHECKS.md](CHECKS.md) | The quality gates (`make check`) and what each enforces. |
| [TRANSCRIPTION_RELEASE_MATRIX.md](TRANSCRIPTION_RELEASE_MATRIX.md) | Which transcription routes are proven on which platform, with reproduction commands. |
| [PERFORMANCE_GUIDE.md](PERFORMANCE_GUIDE.md) | Enforced limits, measured sizes, and optimisation tips. |
| [MIGRATION_GUIDE.md](MIGRATION_GUIDE.md) | What the app migrates by itself (settings), and the rules for adding the next one. |

## For operators & compliance

| Document | What it covers |
|---|---|
| [HOSTING.md](HOSTING.md) | Serving the web build safely (static host, CSP headers, fetch-proxy). |
| [SECURITY_DESIGN.md](SECURITY_DESIGN.md) | Security principles and the concrete mechanisms that enforce them. |
| [LICENSE_COMPLIANCE.md](LICENSE_COMPLIANCE.md) | Dependency licence compliance. |
| [SBOM.md](SBOM.md) | The Software Bill of Materials (EU CRA). |
| [SECURITY_REVIEW_APT.md](SECURITY_REVIEW_APT.md) | A review of the app against a targeted-attacker threat model, and what it found. |
| [GLOSSARY.md](GLOSSARY.md) | OciDeck-specific terms in one place. |

*(Corrected 2026-08-30: two documents in this folder had no line in this index —
`KNOWN_LIMITATIONS.md`, which is bundled in the app, translated into Dutch and
linked from four other pages, and `SECURITY_REVIEW_APT.md`. An index that is
silently partial sends a reader looking for something that is there.)*

## Design notes (`design/`)

Design proposals, rationale and open work — historical or forward-looking, **not**
current-state references. Where one disagrees with the code, the code wins. Each
of these carries its own status banner saying how far it has been overtaken;
read that banner first. None of these ships inside the app: `docs/design/**`
is repo-only, reachable from the reader's repository footer rather than bundled.

*(Corrected 2026-07-31: this said "All eleven ship with the app". Since the in-app
reader was curated down to the user, licence/compliance and use-relevant technical
docs, the design notes — and the developer-internal docs — are no longer bundled;
they live in the repository. See [How these documents are maintained](#how-these-documents-are-maintained).)*

| Document | What it is |
|---|---|
| [AGENTIC_BUILD_PLAN.md](design/AGENTIC_BUILD_PLAN.md) | Historical: the agentic build plan for the pentest/AI work. Executed; kept as a worked example, not a queue. |
| [AI_ASSIST.md](design/AI_ASSIST.md) | The optional AI assistance design; phases 0–3 are built, phase 4 (MCP) is not — OciDeck does not speak MCP, and MCP is not how a model is attached. To attach one, see *AI assistance (optional)* in [USER_GUIDE.md](USER_GUIDE.md#ai-assistance-optional). |
| [COCKPIT_LAYOUT.md](design/COCKPIT_LAYOUT.md) | Implemented layout rationale, in Dutch: cockpit instruments, readings and labels. |
| [COLLABORATION.md](design/COLLABORATION.md) | Partly implemented design: collaboration core and WebDAV transport exist; current WebDAV transport is unencrypted. Encrypted relay and other adapters remain proposals. |
| [DOCUMENT_MODE.md](design/DOCUMENT_MODE.md) | Document-mode design and implementation record; current behavior lives in the user guide and file-format reference. |
| [ELEARNING_MODEL.md](design/ELEARNING_MODEL.md) | eLearning domain model and OciServe integration contract; distinguish authoring from server integration. |
| [FORM_INTAKE.md](design/FORM_INTAKE.md) | Design and, as phases land, record of what is built: fill-in Markdown forms, validation, plain and sealed (`age`) submissions, the organiser's workspace, register and book, and — optionally — OciServe Managed Intake. Phases 1–3 (the file route) are built; the unreleased blind-server phase 4 was reverted (#2263), and the Managed Intake contract boundary (#2262) and journey (#2260) landed on top. |
| [FORM_INTAKE_REVIEW.md](design/FORM_INTAKE_REVIEW.md) | Dossier for the external cryptographic review that closes phase 3: scope, the constructions (sealing, bundle, keys, editor card), the evidence, the known limits and the questions for the reviewer. |
| [GANTT_SLIDETYPE.md](design/GANTT_SLIDETYPE.md) | Implemented in #1246: the Gantt slide type, stored as an ordinary Markdown table and rendered through generated Mermaid. |
| [GIT_STORAGE.md](design/GIT_STORAGE.md) | Design of the git storage plane; phases 0–6 have landed, what remains is verification. |
| [IMAGE_CALLOUTS.md](design/IMAGE_CALLOUTS.md) | Revision 5, implemented and under acceptance: tying a bullet to a part of the picture beside it, as a pin, a region or an arrow. Carries the format contract and the shared geometry rules. |
| [IMAGE_ROTATION.md](design/IMAGE_ROTATION.md) | Decided and built 2026-08-30: rotating a picture used to rewrite the user's file. Three shapes weighed; copy-on-rotate chosen and shipped. |
| [ISO_MANAGEMENTSYSTEEM.md](design/ISO_MANAGEMENTSYSTEEM.md) | Blocks A–C built, in Dutch: ISO 27001/9001/42001 progress reporting. |
| [LEXICON_LICENTIENAVRAAG.md](design/LEXICON_LICENTIENAVRAAG.md) | A licensing dossier, in Dutch: three lexicon sources that would enrich the privacy check, and why none of them can be bundled yet. |
| [LINUX_PACKAGING.md](design/LINUX_PACKAGING.md) | Phase 1 built, in Dutch (#1227): the Linux install routes — AppImage, .deb and .rpm. |
| [NATIVE_CALLS.md](design/NATIVE_CALLS.md) | Partly built design: two-person calls proven on macOS and web; Windows and Linux remain untested. Read its status banner for scope. |
| [OCIWACHT.md](design/OCIWACHT.md) | Privacy scanner design, in Dutch, with a delivered/open status table. |
| [OPENKAT_DISTRIBUTIE.md](design/OPENKAT_DISTRIBUTIE.md) | Design proposal, unbuilt: encrypted report distribution to a recipient who has minimal friction — double-click and view. The distribution side of the OpenKAT integration. |
| [OPENKAT_LIVE_UX.md](design/OPENKAT_LIVE_UX.md) | Design appendix, in Dutch, to the OpenKAT build: what the live integration looks like from the user's side. |
| [OPENKAT_ROCKY_REPORT_API.md](design/OPENKAT_ROCKY_REPORT_API.md) | Research/design contract: how Rocky reports work via API and JSON export, and what that means for a later live OpenKAT integration in OciDeck. Dutch twin: [OPENKAT_ROCKY_REPORT_API.nl.md](design/OPENKAT_ROCKY_REPORT_API.nl.md). |
| [OPENKAT_ROCKY_REPORT_API.nl.md](design/OPENKAT_ROCKY_REPORT_API.nl.md) | Dutch translation of the Rocky report API research/design contract. |
| [PENTEST_DOCUMENT.md](design/PENTEST_DOCUMENT.md) | Design proposal, unbuilt, **in Dutch**: the MIAUW report moves from a presentation to a document, and a signed-and-sealed report can derive a management and an IT highlights deck. Builds on PENTEST_MIAUW.md and DOCUMENT_MODE.md. |
| [PENTEST_MIAUW.md](design/PENTEST_MIAUW.md) | The original design for the MIAUW pentest module, which ships. Parts are contradicted by the code. |
| [PROCESS_IMPROVEMENT.md](design/PROCESS_IMPROVEMENT.md) | Implemented (Phases 0–10, with the honesty notes in the doc): a Lean Six Sigma authoring module. Despite the name it is a product design, not a report about our process. |
| [PROVENANCE_SIGNATURE.md](design/PROVENANCE_SIGNATURE.md) | Partly implemented: cryptographic owner provenance on a distributed deck (format, crypto and service on `main`; the signing UI is next). |
| [RISK_FORMAT.md](design/RISK_FORMAT.md) | Risk-register format contract and design rationale. |
| [SELF_ENCRYPTED_RELAY.md](design/SELF_ENCRYPTED_RELAY.md) | Design proposal, unbuilt: the decided pure-Dart route for real-time collaboration (COLLABORATION Phase 1) — the homeserver as an encrypted relay with OciDeck's own minimal E2EE, no AGPL, no Rust, EUPL-1.2 intact. Supersedes the Matrix-SDK mechanism in COLLABORATION §6/§9. |
| [TEAMS_GUEST_CLIENT.md](design/TEAMS_GUEST_CLIENT.md) | Design proposal, unbuilt: join supported Teams work/school meetings through an OciDeck web/PWA guest client without a Microsoft account. |
| [TRANSCRIPTION.md](design/TRANSCRIPTION.md) | Transcription and recording design contract with delivered implementation; setup and verification limits are in TRANSCRIPTION_SETUP.md. |
| [VERIFICATION.md](design/VERIFICATION.md) | A worklist, in Dutch: what has been built and passes its own tests but has never met a real server, a second operating system or a real report. |
| [XMPP_COLLAB_TRANSPORT.md](design/XMPP_COLLAB_TRANSPORT.md) | Design proposal, unbuilt (slice 2 of NATIVE_CALLS §7.1): the XMPP transport the collaboration layer rides on. |

*(Corrected 2026-08-30: nine of the design notes had no row here, including
`IMAGE_CALLOUTS.md`, which carries a format contract. The 2026-07-22 note below
records the same failure two months earlier and ends "no test compares the two
lists" — still true, and this is what that costs.)*

*(Corrected 2026-07-22: this list named seven of the then-nine documents in
`design/`; `VERIFICATION.md` and `LEXICON_LICENTIENAVRAAG.md` were missing while
both are bundled as assets in `pubspec.yaml` and readable in the app. No test
compares the two lists, so nothing caught it.)*

*(Follow-up 2026-07-31: since then the in-app reader was curated and `docs/design/**`
is no longer bundled — the "readable in the app" half of the note above is stale;
these design notes are now repo-only. `test/docs_registration_test.dart` guards
that they stay out of the bundle.)*

## New here?

- **I want to use OciDeck** → [USER_GUIDE.md](USER_GUIDE.md), then [FAQ.md](FAQ.md).
- **I want to build/hack on it** → [DEVELOPMENT_SETUP_GUIDE.md](DEVELOPMENT_SETUP_GUIDE.md), then [ARCHITECTURE.md](ARCHITECTURE.md).
- **I want to host the web build** → [HOSTING.md](HOSTING.md).
- **I need to assess its security/privacy** → [SECURITY_DESIGN.md](SECURITY_DESIGN.md) and [PRIVACY.md](PRIVACY.md).
- **I depend on assistive technology** → [ACCESSIBILITY.md](ACCESSIBILITY.md).
- **I hit a term I don't know** → [GLOSSARY.md](GLOSSARY.md).

*(Documentation pass 2026-11-08: checked links, registration, version claims,
platform storage, consent, DLP and design status against current code. Historical
measurements and reviews remain dated records; this pass is not a new external
security or compliance assessment.)*

## How these documents are maintained

*Added 2026-07-22.* These rules were all being followed somewhere and written
down nowhere, which is why only a minority of the files followed them. They are
here now so a new document can be got right the first time.

**The code wins.** Every document in this folder describes software that changes
faster than prose. Where a document and the code disagree, the code is right and
the document is a defect. A claim you cannot check against the code does not
belong in a document — the set of guides removed on 2026-07-19 was convincing,
readable and described nothing that existed, and that is the failure mode this
rule exists to prevent.

**The title.** One `# OciDeck — <Name>` heading, first line, nothing above it.

**The masthead.** Directly under the title, one blockquote line:

```
> **Status:** … · **Status last reviewed:** YYYY-MM-DD · **Published by:** Stichting LibreKAT
```

Read that date narrowly: it says when someone last decided what *kind* of
document this is and whether that description still holds — a design proposal, a
current-state description, a procedure, a report, an executed plan. It is
deliberately **not** a claim that every sentence was re-verified on that date. A
document that has been checked line by line says so in its own words, as
`design/PENTEST_MIAUW.md` and `design/AI_ASSIST.md` do for the parts of them that
have been.

The publisher is **Stichting LibreKAT**, which holds the copyright. There is a
security contact; it is in [`../SECURITY.md`](../SECURITY.md) and it is
deliberately not repeated in this folder — see *Examples* below.

**Corrections carry a date, in the text.** When you fix a claim that was wrong,
say so where it was wrong rather than only in the commit message:

```
*(Corrected 2026-07-22: this said X. It says Y because …)*
```

A reader who remembers the old wording needs to know it changed and why; a
reviewer needs to see that someone looked. Together these notes are this
folder's change history, so leave the old ones standing.

**Refer to symbols, not line numbers.** Cite `maxPackageBytes` or
`resolveSlideAssetPath`, never "line 412" — the name survives a refactor and the
number does not.

**A number needs a date or it needs to go.** Any count that grows with the
codebase — tests, source files, packages, catalogue entries — is a measurement.
Give it the day it was measured, as [CHECKS.md](CHECKS.md) and
[LICENSE_COMPLIANCE.md](LICENSE_COMPLIANCE.md) do, or leave it out. An undated
number is one nobody can tell has gone stale.

**Registering a new document.** The app bundles a *curated* subset of `docs/`,
not everything under it: the user docs, licence/compliance, and the technical
docs that bear on using and running OciDeck. The developer-internal docs
(architecture, build, checks, source map, API, contributing, dev setup) and every
`docs/design/**` spec are repo-only. `test/docs_registration_test.dart` fails
`make check` unless a new `docs/*.md` lands cleanly on one side of that split.

A new `docs/*.md` **defaults to bundled**, so a bundled document has to be known
in three places:

1. the asset list in `pubspec.yaml`;
2. a reader tile in `lib/widgets/dialogs/parts/settings_dialog_docs.dart`;
3. a title translated into **every** supported language.

That third one is real work, so think twice before adding a file: in most cases
the material belongs in a document that already exists. If the document is
developer-internal rather than something a user reaches for, make it repo-only
instead — add it to `repoOnlyDocs` in the test (and leave it out of the asset
list and the reader), or drop it under `docs/design/`, which is repo-only
wholesale and needs no test change. A `NAME.<lang>.md` translation of an existing
document needs its own asset line. It uses the base document’s reader tile.

**Examples must be unmistakably invented.** These documents ship inside the app,
and the privacy scanner reads the whole folder as one document. A single
real-looking value — a national identity number, an IBAN, a working e-mail
address, a plausible phone number — escalates every special-category finding in
that file, including in text that has been there for years. Use values that are
obviously fictional, and keep working contact addresses in the root documents,
which are not bundled.

## Licence

OciDeck is released under the **EUPL-1.2**. Contributions are accepted under the
same licence.

- [OciServe files and passkeys](OCISERVE_FILES_AND_PASSKEYS.md): maintainer integration contracts, BFF configuration and platform validation.
