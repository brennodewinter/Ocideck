// Meldt het wanneer de systeembestandskiezer zélf faalt — de aanroep eindigt
// dan met een fout in plaats van met een dialoog.
//
// Dat is iets anders dan "de gebruiker annuleerde". Op Linux zonder
// bereikbare sessiebus — OciDeck gestart als root op andermans sessie is het
// bekende geval (#3541): `XDG_RUNTIME_DIR` wijst naar `/run/user/<uid>` van de
// ingelogde gebruiker en de D-Bus van die sessie weigert uid 0 — komt
// `file_picker_linux` nooit bij `xdg-desktop-portal` en opent er nooit een
// venster. De aanroepers vangen die fout al op als "niets gekozen" (#2878):
// de klik lijkt dan stil weg te sterven. Deze laag maakt het verschil
// hoorbaar: niet een annulering, maar een kiezer die er in deze sessie niet
// is.
//
// Waarom om het platform heen in plaats van per aanroep een melding: elke
// `FilePicker.*`-static loopt door dezelfde ene [FilePickerPlatform.instance].
// Eén omhulsel daarop dekt openen, importeren, opslaan en map kiezen — alle
// ~dertig aanroepplekken — zonder per plek een BuildContext mee te slepen.
// De fout gaat na de melding ongewijzigd verder naar de aanroeper, wiens
// eigen "niets gekozen"-afhandeling de uitkomst blijft.
//
// Wat niet gedekt is: een portaal die wél antwoordt maar met status 2
// ("request failed") — `file_picker_linux` vertaalt 1 (annulering) en 2 alle-
// bei naar `null`, dus dat onderscheid bestaat binnen de plugin niet. De root-
// casus faalt al op de busverbinding en komt dus wél als uitzondering langs.

import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _failures = StreamController<int>.broadcast();
int _failureSeq = 0;

/// Zendt een oplopend volgnummer uit telkens als een kiezeraanroep met een
/// fout terugkomt. De app-shell luistert hierop en toont de melding — dezelfde
/// vorm als [settingsPersistErrorProvider].
final filePickerFailureProvider = StreamProvider<int>(
  (ref) => _failures.stream,
);

/// Omhult [FilePickerPlatform.instance] eenmalig met [ReportingFilePicker].
///
/// De schil roept dit aan bij het opstarten — pas daar is de plugin-
/// registratie gegarandeerd klaar; eerder zou de omhulsel de method-channel-
/// fallback omhullen in plaats van de echte platformkiezer. Een tweede
/// aanroep doet niets, zodat een herstart van de shell geen dubbele laag legt.
void installFilePickerFailureReporting() {
  final current = FilePickerPlatform.instance;
  if (current is ReportingFilePicker) return;
  FilePickerPlatform.instance = ReportingFilePicker(current);
}

/// Een [FilePickerPlatform] die elke aanroep delegeert en alleen het foute
/// antwoord bijmeldt. Het inner-platform blijft leidend; deze laag kijkt.
class ReportingFilePicker extends FilePickerPlatform {
  ReportingFilePicker(this._inner);

  final FilePickerPlatform _inner;

  Future<T> _guard<T>(Future<T> call) async {
    try {
      return await call;
    } catch (error) {
      _failures.add(++_failureSeq);
      rethrow;
    }
  }

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) => _guard(
    _inner.pickFile(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
      compressionQuality: compressionQuality,
      androidOptions: androidOptions,
      darwinOptions: darwinOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    ),
  );

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) => _guard(
    _inner.pickFiles(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
      onFileLoading: onFileLoading,
      compressionQuality: compressionQuality,
      androidOptions: androidOptions,
      darwinOptions: darwinOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    ),
  );

  @override
  Future<List<String>> pickFileAndDirectoryPaths({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
  }) => _guard(
    _inner.pickFileAndDirectoryPaths(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      type: type,
      allowedExtensions: allowedExtensions,
    ),
  );

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) => _guard(
    _inner.pickDirectory(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      androidOptions: androidOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    ),
  );

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) => _guard(
    _inner.getDirectoryPath(
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      androidOptions: androidOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    ),
  );

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    void Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) => _guard(
    _inner.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      // Geef ook de oude aanroepvorm door zolang de platforminterface die ondersteunt.
      // ignore: deprecated_member_use
      allowedExtensions: allowedExtensions,
      onFileSaving: onFileSaving,
      darwinOptions: darwinOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    ),
  );

  @override
  bool get supportsSaveFileFromStream => _inner.supportsSaveFileFromStream;

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    void Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) => _guard(
    _inner.saveFileFromStream(
      fileName: fileName,
      data: data,
      mimeType: mimeType,
      dialogTitle: dialogTitle,
      initialDirectory: initialDirectory,
      onFileSaving: onFileSaving,
      darwinOptions: darwinOptions,
      windowsOptions: windowsOptions,
      linuxOptions: linuxOptions,
      webOptions: webOptions,
    ),
  );

  // `clearTemporaryFiles` en `skipEntitlementsChecks` openen geen dialoog;
  // een fout daar is geen kiezer die niet wil opkomen en hoort dus niet op
  // deze melder. Ze delegeren ongemoeid.
  @override
  Future<void> clearTemporaryFiles() => _inner.clearTemporaryFiles();

  @override
  Future<void> skipEntitlementsChecks() => _inner.skipEntitlementsChecks();
}
