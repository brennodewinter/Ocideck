# OciDeck — Security Design

> **Status:** current-state description of the security design and its mechanisms · **Status last reviewed:** 2026-11-08 · **Published by:** Stichting LibreKAT

This document describes the security design principles and the concrete
mechanisms that enforce them. Where a mechanism is implemented, the source is
cited so the claim can be checked against the code — the code is the source of
truth. Releases are tagged (see `SECURITY.md`, *Supported versions*), but this
document is not fixed to one — it describes the default branch, and details may
change; the invariants below are enforced by the `make check` /
`make check-full` gate, not just documented. (The Forgejo instance has an
Actions runner. The candidate gate runs `make check-no-coverage` before
tagging; the secret and SAST scans (`scans.yml`, #778) and the static gate run
on manual dispatch, and the time-degrading checks run daily;
`make check` and `make check-full` otherwise remain the committer's local run.
The workflows under `.github/` are reference definitions for a GitHub mirror
and do not execute there. Corrected 2026-11-03: this said the scans ran on
every pull request — that trigger was removed when `make check-full` became
the committer-side gate, and it said no release had ever been tagged.)

## Release publication boundary (2026-11-05)

Each independent channel uses a frozen source SHA; local manifests bind
version, source, controller, channel, run and byte hashes. The journal records
explicit phase transitions and hashes its evidence; a local controller lock
serializes its writer and a remote branch lock is intended to serialize writes
to one public version. The publisher verifies signed evidence and exact-run
provenance, durably stages candidate bytes before tagging, creates a draft
release, reads every selected signed asset back, and only then flips the draft
to public and checks public readback again. The next-version
baseline requires a public, signed channel and matching tags on both remotes.
The macOS, Windows and Debian 13 independent build/consumer routes are
implemented. Every release still needs its own terminal native checks,
candidate installation checks, signatures and externally observed bytes.
A durable publisher-worker hand-off is not implemented.

Workflow CPU declarations are not an enforcement proof: Forgejo Runner
13.2.1 drops CPU fields when merging job-container options. After checking out
the trusted controller, each Docker job binds its own container through two
kernel mount records, the private kernel gateway, Docker inspection and the
current Forgejo task. Only that container may receive the fixed two-CPU
update. The guard requires the expected memory, preserves all other Docker
host configuration, and verifies both the new configuration and the actual
cgroup kernel quota before source or candidate execution. Unknown identity,
an existing different CPU policy, or uncertain readback blocks the job.
The Forgejo token is confined to this guard step and is never sent to Docker.

The publisher checks `origin` and `mirror` tag targets before the public
release flip. An absent mirror tag is copied from the exact annotated origin
tag without force, and an uncertain push is read back; an existing conflicting
tag is never moved. The receipt records the mirror source SHA. Status mode
checks both remotes without Git, journal or lease mutations.

A journal entry at `started` after interruption is ambiguous. An uncertain
remote lock creation or upload may have succeeded despite a local error, and a
remote lock may outlive its controller. Recovery therefore requires a human to
inspect remote lock ownership, public release/assets and journal evidence
before recording cancellation or deleting a lock. The tag can exist with an
incomplete **draft** release, which must be recovered under the same tag; this is not a public release. A public release
currently proves only the selected channel's signed metadata and bytes, not
all operating systems. The local controller can reuse its durable staged
candidate if the original artifact expires, but its child-process and remote
branch lease require native CI and interruption/recovery proof. A detached
publisher worker is not implemented. No release should be declared
complete from local receipts or job success alone. A stopped attempt retains
its original source, controller, journal and evidence; a corrected controller
starts a new operation only after the old workers and dependent jobs are
terminal and its own build claims are released. Tags annotated
`Release-Mode: channels` are rejected by legacy `release_auto.sh --resume`;
only the channel controller may verify or continue them.

The hardening requirements are tracked in
[#2773–#2787](https://pawprint.vigilis.online/LibreKAT/Ocideck/issues):
credential phases; artifact retention and durable storage; runner queue and
capacity; cache context; pinned tools; time and network uncertainty; Apple
signing, Windows and Debian 13 native proof; and web, download and package
channels. These dependencies can fail independently. Release acceptance
requires terminal checks on the exact source and externally observed bytes,
including signature verification and public readback.

## Local consent and browser persistence (2026-11-08)

Extension activation warnings explain applicable outbound-data risks before the
setting changes. Shown, accepted and declined events go to the application log
and the last 200 events to local preferences. These are a user-visible local
journal, not tamper-proof audit evidence or an authorization boundary. Previously
enabled extensions remain enabled; no past consent is invented.

Browser presentation copies are explicit, unencrypted packaged snapshots in
origin storage, bounded to 5 MiB of encoded data in aggregate. They are visible
to that origin’s scripts and users of the profile, subject to browser eviction
and site-data deletion, and are preserved when settings are reset. A disk file
is the safer user-controlled destination. Reopening a copy applies the normal
package import checks. See [PRIVACY.md](PRIVACY.md) and
[FILE_FORMAT.md](FILE_FORMAT.md).

DLP warning/blocking profiles configure the existing local scanner and export
gate while preserving exceptions and country/image settings. Turning off the
presentation privacy scan makes its presentation export policy inactive. The
mandatory document-export scan is independent; a profile is not proof that
all sensitive content has been found.

## Overview

OciDeck runs on the user’s desktop or in a browser tab without a required
application backend. Core editing, rendering and export are local. Configured
features can move data across their own boundaries, including storage,
collaboration, feeds, transcription, meetings, AI and the OciServe learning
extension. Feed polling and progress synchronisation can follow explicit
feature setup. The threat model below describes the controls and residual risk
for the major routes.

### OciServe trust boundary

OciServe login uses the system browser, Authorization Code with PKCE and a
loopback callback. Discovery, token and API endpoints must be HTTPS. Native
requests resolve through `NetGuard`, pin the connection to the validated address,
refuse redirects and bound response sizes; private targets require the explicit
trusted-internal-server switch. Access tokens stay in memory. A rotating refresh
token and at most 100 pending playback snapshots are held in the OS keychain and
are handled separately. Keeping the refresh token is the default, so a learner
signs in once per device; a user who switches it off keeps it for the current
app session only, and a stored `false` written by versions that defaulted to off
is not read as that choice. Logout deletes the token but preserves unsent progress;
a server change is refused while progress still waits. The full local-data reset
is the explicit action that deletes both.

The installation may delegate login to an identity provider on another host.
OciDeck shows that host and waits for explicit acceptance before it requests
discovery metadata from the additional party. Refresh tokens are bound to the
issuer, client and token endpoint that issued them and are never sent to newly
discovered endpoints after a server configuration change.

An organisation can require a stronger or more recent sign-in. OciServe then
answers `401` with an RFC 9470 `insufficient_user_authentication` challenge. A
token refresh cannot satisfy it, because `auth_time` and `acr` stay those of the
original sign-in. OciDeck repeats the request once, after an interactive sign-in
that asks the identity provider for the challenge's `acr_values` and `max_age`.
The challenge comes from the server and is bounded before it reaches the
provider: 2 KiB, at most eight `acr` values of printable ASCII, an age of at most
366 days. The new tokens replace the old ones only after `/me` shows the same
account id and an active membership; a different account in the browser, which
matters on a shared computer, is refused and the existing session stays. Requests
that meet the same challenge share one sign-in, and a second challenge after the
repeat is an error, not a loop. Work the user did not start (progress
synchronisation, images, closing lesson sessions, signing out) never opens a
browser; the challenge is then an error to the caller. A sign-in that finishes
after logout changes nothing.

Authentication is accepted only after the access token succeeds against `/me`
and the returned account has an active membership. Learner routes derive the
participant from that token and OciDeck only permits organisation identifiers
returned by `/me`. Opening a course lesson first creates a short-lived playback
session. OciServe returns its random package password only in that response and
serves a per-session WinZip AES-256 AE-2 package with `private, no-store`.
OciDeck checks the advertised profile, grant digest, HTTP Digest and every local
and central ZIP member header before decrypting in memory. Plaintext, mixed
encryption, ZipCrypto, weaker AES and unknown profiles fail closed. The password
exists only as a local variable while the tab is opened; it never enters the tab
model, keychain, outbox, recovery data or logs. Closing the lesson first removes
its deck and in-memory assets and then asks OciServe to close the expiring
session. The tab remains play-only, so identity and progress cannot be saved or
exported with the deck. A local deadline timer closes the tab and wipes its
in-memory deck and assets at `expires_at`, even when the server never sends
another response. “Play only” and encryption limit casual copying; they
are not DRM. A user controlling their computer can still capture displayed
content.

Formal exams use a separate participant client. It requests only the first
unanswered item, displays the server-supplied option order and binds every answer
to a short-lived challenge, revision and idempotency key. Participant DTOs are
rejected if they contain future questions, correctness, answer models, scoring
or randomisation context. Before transmission, OciDeck places only the answer
mutation (attempt and item identifiers, answer data, challenge, revision and
idempotency key) in the bounded OciServe outbox in the OS keychain. A restart or
network loss therefore replays exactly the same request; acknowledgement removes
it. Question and option text, participant metadata, scores and answer keys never
enter that outbox. OciDeck does no local scoring. It also does not claim
to establish who is behind the keyboard: identity assurance during an exam
requires human supervision organised by the examining institution.

Course images are fetched only for hashes named by that participant's learning
feed, and the account avatar only for the hash returned by `/me`, through the
same authenticated and pinned transport. OciDeck caps encoded course images at
64 MiB and avatars at 5 MiB, accepts PNG, JPEG and WebP only when MIME and magic
bytes agree, verifies the content-addressed SHA-256 hash, and uses the shared
4096-pixel decode cap. A refused image falls back to the course icon or account
initials without making the course itself unavailable.

OciServe keeps its own append-only, tenant-scoped participant access audit.
Successful staff reads and changes carry the authenticated actor, target
participant, action category, purpose, role snapshot and timestamp, without
copying learner field values into the audit row. A required audit write shares
the transaction with the protected operation, so an unrecorded read is not
returned and an unrecorded mutation is rolled back. The learner-facing export
omits internal account and request identifiers and exposes the role rather than
an employee name by default.

On presenter exit OciDeck sends one idempotent absolute snapshot containing the
immutable course-version and lesson identifiers, stable slide anchors, completion
and displayed milliseconds per slide. Answers, scores, notes and slide content
are excluded. Failed snapshots stay encrypted for retry. Displayed time is not
treated as evidence of attention, presence or learning.

## Core principles

1. **File = truth.** Authoring storage stays as close to plain Markdown as
   possible; OciDeck has no opaque editor database. The optional OciServe
   learning service separately retains account, enrolment and playback data.
2. **Zero implicit trust in inputs.** Every deck, asset, and network response is
   treated as untrusted and validated before use.
3. **No egress without consent.** Nothing leaves the machine unless the user
   initiates it; outbound AI in particular is fail-closed (see §7).
4. **Enforced, not just documented.** Security invariants are backed by the local
   `make check` / `make check-full` gates (§2), a compile-time privacy boundary
   (§8), and tests. *(Corrected 2026-07-22: this read "backed by CI gates (§10)".
   §10 is the trusted-internal opt-in and describes no gate, and the CI workflows
   are declared but never executed — the gate is the local one, as the paragraph
   above this list already said.)*

## 1. Web build hardening

The web build is designed to use first-party engines and fonts. Release-bundle
browser probes verify zero third-party startup requests. A remaining exception
is text outside the bundled fonts: Flutter can fetch a fallback font from Google
using `fetch`, governed by `connect-src https:`, not `font-src`. The first-party
goal is therefore not enforced for every Unicode script; strict offline
installations need local font coverage for the scripts their decks use.

- **Strict CSP.** `web/index.html` ships a `Content-Security-Policy` meta tag:
  `default-src 'self'`; `script-src 'self' 'wasm-unsafe-eval'` (no `unsafe-eval`
  / `unsafe-inline`; the wasm token is only for CanvasKit); `style-src 'self'
  'unsafe-inline'` (the Flutter engine injects styles); `img-src`/`media-src`/
  `font-src` first-party plus `data:`/`blob:` only; `connect-src 'self'
  https: wss: blob:`; `object-src 'none'`; `base-uri 'self'`; `form-action 'none'`.
  The matching HTTP CSP adds `frame-ancestors 'none'`; that directive must not
  appear in the meta policy, where browsers ignore it. Control embedding with
  the HTTP header (see
  [`HOSTING.md`](HOSTING.md)).
- **`img-src`/`media-src` block remote deck media by design.** On web there is
  no `net_guard` SSRF check (unlike desktop), so restricting these to
  `'self' data: blob:` is what closes that hole. To allow remote media, add
  `https:` to both directives in `web/index.html`.
- **Deck-relative media resolve against the deck's URL, not the app's.** A deck
  opened over `?deck=`, URL import, or the server-side deck library has no
  local project folder; `resolveDeckAssetUrl` resolves its relative media
  references against the deck file's own URL, same-origin and inside the
  deck's directory — the web counterpart of the desktop project containment,
  so deck content cannot make the app fetch an arbitrary URL. What actually
  loads is then bounded by the CSP above on web and by the pinned
  `guardedNetworkImage`/`NetGuard` path on desktop. This bypasses the
  remote-media switch deliberately: the bytes come from the exact host the
  user pointed the app at, the same trust a file next to the deck on disk
  would get (#2282).
- **`connect-src` accepts `blob:` so the app can read back a dropped file.**
  A file dragged onto the window arrives as a blob URL, and reading its bytes is
  an XHR to that URL — which this directive governs. Without the token the
  browser blocks the read and drag-and-drop fails silently: no deck opens, no
  image lands, no import starts, and nothing is reported. It adds no
  exfiltration surface. A blob URL is local by construction, only this origin
  can mint one, and no byte leaves the machine over it — strictly narrower than
  the `https:` standing beside it. `tool/check_web_hardening.dart` requires the
  token rather than merely tolerating it, so the silent breakage cannot return.
- **`connect-src` accepts `https:` (not `http:`) for user-initiated URL import,
  and that is a one-way write channel, not just a read one.** The scheme is
  restricted to `https:` so a plaintext, only-internally-reachable host stays
  unreachable through it. The browser's CORS policy gates every cross-origin
  *read*, so a non-cooperating host cannot be read back through this — but
  CORS does not stop a `no-cors` POST: such a request is still sent, only the
  response is opaque. That leaves an exfiltration path to any `https:` host,
  accepted deliberately because closing it means removing URL import on web (a
  feature the user asked for and initiates), and because reaching it requires
  script execution in this origin — which `script-src 'self'` without
  `'unsafe-inline'`/`'unsafe-eval'` is what actually prevents. The control here
  is `script-src`, not `connect-src`; the latter only narrows the blast radius
  if the former ever fails. If URL import ever moves behind a fixed set of
  hosts, `connect-src` can name them instead of allowing `https:` wholesale.
- **`connect-src` accepts `wss:` (not `ws:`) for a meeting the user chose.**
  The videocalls module opens one XMPP WebSocket to that deployment. Same
  posture as `https:` for URL import: TLS only, any host the user points at,
  and the browser's origin policy is the gate because a tab cannot pin a
  certificate. Plain `ws:` stays out of the policy; the app itself allows it
  only to a literal loopback address, which a same-origin testbed covers via
  `'self'`. Camera, microphone and display-capture in the companion
  Permissions-Policy are `(self)` — that lifts the blanket ban, and the
  browser still asks before any capture starts (#2544). A two-person call on
  a released web build is not yet the evidence behind this; the policy is
  what the seam needs in order to be tried.
- **`child-src`/`frame-src` allow `blob:`/`data:` for the offscreen
  render/embed WebViews.** On desktop this covers both the Mermaid renderer and
  the video embed. On web the Mermaid renderer no longer needs a WebView — since
  #851 it renders in-page via JS interop — but the video embed still loads its
  player through a `data:` URI iframe, so the exemption stays needed for that
  consumer.
- **`form-action 'none'` is spelled out rather than omitted.** Unlike
  `frame-ancestors`, `form-action` does **not** fall back to `default-src` —
  leaving it out would leave form submission unrestricted even with
  `default-src 'self'`. The app renders into a canvas and submits no HTML
  forms, so nothing legitimate needs it.
- **`Referrer-Policy: no-referrer` ships as a `<meta>` tag** (unlike
  `frame-ancestors`, `no-referrer` *is* honoured from `<meta>`, so it does not
  depend on the static host cooperating). It matters because `connect-src`
  permits `https:`: a URL import fetches a host the user pasted, and without
  this the deck's own URL would travel to that host in the `Referer` header —
  the path of a deck link can itself be the sensitive part. See
  [`HOSTING.md`](HOSTING.md) for the companion HTTP header.
- **Self-hosted engine.** `make build-web` builds with
  `--wasm --web-content-hash --no-deprecated-js-interop
  --no-web-resources-cdn --csp`, so skwasm and the CanvasKit fallback are served
  from the same origin and the bootstrap needs no inline/eval scripts.
- **Bundled fonts.** Roboto and the pinned interface-flag emoji slice are local.
  The startup probes reject external requests. This does not disable Flutter's
  fallback for glyphs absent from the bundled fonts; see the exception above.
- **Hardening verifier.** `tool/check_web_hardening.dart` parses the *built*
  bundle and fails the build if any invariant regresses (CSP strictness,
  self-hosted CanvasKit, bundled font). Wired via `make check-web`.

## 2. Supply-chain integrity

- **Pinned, hashed JS bundles.** Every vendored JS/CSS file
  (`marked`, `highlight.js`, `DOMPurify`, `mermaid`, MathJax/`tex-svg.js`) is
  pinned in `assets/web_export/MANIFEST.json` by exact version, sha256, source
  URL, and license. `tool/check_bundled_js.dart` re-hashes each file against the
  manifest and queries the OSV vulnerability database for the pinned versions;
  `make deps-check` fails on a hash mismatch or a known CVE. An offline variant
  (`--offline`, `make deps-verify-offline`) verifies integrity without network
  and runs as a `build-web` prerequisite.
- **SBOM (EU CRA).** `tool/generate_sbom.dart` emits a Software Bill of Materials
  in CycloneDX 1.6 and SPDX 2.3 (plus a human-readable Markdown view) covering
  all direct/transitive Dart packages, the vendored JS/CSS, plugin forks,
  bundled fonts, and pinned SDKs — the artefact described in the EU Cyber
  Resilience Act (Reg. (EU) 2024/2847, Annex I Part II §1), which we follow as a
  guideline rather than as an obligation. `make sbom-verify`
  is a staleness gate: it fails if dependencies changed without regenerating the
  SBOM, so the CRA artefact can never silently drift.
- **License compliance.** `tool/check_licenses.dart` (`make licenses`) fails if
  any resolved package uses an unrecognised or non-open-source license.
- **Downstream package metadata.** The Homebrew, AUR and WinGet generators
  consume release checksums only after `SHA256SUMS.minisig` verifies against the
  repository's `minisign.pub`. Public downloads and explicitly supplied local
  manifests use the same fail-closed gate; there is no unsigned fallback.
- **Pinned CI versions.** The release workflow pins `actions/checkout`,
  `actions/cache`, `actions/upload-artifact` and `actions/download-artifact` to
  immutable commit SHAs (with their release version alongside for review), and
  pins every container image to an OCI digest. The Action SHAs, one further
  third-party CI Action and the three security scanners are tracked in
  `.github/pinned-ci-versions.json` (`aquasecurity/trivy-action`, plus
  `gitleaks`, `trufflehog` and `semgrep`, which the workflows download by version
  and verify by sha256 against the published manifest);
  `tool/check_pinned_versions.dart` (`make check-pins`) reports when any of them
  falls behind upstream, and `test/pinned_versions_manifest_test.dart` fails the
  suite if the manifest and the workflows disagree or if a workflow carries a
  pin the manifest never listed. *(Extended 2026-07-24, #802: the scanners were
  pinned in #799/#800 but nothing watched them for staleness, and a secret
  scanner that stands still reports green while missing credential shapes
  invented after it.)* Outside the publication boundary some Actions still
  follow their major tag deliberately, so they pick up fixes within that major.
  In `release.yml`, where third-party code handles publishable bytes, the
  commit/digest is immutable and `make check-pins` watches the corresponding
  upstream major ref for movement. The workflows declare least-privilege
  (`persist-credentials: false`) and a reproducible dependency set (`flutter pub
  get --enforce-lockfile`). The Forgejo release lane also rejects a tag that is
  not canonical `v<semver>` or whose version (excluding Flutter's `+build`
  suffix) differs from `pubspec.yaml`, before any build begins.

## 3. Network security (NetGuard + pinned transports)

All outbound connections funnel through `lib/utils/net_guard.dart` and a set of
SSRF-pinned transports.

- **SSRF classification.** `isBlockedHost` / `isBlockedAddress` reject loopback,
  link-local, multicast, `0/8`, `10/8`, `127/8`, `172.16/12`, `192.168/16`,
  `169.254/16` (incl. cloud metadata `169.254.169.254`), CGNAT `100.64/10`, IPv6
  `::`, and ULA `fc00::/7`.
- **IPv4-in-IPv6 unwrapping.** `_embeddedIPv4` re-classifies IPv4-mapped,
  IPv4-compatible, and NAT64 (`64:ff9b::/96`) addresses so tricks like
  `[::ffff:169.254.169.254]` and numeric-encoded hosts (`http://2130706433/`)
  can't slip past.
- **DNS-rebind pinning (resolve-then-pin).** `safeResolve` rejects a host if any
  resolved address is internal and returns the validated addresses; callers pin
  the socket to that address via `NetGuard.connectPinned`, so a DNS rebind
  between the check and the connect cannot redirect the socket to an internal
  IP. Redirects are blocked (`followRedirects = false`) at each call site so a
  3xx can't bypass the host check.

  **Pinning and TLS must be set up together.** Setting
  `HttpClient.connectionFactory` makes that factory solely responsible for TLS:
  the SDK's default path calls `SecureSocket.startConnect` with the
  `badCertificateCallback`, but the factory path takes whatever the factory
  returns, verbatim. Returning a plain `Socket` for an `https` URI therefore
  meant *no TLS at all* — requests went out as readable plaintext, including
  the `Authorization` header, and the server answered "the plain HTTP request
  was sent to HTTPS port". `connectPinned` connects to the pinned address and
  then wraps it itself with `SecureSocket.secure(host: uri.host)`, so the
  certificate is validated against the hostname while the socket stays pinned
  to the vetted address. Any new caller must go through it rather than building
  its own factory.

  This is guarded by `test/tls_through_pinned_socket_test.dart`, which reads
  the first bytes off the wire: TLS starts with a `0x16` handshake record,
  plaintext HTTP starts with the method name. The service tests could not catch
  it, because they all speak `http://127.0.0.1` with `trustedInternal`.
- **Self-signed certificates: pinned, never blanket-accepted.** A self-hosted
  server on your own network often has no certificate from a recognised issuer
  — that is the very population `trustedInternal` exists for. Refusing them
  outright shuts that population out; accepting anything self-signed would
  throw the protection away, because a man-in-the-middle's certificate is
  self-signed too.

  So the exception is per-certificate: `pinnedCertSha256` on the connection's
  config holds the SHA-256 of the DER form, and `NetGuard.pinnedCertCheck`
  accepts that one certificate and nothing else. An empty pin yields a `null`
  callback, which means *no exception at all* — the normal issuer chain
  applies.

  The comparison is on the fingerprint alone, not on name, issuer or validity:
  an attacker chooses all three freely. Only the matching private key can
  produce a matching fingerprint.

  The user confirms it in `CertificateTrustDialog`, which shows the fingerprint
  in full and says what to compare it against — the whole point is that the
  user checks it against what their own server reports. Nothing is confirmed
  automatically, and the dialog only appears when the user asks for it after a
  failed connection test.

  When the server later presents a different certificate, the pin no longer
  matches and the connection fails until the user confirms the new one. That is
  deliberate: a renewal and an attacker are indistinguishable from here, so the
  decision belongs to the person who knows the server.

  All three network sources honour a pin — WebDAV, S3 and git — and each of
  their panels can capture one, through a single shared confirmation step: a
  security decision copied three times is two copies too many.

  `test/cert_pinning_test.dart` runs against a real TLS server with a real
  self-signed certificate (generated per run with `openssl`; it is not in the
  repo, and the suite reports itself skipped when `openssl` is absent). It
  asserts that an unpinned self-signed server is refused, that the matching pin
  goes through, that a *different* pin does not, and that a pinned connection
  still validates the hostname.
- **Per-caller byte caps** (see the Performance guide) reject oversized responses
  both by `Content-Length` pre-check and by streaming cap. On desktop both stages
  bite: an oversized `Content-Length` is refused before reading, and the stream is
  aborted mid-download. On **web**, the pinned `package:http` browser client uses
  a Fetch response stream. URL import now uses `Client.send` for both its direct
  request and its consented proxy fallback, checks `Content-Length` before reading,
  and cancels the stream at the first chunk that exceeds the cap. Its 30-second
  direct and 120-second proxy deadlines cover the complete transfer. A browser
  can still receive one oversized network chunk before Dart rejects it; the cap
  prevents buffering the complete attacker-controlled response in the app.

### Inline audio and video (#3055)

The desktop slide player accepts local files. Direct HTTP(S) audio and video
URLs, including paths resolved alongside a deck opened from a URL, are refused.
The native decoder manages DNS, redirects and manifest subresources itself.
An initial DNS check cannot enforce the desktop egress policy across those
requests. To play this media on desktop, add a local copy to the presentation.
Browser builds keep their existing browser/CSP boundary. Embedded provider
players use the separate, opt-in embed path.

### Links opened in the system browser (#3056)

Slide links open only after a user action. OciDeck checks the initial HTTP(S)
address with NetGuard and resolves it afresh before handing it off. URLs with
embedded credentials are refused. The browser then resolves names and follows
redirects with its own cookies and policy. A public address can therefore lead
to a private destination after handoff, including through a DNS change.

This residual is accepted for explicit browser navigation. A separate HTTP
preflight could make an extra network request to a document-supplied URL,
and the real browser navigation could still receive a different response.
The initial check protects the handoff from direct private addresses and policy
violations. It cannot enforce a network policy inside another application.

## 4. Asset-path containment

Asset references (images, video, CSS) are confined to the project folder by the
functions in `lib/utils/project_path.dart`:

- Absolute paths and `../` escapes are refused on the render/present/export
  paths, so a deck from an untrusted source cannot read files outside its folder.
- `resolveContainedRealPath` / `isRenderPathContained` resolve the **real**
  (symlink-followed) path and refuse a project-internal symlink that points
  outside — a check the lexical `p.isWithin` alone cannot make.
- The distinction between trusted (app-config, e.g. the style-profile logo) and
  editor-permissive resolvers is explicit in the API.
- A Git deck has no local project folder. When saving it, the asset resolver
  accepts in-memory media and files inside OciDeck's staging folder; it checks
  the real path so a staged symlink cannot reach outside. An arbitrary local
  path from repository content is not read into the asset pool.

## 5. HTML export sanitization

The HTML export is defence-in-depth against script injection in deck content:

- Every rendered Markdown block is passed through **DOMPurify** before it touches
  the DOM (`lib/services/marp_html_service.dart`), falling back to text if
  DOMPurify is unavailable.
- The exported file carries its **own** CSP with a per-export random nonce
  (`Random.secure`): `script-src 'nonce-…'`, `object-src 'none'`,
  `base-uri 'none'`, `connect-src 'none'`, `form-action 'none'` — so any inline
  script that survived sanitization still cannot execute, and a locally opened
  export renders without network requests. The CSP denies resource loading by
  default. Images, media and fonts may only load from embedded data URLs. The
  pinned Chromium release checks open both export modes from disk with the
  network disabled and verify that images and diagrams render. The check runs
  on the Windows release candidate and prints its browser version and platform.
- A `</script>` breakout guard neutralises case-insensitive `</script` inside
  inlined payloads, and Mermaid's injected SVG is re-sanitised with DOMPurify's
  SVG profile (Mermaid runs at `securityLevel: strict`, `htmlLabels: false` — its
  HTML labels would ride in a `foreignObject`, exactly what the sanitizers
  remove). That re-sanitisation runs **whatever the outcome**: it used to sit
  behind a `.then()` with an empty `.catch()`, so one unparseable diagram made
  the whole document skip it. An in-app SVG sanitizer
  (`lib/utils/sanitize_svg.dart`) keeps only the elements and attributes that
  `flutter_svg` actually reads, and drops the rest with a log line. That list is
  read off `vector_graphics_compiler` — the parser behind `flutter_svg` — rather
  than guessed, which is what makes an allow-list affordable here: everything it
  refuses, the renderer discarded anyway, so nothing can go missing from a
  diagram without also having been missing before. It replaces a deny-list that
  had grown three separate holes (`<style>`, SMIL `<set attributeName="on…">`,
  semicolon-separated values); `script`, `foreignObject`, event handlers and
  `javascript:`/`data:` URLs now fall outside the list instead of having to be
  enumerated inside it.
- **Embedded images are bounded on both ends.** Which files may be read is
  decided by `resolveSlideAssetPath` in `ExportService` (project containment —
  the HTML builder itself never touches the filesystem), so a deck from an
  untrusted source cannot pull `/etc/passwd` into an export that then leaves the
  machine. What is written is decided by
  `lib/services/html_image_embedder.dart`: a decode-bomb cap
  (`kMaxImageDecodeDimension`), a re-encode that also **strips EXIF** (raw bytes
  would carry a photo's GPS location and camera serial to every recipient), and
  a `data:image/…` URI — already allowed by the export CSP's `img-src`, so no
  directive had to be widened. In the browser, the placeholder-to-URI swap only
  accepts a value from the export's own list that starts with `data:image/`; the
  index it reads comes from the document and is treated as untrusted.

## 6. Input validation

- **Structural Markdown pre-flight.** `lib/services/markdown_validator.dart`
  validates front-matter keys against a whitelist, TLP values, comment
  directives, HTML-comment and fence balance, unclosed images/`<video>`/`<audio>`,
  table separators, and embedded chart/cockpit JSON — flagging content that the
  parser would otherwise silently drop.
- **Image content validation.** `ImageService.imageMimeFromBytes` sniffs
  PNG/JPEG/GIF/BMP/WebP by signature bytes, not by file extension. SVG has no
  fixed signature, so it is accepted only with an `.svg` name and a complete,
  size-bounded XML parse; the same renderer-derived allow-list used for Mermaid
  strips scripts, event handlers, animation and external URLs before the bytes
  enter a deck or Library. A base64 PNG embedded by Inkscape/LibreOffice is the
  sole `data:` exception: its signature, decoded size (at most 8 MiB) and pixel
  dimensions (at most 8192 per edge) are validated first. Other `data:` payloads
  remain blocked. Import is size-capped (64 MiB image / 1 GiB media).

### 6.1 The one non-memory-safe surface

*Added 2026-07-22 (QA.05 of the light-weight attestation).* Dart is memory-safe,
which makes this an easy box to tick and a wrong one. One dependency is not:
`opencv_core` pulls in `dartcv`, which is C++, and it is the layer that decodes
**untrusted image data** — the exact place where a malformed file becomes a
memory-safety bug rather than an exception.

**How wide the surface is.** One file: `lib/services/privacy/image_face_scan_io.dart`
is the only place in `lib/` that imports it. It runs when a deck containing
images is open, on bytes that came from that deck.

**What stands in front of it**, in order, all before `cv.imdecode` sees anything:

1. **A byte cap** — `kFaceScanMaxBytes`, 24 MiB.
2. **A pixel cap read from the header alone** — `faceScanDimensionsWithinBudget`
   uses the `image` package's `startDecode`, which reads the PNG IHDR or the JPEG
   SOF and converts no pixel. The cap is 40 megapixels. This exists because the
   byte cap cannot replace it: a flat 30000 × 30000 PNG is under a megabyte on
   disk and 2.7 GB once decoded, and that allocation happens outside the Dart
   heap, where a `try` does not reach it.
3. **Fail-closed on an unreadable header.** If the dimensions cannot be read, the
   answer is no. Letting an unparseable header through "just in case" would admit
   precisely the input this gate exists for, since the attacker picks the header.
4. **An empty-matrix check after decode**, because an unknown format returns an
   empty `Mat` rather than throwing, and that must not read as "zero faces".

**What the gate does *not* do, measured rather than assumed** (2026-07-22, and
now asserted in `test/image_face_scan_test.dart`):

- **Truncated files never reach the decoder**, in either format. Cutting a real
  PNG or JPEG at 8, 32, 64, 512 or 4096 bytes fails the header gate every time —
  well past the point where the dimensions themselves are present.
- **A corrupted PNG never reaches the decoder either**, because PNG carries a CRC
  per chunk and a mandatory IEND; even corrupting only the last hundred bytes is
  refused.
- **A corrupted JPEG does reach it.** JPEG carries its dimensions in the SOF
  marker with no checksum, so a JPEG with a mangled image field is, to this gate,
  an ordinary picture. Those bytes go into C++.

That last line is the honest shape of the mitigation: **the gate bounds
allocation, not content.** What catches content is the `try` around the decode
plus the contract that a broken image reports *unreadable* rather than *zero
faces* — "we could not look here" and "we looked and found nothing" are different
statements, and the privacy warning depends on the difference.

**When the native layer is absent or broken**, `isSupported` says so and every
image reports unreadable. That is deliberate: an early version let every call
fall into the error path and cheerfully report zero faces on a machine where the
library had never loaded.

**What is not covered, plainly.** There is no fuzzing corpus and no
property-based campaign against the decode path; the tests above are hand-picked
malformed inputs, not a search. `make check` runs them without the native library
(dartcv4 2.x's native layer does not load under `flutter test`), in which case
they assert the contract rather than exercise C++. The run that proves the JPEG
path against real C++ is the integration test
(`integration_test/native_face_scan_test.dart`), which drives the app on a real
desktop platform in CI, where the native assets load. A crash inside `dartcv`
takes the process down, and nothing here would catch it.

## 7. AI egress control

The optional AI assistant is fail-closed and is the most security-sensitive
subsystem, so it has a dedicated gate.

- **Modes** (`lib/models/ai_settings.dart`): `none` (default — everything off),
  `local` (loopback literal only, pinned directly), `selfHosted` (a user host
  marked `trustedInternal`), and `cloud` (a public endpoint).
- **Pure gate.** `AiSecurityGate.evaluate` (`lib/services/ai_security_gate.dart`)
  is an I/O-free decision run before **every** request by `AiClientService`; a
  denied request throws without touching the network. Cloud requires **both** the
  general outbound-privacy consent **and** a per-destination confirmation, and is
  **blocked entirely on the web build**. Self-hosted requires the explicit
  `trustedInternal` opt-in; local is restricted to a verified loopback address.
- **Key storage.** The optional AI API key is held in the OS keychain
  (`SecretStore`), keyed on the normalised base URL — never in plain config.
- **System guardrail.** Requests carry a system guardrail prompt and send only
  the caller-supplied field/context (e.g. one image for alt-text, one finding for
  a suggestion), not the whole deck.
- A stricter privacy projection, `PrivacyProjection.forExternalProcessing`
  (which ignores per-slide disposition and redacts everything the scanner finds),
  exists in the privacy layer as a reusable primitive for external hand-off.
- **The draft marking survives the file boundary.** An AI-drafted field is
  marked on the slide (`Slide.aiAssistedFields`, `<!-- ocideck_ai_assisted -->`)
  and blocks sealing until a human clears it. `ExportDocumentMetadata` counts
  those markers and declares them in every PDF, PPTX and HTML export — in the
  document properties, in the filename (`-ai-concept`), and as a banner in the
  HTML. Export itself is *not* blocked: sealing is an attestation, sending a
  draft to a reviewer is not, and a blocked export pushes people to screenshots.
  The declaration also survives the privacy projection, so the **redacted**
  copy — the one with the widest distribution — keeps it
  (`test/ai_assist_marker_test.dart`).

## 8. Privacy protection (OciWacht)

`lib/services/privacy/` implements the privacy scanner and the redaction/audience
model.

- **Rule families.** Contact data (`email`, `phone`, `address`/`postcode`,
  `name`), financial (`iban`, checksum-validated), Dutch `bsn` (11-proof +
  context), secrets (vendor tokens, private keys, JWTs, plaintext passwords),
  national identifiers for 13 EU member states plus two UK ones (15 rules in
  total), GDPR Art. 9 special-category keywords (three of which — ethnic origin, political opinion, sexual orientation — ship **off by default**; see PRIVACY.md), and
  structural leaks (user paths, tokens-in-URLs, `mailto:`/`data:` URIs).
- **Deliberately non-NER names.** Name detection only fires behind a
  salutation/label (`dhr.`/`mevr.`/`naam:`) and stays a *possible* finding — a
  bare capitalised word is intentionally not flagged.
- **False-positive engineering.** Checksums, placeholder/allowlist registries,
  own-identity suppression, and masked samples in findings (never the raw value).
- **Redaction as a value transform.** `PrivacyProjection` replaces sensitive
  content with a **fixed-width** block token (not the original length, to prevent
  reconstruction) *before* the deck reaches any surface; manual `[[…]]` markers
  always redact.
- **Type-enforced boundary.** Only `PrivacyProjection` can construct an
  `AudienceDeck` (private constructor). `tool/check_audience_boundary.dart` fails the
  build if a registered receiving surface accepts a raw `Deck`/`List<Slide>`
  instead of an `AudienceDeck` — the privacy boundary is enforced at compile
  time, not by convention. *(Widened 2026-07-22: the gate used to name four
  entry points, so a fifth output channel was invisible to it. It now finds
  candidates itself — any function that pairs slide content with an artefact
  primitive — and refuses to pass until each one is classified as an audience
  surface or as deliberately source-faithful. It does not decide which; a
  `.ocideck` package must carry the source verbatim and a PDF must not, and no
  static rule derives that difference. Forcing the question to be answered is
  the guarantee.)*
- **Document recipient-export gate.** `writeDocumentExport` evaluates the
  configured `PrivacyExportPolicy` against the source scan summary before
  building bytes for any of its seven formats. The document editor explains a
  hard block or requires explicit acknowledgement of a warning before choosing
  a destination. This export scan runs even when editor privacy checks are off.
  The same summary is checked for full and redacted profiles;
  saving the byte-faithful source is a separate action.

## 9. Classification, integrity & secure storage

- **TLP classification gate.** `ClassificationEnforcementPolicy.evaluate`
  (`lib/services/classification_enforcement_policy.dart`) is a fail-closed export
  gate with a release ceiling, a required floor, and an optional
  "block unclassified" rule; it runs on `ExportService.export` and the shell's
  package and audit-dossier actions. The latter two require the deck's own TLP
  to satisfy classification and floor rules, then check the strongest TLP across
  deck and slides against the ceiling before reading any asset or evidence.
- **Classification watermark.** When enabled, the TLP level is stamped onto
  rasterized PDF/PPTX output (`SlideRasterizer`) and rendered as a banner in HTML
  export.
- **Document integrity seal.** `lib/services/document_integrity.dart` computes a
  **SHA-512** over the **bytes of the deck's `.md` file** and records it beside
  that file in `<name>.seal.json`, together with the visible signature
  (`services/seal_codec.dart`, FILE_FORMAT §6.6). `verify()` reports `intact` /
  `changed` / `notVerifiable` — tamper-evidence, not tamper-proofing: there is
  no signing key, so anyone who can rewrite the `.md` can rewrite the sidecar
  too. What the design does buy is **reproducibility by a third party**:
  `sha512sum rapport.md` reproduces the value with no OciDeck and no
  specification to replay, because there is no normalisation step at all
  (*changed 2026-07-22: the hash used to cover the output of OciDeck's own
  serialiser, which nobody outside the app could recompute and which any later
  change to that serialiser would silently invalidate*). The consequence is
  strictness — any byte change breaks the seal, including a format-version bump
  — which is why a finalised deck is read-only and OciDeck never rewrites one on
  its own. A seal made before 0.1.0 keeps its old form (`canonical-v1`) rather
  than being re-issued, so an RFC 3161 token over that hash stays meaningful.
  `verifyRedactedDerivative()` reconciles a redacted export against its sealed
  source via the redaction manifest so a legitimate redaction is not a false
  alarm.

  The seal's reach narrowed in the same step: the visible signature moved out of
  the `.md` and is no longer inside the hash. It now sits next to the hash
  rather than under it — the hash proves the *report* is unchanged, and the
  attestation beside it is worth what its delivery channel is worth.

  `MiauwComplianceAnalyzer` calls `verify()` for EIS 1.1; it previously scored
  the requirement as met whenever a hash was merely *present*, so a tampered
  report reported itself as compliant (*fixed 2026-07-22*).

  Related audit-value tooling exists for the pentest module: RFC 3161 timestamp
  tokens (`rfc3161_timestamp.dart`), evidence hashing
  (`evidence_hash_service.dart`), and an audit dossier (`audit_dossier.dart`).
  The timestamp handling is deliberately shallow:
  `timeStampImprintMatchesHash` compares the token's message imprint with the
  seal hash and stops there — no CMS signature, no certificate, no chain. It
  shows that *this* token was issued over *this* hash, not that a trustworthy
  authority issued it, and `genTime` is therefore a claim rather than a checked
  fact. Calling it a "trusted timestamp" overstated that; *corrected 2026-07-21,
  function renamed to say so 2026-07-22*.

  The request carries a random nonce, which the TSA must echo back; that echo
  binds one request to one token and defeats replay of an older token for the
  same imprint. **Since 2026-07-22 that echo is checked on import** (#563): the
  nonce of the outstanding request is kept in `<name>.seal.json`, so a token that
  shares the imprint but answers a *different* request is refused. Before that
  only someone holding both files could see it.
  The limit that remains: with no request outstanding there is nothing to compare
  against, so a token that arrives from elsewhere — shipped with a deck, or made
  on another machine — is judged on its imprint alone.
  What is still not built is CMS and certificate-chain verification, and that
  stands: it would mean X.509 path validation against a bundled trust anchor
  list — a new dependency with SBOM and licence consequences, plus reference data
  that ages — in an application that makes no network connection and promises
  tamper-evidence, not tamper-proofing.
- **Encrypted packages.** `.ocideck` packages can be encrypted
  (`lib/utils/zip_encryption.dart`, wired into `FileService`); an encrypted
  package cannot be opened without its password. The password probe and every
  extracted member share the package's output-byte ceiling. On web, ZIP
  DEFLATE uses the archive inflater with OciDeck's capped output directly;
  `archive` (still in 4.6) otherwise inflates into an unbounded intermediate
  buffer before invoking a caller-supplied output stream. That direct path, also
  used by every presentation and document import, skips archive's own entry
  checks, so `writeArchiveEntryCapped` (`lib/utils/archive_limits.dart`) checks
  itself that the deflate stream reached its final block and that the output has
  the size and CRC-32 the central directory promises. Every other `ZipDecoder`
  on untrusted input runs with `verify: true, throwOnError: true`: since 4.6
  archive is silent about damaged data by default and would hand back a cut or
  corrupted member as if it were whole. AES authentication is checked before
  decompression. A member whose declared size is false still stops at the
  actual output limit. Encryption covers member contents, not the central
  directory, so every member of a package, audit dossier or download bundle
  carries one fixed time (`neutralZipTime`): archive 4.6 would otherwise write
  the local DOS time beside the exact UTC instant, giving away the export
  moment and the maker's UTC offset without the password.
- **Atomic writes.** All persistence uses `writeStringAtomic`/`writeBytesAtomic`
  (`lib/utils/atomic_file.dart`) — write-to-temp-then-rename — so a crash never
  truncates a file. A `check_conventions` ratchet forbids raw
  `writeAsString`/`writeAsBytes` anywhere else.
- **Secret storage.** WebDAV/Nextcloud passwords, the S3 secret access key, the
  AI API key, and the git personal-access token live in the OS keychain via
  AppFoundation's fail-closed `secret_storage` adapter over
  `flutter_secure_storage` (`lib/services/secret_store.dart`), keyed per
  server/account. OciDeck's facade keeps the product-specific key catalogue and
  the macOS login-keychain configuration; the shared adapter never falls back
  to memory or browser storage. Only the secret goes there — URLs, usernames and the S3
  **access key ID** stay in the prefs domain. The git token leaves the keychain
  for the lifetime of a `git` subprocess, passed via `GIT_CONFIG_*` so it reaches
  neither argv, nor the remote URL, nor `.git/config`
  (`lib/services/git/native_git_mirror_io.dart`).
- **Linux runtime directory.** Single-instance forwarding requires a canonical
  directory owned by the current uid with mode `0700`. Its fixed
  `/usr/bin/stat -Lc %u:%a -- /proc/self <resolved-directory>` invocation reads
  numeric metadata without user/group-name lookup, a shell or an inherited
  environment. Exit and both output streams share a one-second deadline;
  failure leaves forwarding disabled. Semgrep permits only that exact
  `Process.start` argument shape. Positive and negative fixtures in
  `semgrep/ocideck.dart`, run by `make sast`, keep other executables, formats,
  arguments, shell options and environments blocked (#3068).
- **Git working copies.** A native clone (`git_clone/<storageSlug>/`), a draft
  mirror (`git_mirror/<storageSlug>/`) and the pending-commit outbox hold full
  deck content under app-support. They are **not** encrypted and — unlike
  recovery snapshots — have **no** expiry, since a working copy is meant to
  survive between sessions.
- **Recovery snapshots** are written atomically to a per-user app-support
  directory, are **not** encrypted (they inherit OS user-account file
  protections), and are pruned after 7 days.
- **Log files** (`logs/ocideck.log`, `ocideck.1.log`, `beamer.log`,
  `beamer.1.log` on desktop) hold diagnostic records — operation names,
  sanitised errors, session versions; no deck content — capped at 1 MiB each
  and wiped by the *reset to initial state* button. A leftover
  `ocideck.sessie` marker flags a previous session that did not end cleanly.
  See §14.

## 10. Trusted-internal opt-in

WebDAV/Nextcloud, S3, git, and self-hosted AI each expose an explicit
`trustedInternal` flag — for S3 it is what makes a MinIO box on the LAN usable. Only when the user sets it does
`NetGuard.safeResolveTrusted(host, allowPrivate: true)` relax the private-range
block (still resolving and pinning), and only then is plain `http` accepted for
that user-configured host (so a token isn't sent in the clear on a TLS-less
internal box). Deck-supplied URLs never reach this relaxed path.

**The native git path gets the same guarantees by a different mechanism.**
`clone`/`fetch`/`push` run in a `git` subprocess, so there is no socket of ours
to pin. Instead `native_git_mirror_io.dart` imposes the outcome: the approved
address is bound to the hostname with `http.curloptResolve` (TLS still validates
the name), redirects are refused with `http.followRedirects=false` — the token
rides along as `http.extraHeader`, and headers follow redirects — and the same
`https`-unless-trusted-internal rule applies. `file://` is exempt as it never
reaches the network; other schemes are refused. Verified in
`test/git_network_guard_test.dart`, which also checks that `git` honours the pin
rather than assuming it.

The native runner requires Git 2.37 or newer, when `http.curloptResolve` became
available. It resolves `git` from absolute `PATH` entries and passes an absolute
executable path; relative entries cannot select a program from a deck's working
copy or reach Git's helpers. `GIT_ALLOW_PROTOCOL` defaults to an empty set even
for local commands: partial clones may fetch absent blobs during `show`, `switch`,
or `merge`. Those commands permit the configured scheme only after the same
network guard and pin have succeeded. If the guard is unavailable, cached local
content remains usable without opening a transport.
An existing partial clone is also rejected if it has any remote besides the
configured `origin`: Git may try another promisor remote when the first lacks a
blob, and that second destination has no approved address or redirect policy.

A pinned certificate is translated the same way. Git has no notion of a
certificate fingerprint — only a CA file — so `native_git_mirror_io.dart` fetches
the certificate at the pinned address, compares the SHA-256 itself, and only then
writes it out and points `http.sslCAInfo` at it. The decision stays on our side:
git never sees anything that was not first checked against the recorded
fingerprint. `http.sslVerify` is deliberately **not** disabled — that would drop
chain *and* hostname validation and make the pin meaningless; with a CA file git
keeps validating normally and this one certificate is simply a valid anchor.
Because `badCertificateCallback` on the REST path only fires when normal
validation fails, a pin means "trust this certificate *as well*", not "trust only
this one" — the native path matches that.

On **Windows** this needs one more turn of the key. Git for Windows defaults to
the *schannel* TLS backend, which ignores `http.sslCAInfo` outright — the
installer even unsets it, to avoid overriding the Windows certificate store. Left
alone, the pin would be a paper measure there: git would validate the
self-signed certificate against the system store instead of our anchor. So on the
pinned path only, `native_git_mirror_io.dart` also sets `http.sslBackend=openssl`
(`pinnedCertBackendConfig`), which validates against exactly the CA file we
supply — the behaviour already proven on macOS/Linux. It is scoped to the pinned
connection: a public-CA server sets no `sslCAInfo`, keeps schannel and the Windows
store (including any corporate root), and is unaffected. The host-pin
(`http.curloptResolve`) and redirect refusal are libcurl/git-level and
backend-independent, so they hold on every platform without this. Both pins are
exercised on the windows-2022 CI runner (`test/git_native_cert_pin_test.dart`,
`test/git_network_guard_test.dart`), not assumed.

## 11. Offline reference data (MIAUW pentest module)

The opt-in "Informatieveiligheid" (pentest reporting) module keeps all reference
data local:

- **Offline CWE catalog.** A curated in-repo floor plus the full MITRE CWE list
  bundled as an asset (`assets/cwe/cwe_full.json`, generated offline by
  `tool/build_cwe_catalog.dart`) — no runtime network; entries link back to
  cwe.mitre.org.
- **Local CVE database (desktop).** Built into the app-support directory from a
  GitHub bulk-release archive via an SSRF-hardened transport that re-resolves and
  re-pins the socket on every redirect hop (max 5, https-only). Live CVE lookups
  use the 2 MiB-capped `PinnedCveTransport`.

The release tooling does contact the public OWASP Git repositories to validate
and regenerate these bundled catalogues. That is a maintainer action, not an app
runtime path: `check_owasp_catalog_sources.dart` resolves stable and development
refs to immutable commit SHAs and checks their source layout and licence before
a release. The shipped application still performs no OWASP catalogue download,
background update or first-use fetch; its stable offline floor remains complete.

## 12. Cryptography in one table

*Added 2026-07-22.* Every algorithm below was already documented somewhere — in
[`FILE_FORMAT.md`](FILE_FORMAT.md) §7.1, in §9 and §10 above, or only in a source
comment. Spread out like that, the two questions a reviewer actually asks ("what
is used where" and "what does it not protect") could not be answered without
reading four files. This table is the single answer; each row cites where it
lives so it stays checkable.

| Algorithm | Size | Where | What it protects | What it does **not** protect | Rotation |
| --- | --- | --- | --- | --- | --- |
| **AES-256**, WinZip AE-1 | 256-bit key | `.ocideck` package export/import (`ZipEncoder(password:)`, `lib/utils/zip_encryption.dart`) | The **contents** of every file in the package | **File names and structure** — the central directory is not encrypted, so a chart's data file still names its chart. Nor does it authenticate the archive as a whole | Re-export with a new passphrase; there is no re-key of an existing package |
| **AES-256**, WinZip AE-2 | 256-bit key | Short-lived OciServe lesson sessions (`lib/utils/zip_encryption.dart`, `ociserve_gateway.dart`) | Every lesson-package member in transit and until local in-memory decryption | File names remain visible; presentation, screenshots and a compromised endpoint remain outside this boundary | New random password and ciphertext for every playback session; the server session expires and is closed on tab end |
| **PBKDF2-HMAC-SHA1** | 1000 iterations | Key derivation for the above, inside `package:archive` | Turns a passphrase into the AES key | Nothing, on its own. 1000 iterations is low by any modern standard, and it is **fixed by the WinZip AES specification** — not reachable from OciDeck at any price. A short passphrase is the weak link, which is why the export dialog shows an entropy meter and offers a generator | n/a |
| **HMAC-SHA1, truncated to 80 bits** | 10 bytes | The AE-1 authentication tag, verified on decrypt | That the ciphertext was not altered | 80 bits is the format's choice, not ours; it is an integrity tag, not a document signature | n/a |
| **SHA-512** | 512-bit | The document seal (`lib/services/document_integrity.dart`), and the imprint in an RFC 3161 request (`rfc3161_timestamp.dart`) | **Tamper-evidence**: a sealed deck that changed reports `changed` | Tamper-*proofing*. Anyone who edits the deck can recompute the seal — it proves change, not authorship. See §9 | Recomputed on every finalise |
| **SHA-256** | 256-bit | Certificate pinning (`NetGuard.pinnedCertCheck`, over the certificate's DER form); git asset-pool filenames (`asset_pool.dart`); evidence hashes; the SBOM's component hashes | That you are talking to the machine you confirmed, and that two files are the same file | A pin means "trust this certificate **as well**", not "only this one" — see §10. A renewed certificate looks exactly like an attacker from here, which is why re-confirmation is a human step | The user re-confirms the fingerprint when the server's certificate changes |
| **SHA-256, salted commitment** | 128-bit salt per redaction | Redaction manifest (`privacy/redaction_manifest_service.dart`): `sha256(salt ‖ 0x00 ‖ value)` | Lets an author prove afterwards what a single redaction hid, **without** revealing the others (selective disclosure) | It is a commitment, not encryption. The salt is what stops a nine-digit value being brute-forced back in seconds, so the copy that travels with a redacted export carries **no** salts (`RedactionManifest.withoutSalts`) | A new salt per redaction, per build of the manifest |
| **SHA-1** | 160-bit | Evidence hashing, **alongside** SHA-256 (`evidence_hash_service.dart`) | Nothing that SHA-256 does not already do | It is present because the **MIAUW methodology prescribes SHA-1** in its evidence tables, and a report that omits it does not meet the method. It is never used alone and never used for a security decision | n/a |
| **MD5** | 128-bit | Duplicate-image detection (`image_dedup_service.dart`) | Nothing — this is **not a cryptographic use.** It groups byte-identical images in one session so the UI can offer to deduplicate them | Everything. The comparison is ephemeral, never written to a durable name, and an attacker who collides it achieves nothing but a wrong grouping in their own deck. Recorded as decision D1 in [`design/GIT_STORAGE.md`](design/GIT_STORAGE.md) §14 | n/a |
| **CSPRNG** (`Random.secure`) | 128-bit nonce; 128-bit salt; 32/256-char passphrase | The per-export CSP nonce (`marp_html_service.dart`), redaction salts, the passphrase generator (`utils/password_generator.dart`) | The nonce is what makes the HTML export's CSP meaningful: only scripts we emitted carry it, so injected inline script cannot execute | A nonce is per export, not per session — two exports of the same deck differ here, which is intended | New value per export / per redaction / per generated passphrase |

**A generated passphrase is ASCII, and that is not an accident.**
`passwordAlphabet` in `utils/password_generator.dart` is printable ASCII without
quotes, backslash or space. Section 7.1 of [`FILE_FORMAT.md`](FILE_FORMAT.md)
explains why a hand-typed non-ASCII passphrase is a problem for the ZIP format
itself; a generated one never runs into it.

### `DocumentSignature` contains no cryptography

Worth its own heading, because the class name sends every reader down the wrong
path. `DocumentSignature` (`lib/models/document_signature.dart`) is a **visual
sign-off block**: a name, a role, a certification, a date, a statement, a typed
name, and optionally a path to an image of a handwritten signature. That is all
of it. There is no key, no certificate, no signing operation, and nothing in it
can be verified by anyone.

What it *does* have is a relationship with the seal: when a deck is finalised,
the signature block is folded into the SHA-512 seal over the canonical content
(§9), so altering the signed statement afterwards makes the seal report
`changed`. That is tamper-evidence over the block, which is a genuinely useful
property and a different one from a digital signature. Nobody can tell from the
document *who* sealed it.

If a report needs a signature in the legal sense, it needs something this project
does not implement, and the RFC 3161 timestamp support is not it either — that
proves *when* a hash existed, and only as far as the token's message imprint,
since the TSA's own CMS signature is deliberately not verified (§9).

**Decided 2026-07-22: real signing (Ed25519 or PKI) is not going to be built
alongside it.** The question was raised properly — an unkeyed hash over a name
looks like a signature and is not one — so it deserves an answer rather than
silence.

A signature that a third party can check needs a trust anchor, and that anchor
is a party in the critical path. This project's third core value puts it plainly:
no closed or foreign platform where the user must depend on it. A self-signed
key avoids the CA and proves correspondingly little — it shows two documents came
from the same keypair, not who holds it, which is roughly what the seal already
shows. Between those two, neither is worth the key management, the new
dependency, and above all the *promise*: the moment the interface shows a
signature, a reader stops looking for the caveat.

There is also a route that already works. Whoever needs a legally meaningful
signature signs the **exported PDF** with eIDAS tooling — a signing certificate,
a smart card, a qualified provider — outside this application, where the trust
already lives. OciDeck's job there is to produce a stable document and a seal
over it, and it does.

This would be revisited if signing arrived without a new trust party in the
critical path: an OS-held key the user already has and already trusts (a
platform signing API), or a format the user's own organisation verifies. Not
because the cryptography got easier — it is easy already — but because the
sovereignty cost is the reason, and only that cost changing changes the answer.

### Viewing signed PDF/PDF-A evidence

The evidence reader does not change that boundary. It accepts only a bounded
local byte source (PDF magic bytes, at most 64 MiB), resolves project files with
real-path/symlink containment and renders them on-device. A packaged PDF remains
byte-identical. OciServe evidence is fetched only after the server reports the
upload as `clean`; it is not written to the deck or a shared application cache.
The native PDFium parser is nevertheless an untrusted-document boundary and
must stay current through the dependency/SBOM process.

A visible signature panel or appearance in a PDF is document content, not a
successful verification. The interface therefore says explicitly that OciDeck
does not validate PDF/A conformance, the CMS signature, certificate chain,
revocation or signer identity, and it never shows a trusted/valid badge.

## 13. Key management

*Added 2026-07-22.* Four kinds of secret existed. None of them was a key OciDeck
generates and keeps for itself; every one was either the user's, or the operating
system's, or thrown away after a single use. *Amended 2026-10-03:* there is now a
fifth, the **editorial key** of a form organiser, and it is the one exception —
OciDeck generates it, because a sealed submission can only be opened with a key
that was made before anyone sealed to it.

| Secret | Held by | Reachable by | If it is compromised |
| --- | --- | --- | --- |
| **Editorial key** — the `age` identity that opens sealed form submissions and the Ed25519 seed that signs form bundles (`docs/design/FORM_INTAKE.md` §5.9) | The OS keychain, via `SecretStore`, under `form_editorial_key`, as one JSON text (identity, seed, creation day, whether the recovery key was typed back). Created in a visible step, never silently. Never overwritten: a keychain that cannot be read is not an empty one, and an unreadable stored text is not room for a new key. The same two secrets exist once more as the **recovery key** the user is asked to write down — OciDeck does not keep that text anywhere, it is derived from the key on request | The app, and anything else running as that OS user with keychain access; the user, if they export the age key file (written `0600`) or show the recovery key | **Whoever holds it opens every submission sealed to it and can sign a bundle in the organisers' name.** There is no revocation list. What the format allows is a new bundle with other keys and a higher sequence number (FORM_INTAKE.md §5.1; publishing one is not built yet); a respondent who holds the old bundle keeps sealing to it until it expires or they fetch the new one. Submissions already sealed to a compromised key stay readable to whoever holds it. **Losing it** loses every submission not yet fetched — a blind server cannot help — which is why the recovery key exists and why publishing waits for it to have been typed back (§7.6) |
| **Package passphrase** | Nobody but the user. It is never stored, never cached, and never written to preferences or the keychain — it exists in memory for the duration of one export or one open | The user, and whoever they give the package to | Every copy of that package that was ever handed out is readable. There is no revocation and no re-key: re-export with a new passphrase and treat the old package as public |
| **Storage credentials** — WebDAV/Nextcloud app password, S3 **secret** access key, git personal-access token, AI API key | The OS keychain, via `SecretStore` (`flutter_secure_storage`), keyed per server plus identity: `webdav_pw::…`, `s3_secret::…`, `git_pat::…`, `ai_api_key::…` | The app, and anything else running as that OS user with keychain access | Revoke it at the server, not here. Removing the connection in OciDeck rewrites preferences and **does not** delete the git working copy, mirror or outbox — see `SECURITY.md`, *Crash-recovery snapshots*. The git token additionally leaves the keychain for the lifetime of each `git` subprocess (§10) |
| **Pinned certificate fingerprint** (SHA-256) | Preferences, in the clear — `pinnedCertSha256` on `S3Settings` / `WebdavSettings` | Anyone who can read the preferences file | It is not a secret; publishing it costs nothing. The risk runs the other way: an attacker who can *write* preferences can pin their own certificate, so the integrity of that file is what matters, not its confidentiality |
| **Per-export CSP nonce and per-redaction salt** | Nowhere. Generated, used once, discarded — except that redaction salts are kept in the author's own manifest so a redaction can be proved later | The author, and the export they produced | A leaked salt lets someone brute-force that one redacted value. That is why the manifest that travels with a redacted export is the salt-free one |

Two things this table deliberately does not claim. The keychain is as strong as
the OS account it lives in: an attacker who is already that user does not need to
break it. And the S3 **access key ID** is stored in preferences in the clear —
it is an identifier, not a password, but it names the account to anyone who reads
that file.

## 14. What is logged

*Added 2026-07-22. Corrected 2026-11-03: this section claimed OciDeck writes
no log file — true until the desktop diagnostics of 0.7.5 (#2618), stale
since.*

**Where it goes.** Everything routes through `logError` / `logWarning` in
`lib/utils/log.dart`, which calls `dart:developer`'s logging stream **and** a
`LogSink`. On a desktop build that sink is a local log file:
`<app-support>/logs/ocideck.log`, plus `beamer.log` for the presenter window,
which runs in its own engine and would otherwise rotate the same file. On web
there is no sink — a browser build writes no file. A `check_conventions`
ratchet forbids raw `print()` anywhere in `lib/`, so this is the only route.

**Ceiling and rotation.** A flight recorder, not an archive: each name keeps at
most two files of 1 MiB — `ocideck.log` and, after one rotation,
`ocideck.1.log`. Anything older is overwritten; there is no retention period
and no audit trail, and this section does not promise one — the cap and the
delete button are the behaviour. Lines up to the first frame are written
synchronously, because a start-up that stalls on synchronous work would
otherwise lose exactly the lines that say where it stalled; after the first
frame they are batched in the background so a warning in a build path never
makes the UI wait on the disk.

**Session marker.** The main window drops `ocideck.sessie` beside the log at
start-up and removes it on a clean exit. A marker still present at the next
start means the previous session hung, was force-quit or went down with the
machine — and a warning saying so is logged.

**What is in a record.** An operation description (`'openDeck: read annotation
sidecar'`), a severity — 900 for a handled fallback, 1000 for an unexpected
failure, mirroring `package:logging` — and the caught error object, plus the
OciDeck and OS version at the head of each session. Deck content is **not**
logged, by rule and by mechanism. The rule is the doc comment on that file:
pass an operation description and the error, never file or deck contents. The
mechanisms are `_safeError` and `redactPaths`, and they exist because the rule
alone was not enough: `FormatException.toString()` embeds a slice of the text
it failed to parse, and `jsonDecode` sets that text to exactly what was being
parsed — so a malformed slide field wrote the slide's content,
special-category personal data included, into the log while every call site
was obeying the rule. `_safeError` reduces a `FormatException` to its message
and offset and drops the rest; `redactPaths` replaces every absolute path and
file name with a short hash (`<pad#1a2b3c4d.md>`), because a path can carry a
user name and a file name, and this file is the thing a user shares when
reporting a bug. Names of self-configured storage connections and server
addresses stay legible — they are the user's own choices, needed to read the
record.

**Retention and access.** The file inherits the OS user-account protections of
the app-support folder, like the user's other files. It never leaves the
device by itself — no telemetry route touches it. *Settings → Beveiliging →
Reset everything to its initial state* wipes the log files along with the
other traces. *Settings → Over OciDeck* offers *Logmap openen* and *Diagnose
kopiëren*, which copies the last 200 lines to the clipboard; sharing that is
the one way the content leaves the device, and it is the user's call.

The crash-recovery snapshots remain the bigger plaintext-on-disk story: they
*do* hold full deck content under app-support and are pruned after seven days.
They are documented in `SECURITY.md` under *Crash-recovery snapshots*, and
they are the thing to look at when the question is really "what of my deck is
on this disk".

## Standards this design draws on

Read as influences on the design, not as a conformance statement — this section
claims no certification and no compliance (*reworded 2026-07-21*).

- **SBOM formats.** The bill of materials is emitted in CycloneDX 1.6 and SPDX
  2.3 and held current by a staleness gate (§2), so it is machine-readable for
  whoever needs it.
- **GDPR thinking.** Data minimisation (no telemetry), processing on the device,
  and the OciWacht scanner/redaction model (§8).
- **Defence in depth.** Layered guards rather than a single boundary: the SSRF
  guard, the import caps, path containment, the projection boundary.

ODP and ODT table expansion uses one budget per import: at most 1024 columns
per row, 100,000 expanded cells and derived chart values, and 16 MiB of
repeated cell text. Empty rows also consume one budget unit. A limit breach
ends the import rather than silently dropping a table or chart.

**"Fail-closed" is per mechanism, not a blanket default.** Several mechanisms do
fail closed once they are switched on — the classification gate writes no file
when a rule blocks, the SSRF guard refuses rather than falls back, an import over
its cap is rejected. But the security-relevant *defaults* are mixed, and it is
worth naming which is which: the privacy check is on by default, remote media,
the AI backend and the CVE lookup are off by default, and the classification
enforcement is **entirely off** by default (`maxReleaseExportTlpKey` and
`minRequiredExportTlpKey` are null and `requireClassificationOnExport` is false
in `AppSettings`). A deck therefore exports without any classification
constraint until an organisation configures one, which is a deliberate choice —
a gate nobody asked for is a gate that gets worked around — but it means "fail-closed
defaults" was the wrong summary. *Corrected 2026-07-21.*

## Threat model

**Assumptions.** The user's machine is trusted (not malware-compromised);
networks are usable but not trusted; files from third parties are untrusted.

**Primary vectors, mitigations and what is left.** The table gained its last two
columns on 2026-07-22. Before that it listed risks and controls but no residual
and no owner, which reads as if every risk were closed — and none of these is.
The last column records acceptance or the date of review when acceptance is
pending. The new boundaries below were reviewed against the client source on
2026-11-25. Service-side configuration and retention depend on the deployment.

| Risk | Mitigation | Residual risk | Decision |
| --- | --- | --- | --- |
| **Malicious deck or asset** | Structural validation (§6), asset-path containment (§4), HTML-export sanitization (§5), magic-byte image checks (§6), bounded image decoding | The render-path symlink cache is keyed by path for the session, so a symlink swapped *after* its first render is not re-checked — a narrow TOCTOU on an already-open deck (also stated in `SECURITY.md`) | 2026-07-22 |
| **Network / SSRF** | NetGuard classification, resolve-then-pin, no redirect following, byte caps (§3); trusted-internal is opt-in (§10) | Browser media and embedded provider players rely on their own network policies. Online media is **off by default** and scoped to sessions the user enables (§7 of `SECURITY.md`) | 2026-07-22 |
| **Data exfiltration via AI** | Fail-closed egress gate, dual consent for a cloud backend, blocked on web (§7) | The gate governs what OciDeck sends. What the configured backend then does with it is outside this design entirely — a self-hosted model and a cloud API get the same bytes and offer different guarantees, and only the user knows which they configured | 2026-07-22 |
| **Tampering with a finalised report** | SHA-512 seal over the file's bytes, in a `.seal.json` sidecar (§9, §12) — a recipient recomputes it with `sha512sum` alone | Tamper-**evidence**, not tamper-proofing: anyone who edits the deck can recompute the seal. It shows *that* something changed, never *who* sealed it — and the sign-off now sits beside the hash rather than under it, so the statement is worth what the channel that carried it is worth. An RFC 3161 token adds *when*, and only as far as the message imprint — the TSA's own signature is not verified | 2026-07-22 |
| **Supply-chain drift** | Hashed and OSV-checked export bundles, SBOM staleness gate, licence and pinned-action gates (§2) | The Dart package graph is scanned only advisorily (`make trivy` never fails, by configuration), because pub advisory coverage is sparse. One bundled component carries a named, deferred item — MathJax 3.2.2 — recorded in `SECURITY.md` *(corrected 2026-07-22: this named mermaid 10.9.6 as a second; the pin is 11.16.0 and carries no advisory)* | 2026-07-22 |
| **Deck content at rest on the machine** | Recovery snapshots are pruned after 7 days; the app-support directory carries OS user permissions | Snapshots and git working copies are **unencrypted**, and a git clone additionally keeps full history with no expiry. Removing the connection does not remove them. Encrypting snapshots at rest is a known, unimplemented improvement | 2026-07-22 |
| **Async collaboration handover** — a participant grabbing authority or persistence it should not have | The collab sidecar (op log, snapshot, beacon) lives on the user's own WebDAV; every record is treated as data and decoded fail-closed (§5.3, §5.6). Handover is fail-closed — a stalled session the owner can revive beats a split brain — and **only the owner persists**, gated on the launch role, never on the beacon. Log compaction (§5.2) is the client's only data-mutating outbound verb: it deletes **only numbered record files** (the path is built by `_pathFor(seq)` from an integer, so it can never reach the snapshot, the beacon or the `.md`), through the same NetGuard-pinned, `followRedirects=false` path as upload, and a failed delete leaves the record in place | Fase 0.5 has **no participant authentication**: WebDAV write access to the sidecar is the only gate (cryptographic identity is Fase 2 / Matrix, §9.1). The beacon is advisory, last-write-wins with no integrity — a participant with write access can misdirect version assignment. "Only the owner saves" is a *client-side coordination gate* in OciDeck, not a server-enforced permission: in the common shared-folder setup the `.md` sits beside the sidecar, so anyone who can write the sidecar can typically overwrite the shared `.md` with another tool. The shared file is therefore only as protected as the user's own WebDAV ACL makes it — OciDeck's gate keeps honest co-authors from clobbering it, not a determined one. During a failover window the shared state can briefly diverge for a *losing* authority, and the heartbeat reveals "owner online" at poll resolution — all stated in `COLLABORATION.md` §5.3 | 2026-07-31 |
| **A compromised or hostile operating-system account** | Out of scope, by the assumption above | Everything. The keychain, the snapshots, the working copies and the preferences all trust the OS account. On macOS the App Sandbox is deliberately **off**, so there is no OS-level process isolation either (`SECURITY.md`, *Platform sandboxing*) | 2026-07-22 |
| **Microphone capture and ASR processing** | Recording is user-started. `AsrServerGate`, `AsrServerEngine` and `AsrLiveServerEngine` require consent bound to the destination and file or session. Native transport pins the destination and native batch rejects redirects. API keys require TLS or loopback. Responses are bounded. | Native staging uses app-support storage and is swept at startup after seven days. The browser uses in-memory staging and its own network policy. A selected server receives audio. Its retention and use depend on its operator. Opted-in LAN audio can travel over plain HTTP without a key. Voices may belong to people who never interact with OciDeck. | Reviewed 2026-11-25, acceptance pending |
| **Markdown from the embedding page** | The web bridge verifies parent, origin policy, handshake and byte limit. Opening requires explicit consent and the regular deck safety scan. See [PostMessage Markdown transfer](#postmessage-markdown-transfer-browser-coupling-2827). | A deployment that enables framing must set its `frame-ancestors` policy. With an empty app origin list, each allowed embedding page can make an offer. The user still has to trust the sender. | Reviewed 2026-11-25, acceptance pending |
| **Jitsi / WebRTC media** | `JitsiMeetingProvider` uses the configured signaling endpoint. Native HTTPS/WSS is resolved and pinned. The browser handles DNS, TLS and CSP. `JitsiMeetingSession` and `WebrtcMediaCore` negotiate WebRTC with a SHA-256 DTLS fingerprint and DTLS-SRTP transport. | Media follows ICE candidates supplied by Jitsi beyond the HTTP NetGuard boundary. Transport encryption terminates at the media bridge and media E2EE is disabled. Provider configuration, participant behavior and retention remain deployment risks. | Reviewed 2026-11-25, acceptance pending |
| **XMPP collaboration and chat** | `openXmppFrameTransport` pins native WSS and `XmppSession` negotiates SASL. `XmppKeyExchange` binds invitations and gates device approval. `XmppTransport` seals companion-room events. | Browser connections use browser network enforcement. The server sees room and presence metadata and controls availability. Ordinary conference chat and the older WebDAV handover use separate trust models. | Reviewed 2026-11-25, acceptance pending |
| **Feed response and enclosures** | `fetchFeed` caps feed responses at 8 MiB. Native redirects are capped and revalidated per hop. `parsePodcastFeed` handles RSS, Atom and RDF as data. Native enclosure auto-download has a separate opt-in. | The feed operator controls the returned content. Browser CORS, DNS and redirects are browser-managed. Opted-in polling and enclosure downloads can reveal subscriptions and activity to configured hosts. | Reviewed 2026-11-25, acceptance pending |
| **OciServe account and learner data** | Native OIDC Code + PKCE and ID-token validation in `OciServePkceAuthenticator`, pinned bounded HTTPS, active membership checked through `/me`, same-account step-up and OS-keychain storage for refresh and progress. See [OciServe trust boundary](#ociserve-trust-boundary). | OciServe owns tenant and learner authorization and the IdP owns login policy, including any passkeys. The server can retain learner data and progress. Logout preserves unsent progress until explicit reset. The browser build does not enable this route. | Reviewed 2026-11-25, acceptance pending |

The network inventory records raw `HttpClient` call counts and the approved
paths in `network_sink_guard_test.dart`. A change asks for a model review.
After reviewing the boundary, run
`dart run tool/check_dated_claims.dart --write-assurance-inventory`.

<!-- assurance-inventory network-sinks: 37 09ccb596:6ec527af:0739cf67:22659615:8c8201f0:4b28a503:231b1981:469bd002 -->

## PostMessage Markdown transfer (browser coupling, #2827)

An embedded OciDeck (iframe) accepts `postMessage` Markdown offers from the
embedding page — a new inbound trust boundary. The controls, in order:

1. **Who may embed** is `frame-ancestors` on the server — `'none'` by
   default, opt-in per deployment (HOSTING.md §8). The browser enforces it
   before any message can arrive.
2. **`event.origin` + `event.source`**: only `window.parent` counts, and
   `event.origin` is checked against the optional
   `trustedMessageOrigins` allowlist — never the referrer (which is
   `no-referrer` anyway). A `window.open` channel does not exist: COOP
   `same-origin` severs the opener, and relaxing it would sacrifice the
   cross-origin isolation local transcription needs — the iframe channel
   was chosen precisely because it leaves COOP/COEP untouched.
3. **Explicit user consent** with the origin named — the same line as the
   fetch-proxy prompt: a boundary a machine should not cross silently.
4. **Same open gate as a file**: size cap (UTF-8 bytes ≤ the deck limit,
   measured before parsing), the `MarkdownSafetyScanner` gate, `marp: true`
   routing. A scan hit is `rejected/unsafe` and raises the existing import
   alarm.
5. **Protocol discipline**: handshake per transfer (`init` → `ready` → one
   offer), unknown type/version ignored, replies targeted at
   `event.origin` — never `'*'` — and carrying only the outcome, never
   content. Logs record origin, size and outcome only.

## Roadmap

Planned hardening includes more granular privacy controls in export settings and
continued expansion of the offline reference data. (Encrypted package export,
previously listed here as future work, has shipped — see §9.)
