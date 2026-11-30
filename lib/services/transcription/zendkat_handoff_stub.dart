import 'zendkat_handoff_types.dart';

class ZendkatInbox {
  ZendkatInbox({Future<String> Function()? supportDirectory});

  Future<ZendkatTransfer> receive(String manifestPath) async =>
      throw UnsupportedError('Zendkat handoff');
}
