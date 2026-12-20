# OciDeck — Glossary

> **Status:** reference, current · **Status last reviewed:** 2026-11-08 · **Published by:** Stichting LibreKAT

OciDeck-specific terms and the acronyms that recur in the codebase and docs. For
where things live in `lib/`, see [SOURCE_MAP.md](SOURCE_MAP.md).

## Core concepts

**OciDeck** — a privacy-first Marp presentation builder for desktop and web, with
no required editing backend; optional integrations can process selected data on a server.

**Deck** — a complete presentation: metadata, an ordered list of slides, a theme
profile, and a TLP classification. Immutable model (`lib/models/deck.dart`).

**Custom template** — an ordinary `.md` file in the `templates/` folder of a
library. `marp: true` makes it a presentation starting point; without that mark
it is a document. OciDeck does not store the template anywhere else, and the
folder is created only when you save or import one, or open the folder from
Settings → Templates. A document template may
contain a published form. The filler edits only the answer zones. Numbering
remains manual.

**Computed field** — a read-only form answer derived from numbers or table
columns. The stored Markdown contains its decimal value. The organiser checks
that value against a fresh calculation when reviewing a submission.

**Slide** — one immutable, strongly-typed slide. Its `SlideType` (37 values)
selects the layout: `title`, `section`, `bullets`, `twoBullets`, `bulletsImage`,
`twoImages`, `imageGallery` (several images as grid or stack, #2838), `image`, `video`, `quote`, `table`, `freeMarkdown`, `code`, `chart`,
`cockpit`, `question`, `timeline`, `scorecard`, `menu` (non-linear choice menu, #1162), the pentest layouts (`assets`,
`discoveries`, `finding`, `findingsSummary`, `checklist`, `scopeMatrix`,
`signOff`), the Procesverbetering layouts (`matrix`, `canvas`, `tree`,
`flow`, `phaseGate`, `gantt`), the Managementsysteem layout (`controlStatus`), and the
eLearning layouts (`objective`, `module`, `feedback`, `assessmentSummary`). The seven
information-security layouts stay hidden until that module is enabled; `matrix`,
`canvas`, `tree`, `flow`, `phaseGate` and `gantt` follow the same authoring gate for
Procesverbetering, `controlStatus` for the Managementsysteem module, and the four
eLearning layouts for the eLearning module. *(Corrected
2026-07-29: Phase 7 adds `phaseGate`; 2026-08-02: the Managementsysteem module
adds `controlStatus`; 2026-08-05: `gantt` added for Procesverbetering; 2026-09-06: the eLearning module adds `objective`, `module`, `feedback` and `assessmentSummary`; a fifth, `kennischeck`, was withdrawn the same day because a knowledge check is a `question` slide, and its class token now reads as one; count held by `test/docs_enum_counts_test.dart`.)*

**Marp** — the open Markdown-for-presentations format OciDeck reads and writes.
Decks stay close to plain Marp Markdown, so they interoperate with other Marp
tools. See [FILE_FORMAT.md](FILE_FORMAT.md).

**Theme profile** — colours, fonts, logo, and footer settings for a deck. Shared
as an `.ocideckstyle` file. Per-slide visual overrides live on the slide itself.

**Cockpit** — a dashboard-style slide with up to six aviation instruments. Its
authentic look is the default; the earlier classic cards remain selectable in
app settings. The deck stores the readings and per-slide activation behaviour,
not the globally selected look or semantic colour scheme.

**Presenter mode** — the dual-screen presentation view: presenter notes, timer,
and controls on one screen; the full slide on the other (desktop).

**Question kind** — which of the nine shapes a `question` slide takes:
multiple-choice, true/false, multiple-correct, ordering, image-pair (two pictures,
pick one), open-text (the viewer types), and — since the eLearning module —
matching (pair two columns), hotspot (point at a region of a picture) and fill-in
(type into one or more blanks). Stored as `kind` in the slide's fenced
`question` block. *(Count corrected 2026-09-06; it said six. The last three are
authored and stored only: no surface lets a viewer answer them, and since they
are drawn `answerable: false` they do not hold up a presentation either.)*

**Jaro-Winkler** — the string-similarity measure (`lib/utils/jaro_winkler.dart`)
behind the open-text question kind: it scores how close a typed answer is to an
accepted one, so a typo is not counted wrong while a different word still is. The
author sets the threshold per question.

**Rehearsal run** — one measured pass through a deck in the presenter: total time
against an optional target, time per slide, and each answered question attempt.
Session-only; nothing is written to disk or into the `.md`.

**Trim size** — the page size a printed document ends up at after the printer
cuts the sheet: the ISO 216 format chosen in the settings (A4, B5, C6 …). What
the reader holds. *(Added 2026-08-16.)*

**Bleed** (Dutch: *afloop*) — the strip by which the printed sheet is made larger
than the trim size on every side, so ink that runs to the edge runs through the
cut instead of leaving a white sliver when the cut lands a hair off. In OciDeck
it is a document setting in millimetres (default 0) that enlarges the sheet in
the HTML and LaTeX exports and shifts the text block along with it; **crop marks**
— the corner lines that show a printer where the trim size lies — are not emitted
by any output path. *(Added 2026-08-16.)*

**`papersize:` / `geometry:`** — the two front-matter keys in which a document can
carry its own page setup, so the sheet travels with the file instead of coming
from whichever machine opens it. They are **Pandoc's** keys, not OciDeck's
invention: `papersize: a4` names the format and `geometry: top=25mm,…` gives the
margins, both passed straight through to the LaTeX `geometry` package by any
Pandoc run. OciDeck writes them only when asked, through the page-size indicator
in the document editor. With a bleed or in landscape the name is dropped and the
sheet is written out as `paperwidth`/`paperheight`, because a paper name cannot
describe an enlarged or rotated sheet. See
[FILE_FORMAT.md](FILE_FORMAT.md) §14.8. *(Added 2026-08-17.)*

**Browser copy** — an explicitly saved, unencrypted presentation package in the
current website's browser storage. It includes embedded media, has a shared
5 MiB encoded-copy budget, and can be reopened or deleted in Settings → Storage.
It is neither autosave nor a backup.

**Consent log** — the latest 200 extension/storage warning events, recorded as
shown, accepted or declined with fixed identifiers, notice version and UTC time.
It contains no document content or account/server details.

**DLP profile** — a shortcut to local privacy-scan and export settings: warn or
block unresolved certain findings. Exceptions remain effective; detection is
not guaranteed. *(Added 2026-11-08.)*

## Files & storage

**`.ocideck`** — a single-file package (zip) bundling a deck and its assets; can
be password-encrypted.

**`.ocideckstyle`** — a shareable theme/style profile file.

**Forge** — a git hosting service OciDeck can talk to over REST (Gitea/Forgejo,
GitHub, GitLab). The git backend is "WebDAV with version history" — the same source shape
plus commits, tags, and a version chooser.

**Fetch-proxy** — a small optional server-side endpoint (`fetch-proxy?url=…`) the
**web** build uses to fetch URLs that browser CORS would otherwise block. It
applies the same SSRF rules as NetGuard. See [HOSTING.md](HOSTING.md).

## Privacy & classification

**OciWacht** — OciDeck's built-in privacy scanner. It detects personal data
(email, phone, IBAN, BSN and national identifiers covering all 27 EU member
states — some through a shared rule, as Czechia and Slovakia and as Estonia and
Lithuania each share a number format — plus Iceland, Liechtenstein, Norway,
Switzerland and two UK numbers, addresses, names, secrets) and
can flag or redact it. Name detection is deliberately not NER (see
[design/OCIWACHT.md](design/OCIWACHT.md)). *Corrected 2026-07-22: this said 13
member states, which was the state before the later European batches landed;
[PRIVACY.md](PRIVACY.md) carries the same correction.*

**TLP (Traffic Light Protocol)** — the sharing-classification scheme: `CLEAR`,
`GREEN`, `AMBER`, `AMBER+STRICT`, `RED` (plus an unset `none`). OciDeck can
enforce a release ceiling on export.

**Withheld (achtergehouden)** — a slide whose own TLP level is stricter than the
deck's, so it does not reach the audience when you present, export or package
(`slideWithheldByTlp`). Not the same as **skipped**: skipping is a choice the
author made on that slide, withholding follows from the classification. The
editor marks the two differently for exactly that reason.

**Disposition** — a per-slide privacy decision for a scanner finding
(`warn`, `accept`, `shield`, `redact`).

**Projection** — the transform that turns a source `Deck` into an
**AudienceDeck** for a specific audience, applying redaction. `forAudience`
respects per-slide dispositions; `forExternalProcessing` is stricter (redacts
everything found).

**AudienceDeck** — a deck that has been through a privacy projection. Its
constructor is private, so only the projection can produce one; export surfaces
must accept an `AudienceDeck`, never a raw `Deck` — a boundary enforced at
compile time.

**Redaction manifest** — the record of what was redacted from a sealed deck, so a
redacted export can be verified against its source without a false tamper alarm.
It is written as two files beside the export: `<name>-redactions.json`, which may
travel with the report, and `<name>-redaction-keys.json`, which holds the salts
and stays with the source — the separation between them is what keeps a
commitment from being reversible. See FILE_FORMAT.md §12.

**Document seal** — a SHA-512 hash over the **bytes of a deck's `.md` file**,
recorded beside it in `<name>.seal.json` together with the visible signature.
Gives tamper-evidence for finalised documents, and — because the seal sits
outside the file it covers — lets a recipient recompute it with `sha512sum`
alone. See FILE_FORMAT.md §6.6.

## Security mechanisms

**NetGuard** — the SSRF guard (`lib/utils/net_guard.dart`): rejects internal/
private/metadata addresses, unwraps IPv4-in-IPv6, and resolves-then-pins to
defeat DNS rebinding.

**SecretStore** — OS-keychain storage for secrets (WebDAV password, S3 secret
access key, AI API key, git token) via `flutter_secure_storage`. The S3 access
key *ID* is not a secret here — it stays in the prefs domain with the endpoint
and bucket name.

**trustedInternal** — an explicit per-connection opt-in that lets a user-chosen
internal server bypass the private-range block (and use plain `http`). Never
applies to deck-supplied URLs.

**SBOM** — Software Bill of Materials (CycloneDX + SPDX), the dependency inventory
as described in the EU CRA — followed voluntarily, not as an obligation. See
[SBOM.md](SBOM.md).

**CRA** — the EU **Cyber Resilience Act** (Reg. (EU) 2024/2847). Used here as a
guideline for what good practice looks like, not as a compliance claim; see
`assurance/CRA-2024-2847-positie.md`.

## Pentest module (MIAUW)

**MIAUW** — *Methodiek voor Informatiebeveiligingsonderzoek met Auditwaarde*, the
Dutch methodology for audit-grade security testing. OciDeck's opt-in
"Informatieveiligheid" module supports authoring pentest reports to it. See
[design/PENTEST_MIAUW.md](design/PENTEST_MIAUW.md).

**Finding** — a security-issue slide group (header + detail + evidence) sharing
one finding id.

**Scope matrix / Sign-off** — pentest report layouts: the tested scope, and the
formal acceptance/sign-off page.

**CWE** — MITRE's *Common Weakness Enumeration*. OciDeck bundles the full CWE list
offline for the finding editor's picker.

**CVE** — *Common Vulnerabilities and Exposures*. OciDeck can build a local,
offline CVE database (desktop) and search it.

**CVSS** — *Common Vulnerability Scoring System* (v4), used to score findings.

**WSTG** — the OWASP *Web Security Testing Guide*, bundled as a reference catalog.

## Build & quality

**`make check`** — the required local gate: format, static analysis, conventions,
method-length, dead-code, and the test suite with the coverage floor. See
[CHECKS.md](CHECKS.md).

**Ratchet** — a downward-only baseline (e.g. max file length 1000, max method
length 150): existing over-limit spots are grandfathered but may only shrink, and
no new violations are allowed.

**Coverage floor** — the minimum enforced line coverage (currently **80 %**).
