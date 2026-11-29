# ocideck_form_core

Pure-Dart core of OciDeck **form documents**: the marker grammar, the rule engine
and the submission package. No Flutter, no `dart:io`, no `dart:ui` — so the desktop
app, the web form shell and a standalone Dart server can share one implementation.

Design: [`docs/design/FORM_INTAKE.md`](../../docs/design/FORM_INTAKE.md) (§4.10 for
the engine, §16 for the file map). The package is first-party and not published
(`publish_to: none`); the app consumes it as a path dependency.

## What it does so far

```dart
import 'package:ocideck_form_core/ocideck_form_core.dart';

final result = parseForm(markdown);   // never throws
switch (result) {
  case NotAForm():                    // an ordinary document
  case ParsedForm(:final spec, :final notes):
    // spec.fields, spec.notice, spec.intro … each with offsets into `markdown`
  case BrokenForm(:final problems):   // every author error found, capped at 100
}
```

Answers and validation work on top of that:

```dart
final answers = extractAnswers(published, submissionText);   // against the PUBLISHED form
final issues = [
  ...validateForm(published, answers, imageFacts: facts),     // pure, synchronous
  ...templateTextIssues(publishedText, submissionText),       // consent text etc. intact?
];
if (formIssuesBlock(issues)) { /* an error: do not send / needs fixing */ }
```

Writing an answer is the inverse, and it changes **only the bytes of the answer zone**:

```dart
final edited = applyAnswer(text, spec, 'naam', FormAnswerValue(text: 'Sari'));
switch (edited) {
  case FormEdited(:final text, :final spec):   // the new document and its new spec
  case FormEditRefused(:final problem):        // nothing written: the answer would
}                                              // have changed the form itself
```

A form being filled is one immutable value, so a screen is a function of it:

```dart
final fill = (FormFill.open(text) as FormFillReady).fill;
fill.items;                 // template text, headings, the notice, each field — in order
fill.problemsOf('naam');    // what is wrong with one answer
fill.canSend;               // no field has an error
final next = fill.setAnswer('naam', FormAnswerValue(text: 'Sari'));  // FormFillChanged | FormFillRefused
```

Images are the one thing that needs I/O, so what is known about a file arrives as
input (`FormImageFact`); without it an image is `image-unchecked`, never silently fine.
The counters and patterns are pinned by `test/fixtures/form_vectors.json`.

A filled form travels as a plain zip (FORM_INTAKE.md §5.2–§5.4). `buildFormPackage` writes
it deterministically; `readFormPackage` is the organiser's strict reader — it never throws,
and refuses (with every problem named) what is not exactly a package this engine would write:

```dart
final zip = buildFormPackage(
  submission: text, template: published, spec: spec, images: photos,
  submissionId: newFormId(Random.secure()), created: today, clientRules: kFormRulesVersion,
);
switch (readFormPackage(zip)) {
  case FormPackageOpened(:final submission, :final manifest, :final images): // verified
  case FormPackageRefused(:final problems):                                  // nothing read
}
```

The organiser judges what arrives against the **published** form, never the rules in the
submission itself (FORM_INTAKE.md §4.11 run 3, §7.2):

```dart
final review = reviewFormPackage(opened, publishedTexts);   // opened: FormPackageOpened
review.acceptable;        // no error; warnings only inform
review.problems;          // the form, the template text, the consent record, each field
review.images;            // the photos as they are to be kept — cleaned again
review.strippedAgain;     // where the client had left something in
```

What the organiser keeps about each submission is one Markdown table, `overview.md`
(§7.3). The register never loses what a person wrote in it — a table it cannot read is
reported as damaged and left alone:

```dart
final register = FormRegister.empty(spec)
    .withSubmission(review, received: '2026-10-05')!;   // null: already in it
File('overview.md').writeAsStringSync(register.toMarkdown());
switch (FormRegister.parse(text)) {
  case FormRegisterParsed(:final register): // rows, status, withdrawal, deletion
  case FormRegisterDamaged(:final reason, :final line): // do not write over it
}
```

Sealing (`age`) and the signed bundle follow (FORM_INTAKE.md §12).

## Standalone validator

`ocideck-form-validator` uses the same parser and package review as OciDeck.
It runs offline and handles one request per process. Send one UTF-8 JSON
object on standard input and close it. The executable writes one JSON
response on standard output.

```json
{"protocol":"ocideck-form-validator/1","operation":"parse","markdown":"<!-- form id=contact version=1 -->\n<!-- field id=name type=text required -->\nName\n<!-- answer -->\n<!-- /field id=name -->\n"}
```

The `parse` operation checks that the source is a publishable form. It
rejects unknown rules, unsupported rules versions, forms without fields and
filled answer regions. A valid parse includes the declared fields in order,
each with an `id` and `type`. The `declares_retention` boolean reports whether
the form marker specifies `retain-unused`.

The `review` operation takes the exact published `markdown` and a
`package_base64` string containing the ZIP as canonical, padded standard
Base64. It matches the manifest to that publication and checks archive
structure, hashes, template text, answers and consent. When the caller
decodes images separately, it can pass the ZIP paths it rejected in the
optional `undecodable` array. Image decoding belongs to the caller.

```json
{"protocol":"ocideck-form-validator/1","rules_version":1,"valid":false,"diagnostics":[{"code":"required-empty","severity":"error","field_id":"name"}]}
```

A diagnostic includes the stable engine code and severity (`error`,
`warning` or `info`) and may give a one-based `line` and a safe `field_id`.
Review only identifies fields from the published form. Diagnostics include
only these codes and references. Only errors block validation. A response
includes up to 100 diagnostics and retains a blocking error when truncating.

The request limit is 161 MiB, with 64 KiB for Markdown and 120 MiB for the
decoded ZIP. The form core enforces its regular archive limits, including
160 MiB extracted bytes, 64 entries and 25 MiB per image. The response
limit is 256 KiB.

- Exit 0 gives a completed validation with `valid: true` or `false`.
- Exit 64 means the request is malformed, unsupported or over its limit.
- Exit 70 means the process could not finish validation.

Exit 64 and 70 report only a fixed message on standard error. Treat a
nonzero exit, timeout or missing response as unavailable validation.
`--version` returns the protocol and supported rules version without reading
standard input.

### Build and distribution

Build from the release commit using the Dart SDK pinned through the
repository's Flutter toolchain. Resolve the package graph from its lockfile.

```sh
cd packages/ocideck_form_core
dart pub get --enforce-lockfile
dart test test/form_validator_cli_test.dart
dart compile exe -o .dart_tool/ocideck-form-validator bin/ocideck_form_validator.dart
.dart_tool/ocideck-form-validator --version
```

To package Linux builds, run the release script from the repository root in a
clean checkout. It produces a binary archive for the requested architecture,
the matching source archive and checksums. Keep the EUPL licence and
corresponding source alongside published binaries. Use the existing release
signing process for the checksum file before distribution.

```sh
packages/ocideck_form_core/tool/build_validator_release.sh amd64 /path/to/artifacts
packages/ocideck_form_core/tool/build_validator_release.sh arm64 /path/to/artifacts
```

The Linux executables need a compatible glibc runtime. Check each binary
with `--version` and a validation request on the target architecture.
The runtime needs neither the Dart SDK nor network access.

Consumers should verify the authenticated checksum manifest before extracting
the selected binary archive. Record the revision from its `SOURCE_REVISION`
file and retain the matching source archive together with the deployed binary.
That revision identifies the source for a deployment or rollback even when
the JSON protocol and rules version are the same.

## Working on it

```sh
make test-packages     # pub get + dart test + the coverage floor, per package
make check-packages    # the static rules (no Flutter/dart:io, licence, SDK constraint)
```

`dart format` and `flutter analyze` at the repository root already cover this folder,
and a `package:flutter` import fails analysis here by construction.

## Licence

EUPL-1.2, the same as the rest of the repository (`LICENSE` is a copy of the root
`LICENSE.md`; `make check-packages` keeps the two identical).
