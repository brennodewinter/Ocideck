// Beslissingen rond een OciServe-schrijfactie waarvan de uitkomst niet uit
// de HTTP-status alleen volgt. De bron zelf blijft de enige plek die een
// ETag overneemt; deze functies schrijven niets.

enum OciServeReconcile { confirmed, unchanged, conflict, unavailable }

/// [bytesMatch] betekent: de serverbytes zijn exact de verzonden revisie.
/// [etagMatchesSent] betekent: de server staat nog op de versie uit If-Match.
/// Een ontbrekende identiteit of een onbruikbare ETag bevestigt niets.
OciServeReconcile reconcileDecision({
  required bool pending,
  required int status,
  required bool bytesMatch,
  required bool etagMatchesSent,
  required bool etagUsable,
  required bool identityOk,
}) {
  if (!pending || status != 200 || !identityOk) {
    return OciServeReconcile.unavailable;
  }
  if (bytesMatch) {
    if (!etagUsable || !identityOk) return OciServeReconcile.unavailable;
    return OciServeReconcile.confirmed;
  }
  if (etagMatchesSent) return OciServeReconcile.unchanged;
  return OciServeReconcile.conflict;
}

/// Zelfde account als bij het openen. Een lege of ontbrekende subject
/// stelt de identiteit niet vast en mag daarom niet terugschrijven.
bool sameOciServeAccount({
  required String? boundSubject,
  required String? boundIssuer,
  required String? subject,
  required String? issuer,
}) {
  if (boundSubject == null || boundSubject.isEmpty || subject == null) {
    return false;
  }
  return subject == boundSubject && issuer == boundIssuer;
}

/// De gastlijst noemt alleen de delingen van het zojuist geverifieerde
/// postvak. Een andere ontvanger ziet dit deel-id niet.
bool mailboxListsShare(String body, String shareId) {
  if (body.length > 512 * 1024 || !body.startsWith('{')) return false;
  final pattern = RegExp(
    '"share_id"\\s*:\\s*"([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})"',
  );
  return pattern.allMatches(body).any((match) => match.group(1) == shareId);
}

/// Korte tekstvergelijking. Boven deze grens toont de dialoog de twee
/// teksten naast elkaar in plaats van een diff die het tabblad vastzet.
List<String>? boundedLineDiff(String local, String server) {
  final left = local.split('\n');
  final right = server.split('\n');
  if (left.length > 400 || right.length > 400) return null;
  final common = _lcs(left, right);
  final lines = <String>[];
  var i = 0, j = 0, k = 0;
  while (i < left.length || j < right.length) {
    final inBoth =
        k < common.length &&
        i < left.length &&
        j < right.length &&
        left[i] == common[k] &&
        right[j] == common[k];
    if (inBoth) {
      lines.add(' ${left[i]}');
      i++;
      j++;
      k++;
    } else if (i < left.length &&
        (k >= common.length || left[i] != common[k])) {
      lines.add('-${left[i]}');
      i++;
    } else if (j < right.length) {
      lines.add('+${right[j]}');
      j++;
    } else {
      break;
    }
    if (lines.length > 240) return null;
  }
  return lines;
}

List<String> _lcs(List<String> left, List<String> right) {
  final rows = left.length + 1;
  final cols = right.length + 1;
  final score = List.generate(rows, (_) => List<int>.filled(cols, 0));
  for (var i = left.length - 1; i >= 0; i--) {
    for (var j = right.length - 1; j >= 0; j--) {
      score[i][j] = left[i] == right[j]
          ? score[i + 1][j + 1] + 1
          : (score[i + 1][j] >= score[i][j + 1]
                ? score[i + 1][j]
                : score[i][j + 1]);
    }
  }
  final result = <String>[];
  var i = 0, j = 0;
  while (i < left.length && j < right.length) {
    if (left[i] == right[j]) {
      result.add(left[i]);
      i++;
      j++;
    } else if (score[i + 1][j] >= score[i][j + 1]) {
      i++;
    } else {
      j++;
    }
  }
  return result;
}
