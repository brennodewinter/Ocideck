part of 'ociserve_provider.dart';

/// Een open tabblad bezit geen toegangstoken. Gebruik bij opslaan het
/// vernieuwbare account van de oorspronkelijke sessie, nooit een opvolger.
extension OciServeCatalogEditing on OciServeNotifierBase {
  Future<
    ({
      Uint8List bytes,
      Future<int> Function(Uint8List)? save,
      OciServeShareAccess? sharing,
    })
  >
  openCatalogEntry(
    String org,
    CatalogEntry entry,
    OciServeRequestScope? scope,
  ) async {
    final generation = _generation;
    final identity = _fileAccountId;
    final opened = await fileOperation(org, (api, token) async {
      if (api is OciServeGateway) {
        return api.openCatalogContent(
          accessToken: token,
          organizationId: org,
          entry: entry,
        );
      }
      final bytes = await api.fileContent(
        accessToken: token,
        organizationId: org,
        entry: entry,
      );
      return (bytes: bytes, writableVersion: null as String?, canShare: false);
    }, scope: scope);
    final sharing =
        opened.canShare && identity != null && generation == _generation
        ? OciServeShareAccess(
            identity,
            canWrite: entry.canWrite && opened.writableVersion != null,
          )
        : null;
    var version = opened.writableVersion;
    Future<int> save(Uint8List bytes) async {
      if (generation != _generation) {
        sharing?.revoke();
        return 401;
      }
      final current = version;
      if (current == null) return 403;
      try {
        final result = await fileOperation(org, (api, token) {
          if (api is! OciServeGateway) {
            throw const OciServeException('unsupported_file');
          }
          return api.replaceCatalogContent(
            accessToken: token,
            organizationId: org,
            entry: entry,
            version: current,
            bytes: bytes,
          );
        });
        version = result.version;
        if (!result.canShare) sharing?.revoke();
        return 204;
      } on OciServeException catch (error) {
        if (const {401, 403, 404, 410}.contains(error.statusCode)) {
          sharing?.revoke();
        }
        return error.statusCode ?? 0;
      }
    }

    return (
      bytes: opened.bytes,
      save: version == null ? null : save,
      sharing: sharing,
    );
  }
}
