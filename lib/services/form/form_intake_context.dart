// De intake-context van een respondent (FORM_INTAKE.md §6.3, §6.4): bij welk
// gepubliceerd formulier dit ingevulde document hoort, en — zodra er een
// inzending is — onder welke locator hij daar bekend is.
//
// De context staat als gewone JSON in een sidecar naast het document
// (`<naam>.md.intake.json`). Er staat bewust niets geheims in: de locator is
// een verwijzing, geen sleutel — elke inhoudelijke actie eist een verse
// mailboxcode (§6.3). De mailboxcode en de grant komen hier dus nooit in.
library;

import 'dart:convert';
import 'dart:io';

import '../../models/ociserve_intake.dart';
import '../../utils/atomic_file.dart';
import 'form_image_service.dart';
import 'form_intake_snapshot.dart';

/// Waar een ingevuld formulier op de server om bekend is.
class FormIntakeContext {
  const FormIntakeContext({
    required this.baseUrl,
    required this.formRef,
    this.locator,
    this.formSha256,
    this.revision,
    this.lastState,
  });

  /// De https-basis van de OciServe uit de uitnodigingslink.
  final String baseUrl;

  /// De publieke formuleerreferentie (`form_ref`) uit de link.
  final String formRef;
  final String? formSha256;

  /// De locator van de eigen inzending, zodra die bestaat. Niet geheim —
  /// op zichzelf opent hij niets.
  final String? locator;

  /// De hoogste revisie die deze client indiende, ter info op het scherm.
  final int? revision;

  /// De laatst geziene inzendingstoestand — bepaalt welke challenge-purpose
  /// de volgende stap vraagt (`correct` bij een open correctieronde).
  final IntakeSubmissionState? lastState;

  FormIntakeContext copyWith({
    String? locator,
    int? revision,
    IntakeSubmissionState? lastState,
  }) => FormIntakeContext(
    baseUrl: baseUrl,
    formRef: formRef,
    formSha256: formSha256,
    locator: locator ?? this.locator,
    revision: revision ?? this.revision,
    lastState: lastState ?? this.lastState,
  );

  Map<String, Object?> toJson() => {
    'v': 1,
    'base_url': baseUrl,
    'form_ref': formRef,
    if (formSha256 != null) 'form_sha256': formSha256,
    if (locator != null) 'locator': locator,
    if (revision != null) 'revision': revision,
    if (lastState != null) 'last_state': lastState!.wireName,
  };

  /// Strikte lezer: een sidecar die iets anders bevat is geen context en
  /// wordt genegeerd — hij is nooit het bewijs dat er een inzending is.
  static FormIntakeContext? fromJson(Object? json) {
    if (json is! Map || json['v'] != 1) return null;
    final baseUrl = json['base_url'];
    final formRef = json['form_ref'];
    if (baseUrl is! String ||
        formRef is! String ||
        baseUrl.trim().isEmpty ||
        formRef.trim().isEmpty) {
      return null;
    }
    if (json.keys.any(
      (key) => !const {
        'v',
        'base_url',
        'form_ref',
        'form_sha256',
        'locator',
        'revision',
        'last_state',
      }.contains(key),
    )) {
      return null;
    }
    final formSha256 = json['form_sha256'];
    if (formSha256 != null &&
        (formSha256 is! String ||
            !RegExp(r'^[a-f0-9]{64}$').hasMatch(formSha256))) {
      return null;
    }
    final locator = json['locator'];
    final revision = json['revision'];
    if ((locator != null && locator is! String) ||
        (revision != null && revision is! int)) {
      return null;
    }
    final rawState = json['last_state'];
    IntakeSubmissionState? state;
    if (rawState != null) {
      try {
        state = IntakeSubmissionState.parse(rawState);
      } on FormatException {
        return null;
      }
    }
    return FormIntakeContext(
      baseUrl: baseUrl.trim(),
      formRef: formRef.trim(),
      formSha256: formSha256 as String?,
      locator: (locator as String?)?.trim(),
      revision: revision as int?,
      lastState: state,
    );
  }
}

/// Transient binding between one document tab and its original server snapshot.
class FormIntakeSession {
  FormIntakeSession({
    required this.context,
    required this.publishedMarkdown,
    this.verifiedGrant,
    this.translation,
  });

  FormIntakeContext context;
  final String publishedMarkdown;
  IntakeGrant? verifiedGrant;
  final IntakeFormTranslation? translation;
  final images = FormSessionImages();
}

/// Explicit web entry point. Ordinary deck imports and other hash routes are
/// independent of this parameter.
String? intakeInvitationFromWebUrl(Uri page) {
  final String? link;
  try {
    link = Uri.splitQueryString(page.fragment)['intake'];
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
  if (link == null) return null;
  final uri = Uri.tryParse(link);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return null;
  }
  final path = uri.pathSegments;
  if (path case [
    'api',
    'v1',
    'intake',
    'forms' || 'submissions',
    final ref,
  ] when _intakeWebReference.hasMatch(ref)) {
    return link;
  }
  if (path case [
    'intake',
    final locator,
  ] when _intakeWebReference.hasMatch(locator)) {
    return link;
  }
  return null;
}

final _intakeWebReference = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

/// Wat [parseIntakeLink] uit een geplakte link haalde.
class FormIntakeLink {
  const FormIntakeLink({required this.baseUrl, this.formRef, this.locator});

  /// De https-basis zonder pad.
  final String baseUrl;

  /// De `form_ref` uit een uitnodigingslink (`…/forms/{ref}`), of `null`.
  final String? formRef;

  /// De `locator` uit een terugkeerlink (`…/submissions/{locator}` of
  /// `?locator=…`), of `null`.
  final String? locator;
}

/// Leest de host en de referenties uit een uitnodigings- of terugkeerlink
/// (§6.4). Een uitnodiging draagt `…/forms/{form_ref}`; een terugkeerlink
/// `…/submissions/{locator}` — of een `locator`-query voor een linkvorm die
/// OciServe mailt zonder dat pad. `null` bij geen https-link met iets om te
/// pakken.
FormIntakeLink? parseIntakeLink(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
    return null;
  }
  final baseUrl =
      '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  final segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  for (var i = 0; i < segments.length - 1; i++) {
    if (segments[i] == 'forms') {
      return FormIntakeLink(baseUrl: baseUrl, formRef: segments[i + 1]);
    }
    if (segments[i] == 'submissions') {
      return FormIntakeLink(baseUrl: baseUrl, locator: segments[i + 1]);
    }
  }
  if (segments case ['intake', final locator]) {
    return FormIntakeLink(baseUrl: baseUrl, locator: locator);
  }
  final locator = uri.queryParameters['locator']?.trim();
  if (locator != null && locator.isNotEmpty) {
    return FormIntakeLink(baseUrl: baseUrl, locator: locator);
  }
  if (segments.isEmpty) return null;
  return FormIntakeLink(baseUrl: baseUrl, formRef: segments.last);
}

/// De uitnodigingslink die een organisator deelt (§6.2): de publieke
/// leesroute, die alleen `form_ref` draagt.
String intakeInvitationLink(String baseUrl, String formRef) =>
    '${baseUrl.replaceAll(RegExp(r'/+$'), '')}/api/v1/intake/forms/$formRef';

/// De naam van de sidecar bij [documentName] (`submission.md` →
/// `submission.md.intake.json`).
String intakeSidecarName(String documentName) => '$documentName.intake.json';

/// Leest de sidecar bij [documentPath]. `null` als hij er niet is, niet te
/// lezen is of iets anders bevat — een kapotte sidecar is geen reden het
/// document zelf te wantrouwen.
Future<FormIntakeContext?> readIntakeContext(String documentPath) async {
  try {
    final file = File(intakeSidecarName(documentPath));
    if (!file.existsSync()) return null;
    return FormIntakeContext.fromJson(jsonDecode(file.readAsStringSync()));
  } on Object {
    return null;
  }
}

/// Schrijft [context] naast [documentPath], atomair zoals elk bestand dat
/// OciDeck bijhoudt.
Future<void> writeIntakeContext(
  String documentPath,
  FormIntakeContext context,
) async {
  await writeStringAtomic(
    File(intakeSidecarName(documentPath)),
    '${jsonEncode(context.toJson())}\n',
  );
}
