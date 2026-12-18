/// Safe provenance for a local copy; never contains an access/share credential.
class OciServeFileOrigin {
  const OciServeFileOrigin({
    required this.server,
    this.organizationId,
    required this.fileId,
    required this.name,
    this.etag = '',
    this.publicShare = false,
    this.sharing,
  });
  final String server, fileId, name, etag;
  final String? organizationId;
  final bool publicShare;
  final OciServeShareAccess? sharing;

  bool get canShare =>
      !publicShare &&
      fileId != 'root' &&
      organizationId != null &&
      sharing?.active == true;

  bool get canGrantWrite => canShare && sharing!.canWrite;
}

/// De catalogus en de inhoudsroute moeten het deelrecht beide bevestigen.
/// Een opslagactie mag dit recht alleen intrekken, nooit toevoegen.
class OciServeShareAccess {
  OciServeShareAccess(this.accountId, {required this.canWrite});
  final String accountId;
  final bool canWrite;
  bool _active = true;
  bool get active => _active;
  void revoke() => _active = false;
}
