# OciDeck — Software Bill of Materials (SBOM)

> **Status:** current-state description of a generated artefact · **Status last reviewed:** 2026-11-28 · **Published by:** Stichting LibreKAT

OciDeck ships a machine-readable **Software Bill of Materials**. It records
the resolved software dependencies and the native components identified in the
build and release checks. The committed inventory is checked by `make check`
and shipped with the web build and release artefacts. See [native release
verification](#native-release-verification) for the evidence and its scope.

Two industry-standard formats are produced from one generator:

| File | Format | Spec |
| --- | --- | --- |
| [`sbom/ocideck.cdx.json`](../sbom/ocideck.cdx.json) | **CycloneDX** | 1.6 (JSON) |
| [`sbom/ocideck.spdx.json`](../sbom/ocideck.spdx.json) | **SPDX** | 2.3 (JSON) |
| [`sbom/ocideck.sbom.md`](../sbom/ocideck.sbom.md) | **Markdown** | human-readable view |

The Markdown file is a scan-friendly rendering of the same inventory — a licence
summary plus a grouped table of every component with its version, licence and
supplier — for anyone browsing the repository. The two JSON files are authoritative and
carry the SHA-256 hashes and purls; all three are generated together and kept in
sync by the same gate.

Both are consumable by common tooling — CycloneDX works out of the box with
[Dependency-Track](https://dependencytrack.org/), `osv-scanner`, `grype`, and
`trivy`; SPDX is the ISO/IEC 5962:2021 standard favoured by licence-compliance
tooling.

## Why (Cyber Resilience Act)

The **EU Cyber Resilience Act** (Regulation (EU) 2024/2847), **Annex I,
Part II, §1** requires manufacturers of products with digital elements to:

> "identify and document vulnerabilities and components contained in products
> with digital elements, including by drawing up a **software bill of materials
> in a commonly used and machine-readable format** covering at the very least
> the top-level dependencies of the products".

OciDeck records direct and transitive components for which it has dependency
data. See [the CRA mapping](#cra-mapping) below.

That paragraph describes an obligation on *manufacturers*. Stichting LibreKAT is
not one: OciDeck is an open-source project, made freely available and not offered
as a service, so the Regulation's obligations do not attach. We build the SBOM
anyway, because an inventory of what you ship is part of building software
properly — and because a reader deserves to be able to check. The reasoning is
recorded in `assurance/CRA-2024-2847-positie.md`.

## What it covers

The inventory is derived from the files that pin the build — `pubspec.lock`,
`assets/web_export/MANIFEST.json` and `.tool-versions` (see
[`tool/sbom_build.dart`](../tool/sbom_build.dart)). That makes it exact about
what the repository *declares*. One gap is worth naming: the build-SDK row is
read from `.tool-versions`, and nothing checks that the Flutter actually
resolved on the building machine matches it. Build with a different toolchain
and the SBOM will not notice. *(Corrected 2026-07-22: this said the inventory
"can never disagree with what is actually built", which is falsifiable on any
machine whose Flutter differs from the pin.)*

| Group | Source of truth | Per-component data |
| --- | --- | --- |
| **Dart/Flutter packages** (direct + transitive) | `pubspec.lock` + each package's own `pubspec.yaml` | version, `pkg:pub` purl, archive SHA-256, hosted URL, dependency scope, licence, supplier, **its own dependencies**; Git packages additionally retain repository URL, package subpath and resolved commit |
| **Vendored JS/CSS export bundles** | `assets/web_export/MANIFEST.json` | version, `pkg:npm` purl, SHA-256, source URL, licence |

Each vendored bundle is an **unmodified upstream build**, and you do not have to
take that on trust: the `source` field in `MANIFEST.json` is the URL it came
from, so

```sh
curl -sL "<source>" | shasum -a 256
```

must print the `sha256` recorded beside it. `make deps-check`
(`tool/check_bundled_js.dart`) compares the files on disk against that same
manifest — which is a within-repository check, so it catches a file changed
without its hash, not a hash and file changed together. The command above is the
one that reaches outside. *(Added 2026-07-22: this property held but was written
down nowhere, and "why should I believe you did not touch 3.5 MB of minified
mermaid" is the first question a reviewer asks.)*

| Group | Source of truth | Per-component data |
| --- | --- | --- |
| **First-party packages** | `pubspec.lock` (`packages/`) | version, our licence (EUPL-1.2), supplier, **its own dependencies**; **no content hash** — it is our code and changes with every commit, so a hash would fail the freshness gate on each edit without telling anyone anything |
| **Vendored plugin forks** | `pubspec.lock` (`third_party/`) | version, upstream VCS URL **pinned to the exact commit**, upstream revision, SHA-256 **tree hash** of the vendored directory, licence, supplier |
| **Bundled fonts** | `pubspec.yaml` (`flutter.fonts`) + the OFL texts in `assets/fonts/` | file SHA-256, licence (OFL-1.1), supplier |
| **Build SDKs** | `.tool-versions`, `pubspec.yaml` | Flutter version, Dart SDK constraint, supplier |

### Native release verification

[`sbom/native-release.json`](../sbom/native-release.json) records the exact
source or release pin and platform for OpenCV, its selected codecs and native
libraries, and libwebrtc. Windows and Linux builds include LibTIFF and OpenJPEG.
The macOS builds include JasPer. The macOS ARM64 slice also includes Carotene and
KleidiCV. The SBOM links the Dart wrapper to these packaged libraries, and OpenCV
to the components in its recorded build.

`make sbom-verify` checks the inventory against the resolved dartcv4 package,
both WebRTC build pins, and the standalone xclip binary before regenerating
CycloneDX and SPDX. The desktop
release jobs then check the final package:

- For OpenCV, each expected target's embedded build report must match the
  inventory. The scanner compares the complete statically linked dependency
  list and media/library fields. It detects missing and newly linked codecs
  and reported version changes. Some versions come from the exact pinned
  OpenCV source. The report exposes libwebp ABI values, and the vendored
  libwebp source defines 1.6.0.
- For WebRTC, Windows and Linux libraries must match the upstream binary
  SHA-256. Each macOS slice must match the upstream Mach-O UUID and executable
  text SHA-256 after OciDeck signs the app. The upstream package archives and
  their SHA-256 values are also recorded. These archives identify the WebRTC
  release but provide no component SBOM for its internals.
- Every separate PE, ELF or Mach-O file in the shipped payload must have an
  exact path linked to an inventory component or a documented redistributable.
  The Linux xclip helper has its own inventory entry and hash. Flatpak adds
  its separately verified manifest of copied distribution packages. The
  AppImage check covers the extracted payload inside the packaging runtime.
- For packaged Linux variants, the installed or extracted payload must match
  the checked-out inventory and carry the exact CycloneDX document from that
  source. The DEB and RPM consumer checks also inspect package-owned files
  installed outside the application directory. The Windows mirror checks
  the installed EXE payload, and Pawprint
  independently checks the Windows ZIP and macOS ZIP. Before an independent
  desktop channel is published, its signed manifest must record the inventory
  hash from the frozen source commit. Candidates frozen before the inventory
  was introduced use their original signed evidence.

Update the inventory from the upstream build inputs and a candidate's actual
binary facts when changing either runtime or its build options. Regenerate
both SBOM formats with `make sbom`. Run the same verification used by CI with
`python3 tool/check_native_release_sbom.py <target> <archive-or-bundle>`.
Supported target arguments are `windows-x64`, `linux-x64` and `macos`.
System libraries supplied by the OS are represented as prerequisites where
tracked. Embedded third-party code without upstream component metadata or an
inspectable build report remains outside this binary check.

### The dependency graph

For each resolved Dart package, the graph records its dependencies as read from its own
`pubspec.yaml` in the resolved package root and narrowed to the versions pub
actually resolved. That is one CycloneDX `dependencies` entry per component and
the matching SPDX `DEPENDS_ON` relations.

> Until 2026-07-22 the graph was one layer deep: a single entry for the root, 46
> edges over 200 components, and **153 components in no relation at all**.
> `pubspec.lock` is a flat list — it says what is in the build, not who pulled it
> in — so a graph built from it alone cannot answer the question that gets asked
> the morning a CVE lands on a transitive parser: *what reaches this, and can I
> drop it?* It is now 661 edges and nothing is unreferenced;
> `test/sbom_test.dart` fails if a component appears in no relation.

A component whose own manifest we cannot read gets **no `dependencies` entry at
all** rather than an empty one. CycloneDX reads an absent entry as "unknown" and
an empty `dependsOn` as "checked, none" — writing the second where we mean the
first would be the same silent over-claim as a one-layer graph, only quieter.

### Supplier (NTIA minimum element)

Each component names the entity that supplies it, **derived and never invented**:

- a package's declared `repository:` (else `homepage:`) on a forge yields the
  account it is published under — `https://github.com/dart-lang/tools` →
  `dart-lang`; any other URL yields its host — `https://flutter.dev` →
  `flutter.dev`;
- a package with `source: sdk` is supplied by the SDK it ships inside, which is
  what `pubspec.lock` states about it (`flutter_test`, `sky_engine`, … →
  `flutter`);
- a vendored fork takes its upstream project's account;
- a bundled font takes the copyright holder its OFL text names, plus that text's
  own project URL;
- OciDeck itself is `Stichting LibreKAT`.

Supplier identity comes from the build source for native components. A
registry or CDN URL alone leaves the field empty. The inventory retains the
OpenCV source reference for its vendored dependencies.

SPDX carries the name (`Organization: dart-lang`); CycloneDX carries the name
**and** the URL it was derived from, so the derivation is checkable. Whether a
forge account belongs to a company or to one person is not determinable offline,
so all of them are emitted as `Organization:`.

Licences are classified with the exact same logic as the compliance gate
(`tool/license_detect.dart`, shared with `tool/check_licenses.dart`), so the
SBOM and [`LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md) always agree.

> That sentence was not true for the two vendored forks until 2026-07-22: their
> licence was **hardcoded** in the generator, and it was wrong —
> `desktop_multi_window` was listed as MIT while the file on disk is the
> Apache-2.0 text. Nothing is hardcoded now; both forks are classified from their
> own `LICENSE`, like every other component.

A path dependency has no pub archive, so the two forks had **no hash and no
upstream revision** — the only components in the document a verifier could not
check against anything. They now carry the upstream commit they were branched
from and a **tree hash**: SHA-256 over the sorted `<relative path> <sha256>` line
of every file in the vendored directory (dot-files excluded so it is
machine-independent). `make sbom-verify` recomputes it, so an edit inside
`third_party/` that is not committed with a fresh SBOM fails the gate.

## How to (re)generate

The SBOM is **derived, not hand-maintained**. Regenerate it whenever
dependencies change (add/upgrade a package, re-pin a JS bundle, bump the Flutter
version):

```sh
flutter pub get        # ensure the resolved graph + licences are on disk
make sbom              # writes the .cdx.json, .spdx.json and .sbom.md files
git add sbom/          # commit the regenerated files
```

## How it stays current

`make sbom` is deterministic: the component list is stably sorted and the
document identifier is derived from a content hash. The only non-deterministic
field is the creation timestamp.

`make sbom-verify` regenerates the SBOM in memory, normalises out the timestamp
and serial number, and fails if the result differs from the committed files.
This runs:

- inside the test suite ([`test/sbom_test.dart`](../test/sbom_test.dart), which
  also asserts completeness — every `pubspec.lock` package and every manifest
  bundle appears — and format validity), so it is enforced by every `make check`;
- as part of `make check-full`;
- on Pawprint, the nightly Linux suite and candidate suite run the SBOM test.
  The native and web build targets also run `make sbom-verify`. The local
  pre-merge run is a maintainer agreement. See
  [CHECKS.md](CHECKS.md#continuous-integration).

So a dependency change that forgets to refresh the SBOM fails `make check`.

## Proving the bundled JavaScript is unmodified

*Added 2026-07-22.* The offline HTML export inlines about 5.8 MB of third-party
JavaScript, and the first question a reviewer asks about that is fair: **why
should I believe you have not touched 3.5 MB of minified mermaid?**

`make deps-check` alone does not answer it. It compares each file against the
`sha256` in `assets/web_export/MANIFEST.json`, and both live in this repository —
whoever changes one changes the other. That check catches an accident or a
half-finished upgrade, not a deliberate edit.

What does answer it is the `source` URL the manifest records per bundle:

```
dart run tool/check_bundled_js.dart --verify-upstream
```

That refetches every bundle from its upstream URL and compares hashes. As of
2026-07-22 all six are **byte-identical to upstream** — marked, highlight.js,
DOMPurify, mermaid, MathJax and the highlight.js stylesheet.

To check one by hand, without trusting this tool either:

```bash
curl -sL https://cdn.jsdelivr.net/npm/marked@18.0.5/lib/marked.umd.js | shasum -a 256
```

and compare against the `sha256` for that entry in `MANIFEST.json`.

It is **opt-in rather than part of `make deps-check`**, deliberately: it pulls
~6 MB from a CDN, and the daily gate should not fail because someone else's CDN
is down. Run it when you upgrade a bundle, before a release, or whenever you
want the answer for yourself.

## Where it ships

- **Web build** — `make build-web` copies all three files into
  `build/web/sbom/`, so a deployed instance serves them from `/sbom/` on the
  same origin.
- **Packaged Linux builds** carry CycloneDX under
  `share/doc/ocideck/components.cdx.json`. Flatpak also carries its packaging
  inventory. The macOS and Windows bundles link back to the release source.
- **Full releases** carry both machine-readable formats alongside the platform
  downloads. The Forgejo release workflow copies the SBOMs from the exact
  source tag. For independent macOS and Windows channels, both files are
  available from the matching source tag's `sbom/` directory.
- **Local desktop builds** run the freshness gate before building. Local
  distributors can provide `sbom/` alongside their downloads.

## CRA mapping

| CRA item (Annex I, Part II) | Where this is done |
| --- | --- |
| §1 — SBOM in a commonly used, machine-readable format, covering ≥ top-level deps | `sbom/ocideck.cdx.json` (CycloneDX 1.6) + `sbom/ocideck.spdx.json` (SPDX 2.3), covering recorded components and their dependency relations |
| §1 — identify and document components | Generated from `pubspec.lock` / `MANIFEST.json` / `pubspec.yaml`; completeness, graph reachability and supplier presence enforced by `test/sbom_test.dart` |
| §2 — address and remediate vulnerabilities without delay | `make deps-check` queries [OSV](https://osv.dev) for the vendored JS bundles; the CycloneDX SBOM feeds external scanners (Dependency-Track / osv-scanner) for the Dart/Flutter graph |
| Keeping the documentation up to date | `make sbom-verify` staleness gate in the test suite (`make check`); reproducible resolution via the committed `pubspec.lock` (`--enforce-lockfile` is declared in the CI workflows on the Forgejo Actions runner) |

## See also

- [`LICENSE_COMPLIANCE.md`](LICENSE_COMPLIANCE.md) — the open-source licence policy and gate.
- [`../THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) — human-readable component notices.
- [`../SECURITY.md`](../SECURITY.md) — vulnerability reporting and supply-chain hardening.
- [`CHECKS.md`](CHECKS.md) — every automated check, including `make sbom-verify`.
