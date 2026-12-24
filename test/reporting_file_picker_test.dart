import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocideck/platform/reporting_file_picker.dart';

/// Een inner-kiezer die zelf omvalt — de bus/portaal-onbereikbaar-casus uit
/// #3541: geen venster, maar een fout i.p.v. een annulering.
class _FailingPicker extends FilePickerPlatform {
  final error = StateError('geen bereikbare sessiebus');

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
  }) async => throw error;
}

/// Een inner-kiezer die gewoon werkt: de omhulsel moet zijn antwoord
/// ongemoeid doorlaten — en níets melden.
class _WorkingPicker extends FilePickerPlatform {
  String? seenTitle;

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
  }) async {
    seenTitle = dialogTitle;
    return [_PickedStub()];
  }
}

class _SavePicker extends Fake implements FilePickerPlatform {
  final options = <Symbol, DarwinOptions>{};

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #saveFile ||
        invocation.memberName == #saveFileFromStream) {
      options[invocation.memberName] =
          invocation.namedArguments[#darwinOptions] as DarwinOptions;
      return Future<Uri?>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

final class _PickedStub extends PlatformFile {
  @override
  final String name = 'deck.md';

  @override
  final Uri uri = Uri.dataFromString('stub');

  @override
  XFile get xFile => XFile(uri.toString());

  @override
  int? lengthSync() => 0;

  @override
  Future<int?> length() async => 0;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(0);

  @override
  Stream<Uint8List> readAsByteStream() => const Stream.empty();
}

void main() {
  late FilePickerPlatform previous;
  late ProviderContainer container;
  late List<int> events;

  setUp(() {
    previous = FilePickerPlatform.instance;
    container = ProviderContainer();
    events = <int>[];
    container.listen(filePickerFailureProvider, (_, next) {
      if (next.hasValue) events.add(next.value!);
    });
  });

  tearDown(() {
    container.dispose();
    FilePickerPlatform.instance = previous;
  });

  test('beide opslagroutes geven de macOS-opties ongewijzigd door', () async {
    final inner = _SavePicker();
    final picker = ReportingFilePicker(inner);
    const options = DarwinOptions(
      saveExtensions: ['md'],
      acceptLabel: 'Bewaar',
    );
    await picker.saveFile(
      fileName: 'deck.md',
      bytes: Uint8List(0),
      mimeType: 'text/markdown',
      darwinOptions: options,
    );
    await picker.saveFileFromStream(
      fileName: 'deck.md',
      data: const Stream.empty(),
      mimeType: 'text/markdown',
      darwinOptions: options,
    );
    expect(inner.options[#saveFile], same(options));
    expect(inner.options[#saveFileFromStream], same(options));
  });

  test('install omhult de platformkiezer één keer', () {
    FilePickerPlatform.instance = _WorkingPicker();
    installFilePickerFailureReporting();
    final wrapped = FilePickerPlatform.instance;
    expect(wrapped, isA<ReportingFilePicker>());

    // Een tweede installatie legt geen tweede laag — anders zou elke fout
    // twee keer gemeld worden.
    installFilePickerFailureReporting();
    expect(identical(FilePickerPlatform.instance, wrapped), isTrue);
  });

  test(
    'een gefaald kiezerproces meldt één keer én gooit de fout door',
    () async {
      FilePickerPlatform.instance = _FailingPicker();
      installFilePickerFailureReporting();

      await expectLater(FilePicker.pickFiles(), throwsStateError);
      await pumpEventQueue();
      // Niet "niets gekozen": één melding, en de fout bereikte de aanroeper.
      expect(events, hasLength(1));
    },
  );

  test('een werkende kiezer komt onveranderd door en meldt niets', () async {
    final inner = _WorkingPicker();
    FilePickerPlatform.instance = inner;
    installFilePickerFailureReporting();

    final picked = await FilePicker.pickFiles(dialogTitle: 'Document kiezen');
    await pumpEventQueue();

    expect(picked, hasLength(1));
    expect(picked.single.name, 'deck.md');
    expect(inner.seenTitle, 'Document kiezen');
    expect(events, isEmpty);
  });
}
