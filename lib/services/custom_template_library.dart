import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/library_folder.dart';
import '../models/markdown_document.dart';
import '../models/markdown_kind.dart';
import '../models/markdown_outline.dart';
import '../utils/atomic_file.dart';
import '../utils/log.dart';
import '../utils/safe_filename.dart';
import 'file_service.dart';
import 'markdown_service.dart';

/// De map met eigen sjablonen, direct onder elke bibliotheek. Engels, net als
/// `forms/`: de map hoort bij het bestand en niet bij de interfacetaal, en een
/// bibliotheek die tussen collega's met verschillende talen gedeeld wordt moet
/// voor iedereen dezelfde map aanwijzen.
const customTemplatesDirName = 'templates';

/// Hoeveel bestanden per bibliotheek worden gelezen. Elk bestand wordt bij een
/// scan helemaal ingelezen (voor de titel en de controle), dus een map vol
/// willekeurige bestanden mag de kiezer niet laten vastlopen.
const int _maxTemplatesPerLibrary = 200;

/// Waarom een eigen sjabloon niet te gebruiken is. De interface maakt hier een
/// zin van die zegt wat er mis is én wat de gebruiker eraan kan doen; deze laag
/// blijft vrij van vertalingen.
enum CustomTemplateProblem {
  /// Het bestand of de map kon niet gelezen worden (rechten, verdwenen).
  unreadable,

  /// Geen UTF-8-tekst — bijvoorbeeld een Word-bestand met de extensie `.md`.
  notText,

  /// Groter dan een deck mag zijn; dezelfde grens als bij openen.
  tooLarge,

  /// Niets ná de front matter, of helemaal niets.
  empty,

  /// `marp: true`, maar de dia's zijn niet uit te lezen.
  noSlides,
}

/// Eén `.md` in de map `templates/` van een bibliotheek. Een eigen sjabloon is
/// een gewoon bestand: wat erin staat wordt de inhoud van het nieuwe deck of
/// document. `marp: true` in de front matter maakt het een presentatiesjabloon,
/// anders is het een documentsjabloon — dezelfde regel als bij openen.
class CustomTemplate {
  const CustomTemplate({
    required this.path,
    required this.title,
    required this.library,
    this.kind,
    this.problem,
  });

  final String path;

  /// De eerste kop uit het bestand, anders de bestandsnaam.
  final String title;
  final LibraryFolder library;

  /// `null` wanneer de inhoud niet te lezen was en de soort dus onbekend is;
  /// zo'n sjabloon verschijnt met zijn fout in beide kiezers.
  final MarkdownKind? kind;
  final CustomTemplateProblem? problem;

  bool get isBroken => problem != null;

  /// Of dit sjabloon in de kiezer voor [wanted] thuishoort. Een kapot sjabloon
  /// van onbekende soort staat in beide, zodat de gebruiker de fout ziet waar
  /// hij het sjabloon zoekt.
  bool offeredFor(MarkdownKind wanted) => kind == null || kind == wanted;
}

/// Het pad van de sjabloonmap van [library]. Bestaat pas na de eerste import
/// of "Bewaar als sjabloon" — het opstarten maakt niets aan.
String customTemplatesDir(LibraryFolder library) =>
    p.join(library.path, customTemplatesDirName);

/// Alle eigen sjablonen uit de bibliotheken, per bibliotheek op titel. Een
/// ontbrekende map is geen fout (de gebruiker heeft nog geen sjablonen); een
/// onleesbare map of een kapot bestand verschijnt als [CustomTemplate] met een
/// [CustomTemplateProblem], zodat de rest van de lijst gewoon bruikbaar blijft.
Future<List<CustomTemplate>> scanCustomTemplates(
  List<LibraryFolder> libraries,
) async => [for (final library in libraries) ...await _scanLibrary(library)];

Future<List<CustomTemplate>> _scanLibrary(LibraryFolder library) async {
  final dir = Directory(customTemplatesDir(library));
  final List<File> files;
  try {
    if (!await dir.exists()) return const [];
    // Alleen bestanden direct in de map: een submap is opslag van de
    // gebruiker, geen tweede sjabloonniveau. Verborgen bestanden vallen weg —
    // macOS zet `._naam.md` naast elk bestand op een netwerkschijf.
    files = [
      await for (final entity in dir.list())
        if (entity is File &&
            p.extension(entity.path).toLowerCase() == '.md' &&
            !p.basename(entity.path).startsWith('.'))
          entity,
    ]..sort((a, b) => a.path.compareTo(b.path));
  } on FileSystemException catch (e) {
    logWarning('scanCustomTemplates: map niet leesbaar', e);
    return [
      CustomTemplate(
        path: dir.path,
        title: customTemplatesDirName,
        library: library,
        problem: CustomTemplateProblem.unreadable,
      ),
    ];
  }
  final found = <CustomTemplate>[
    for (final file in files.take(_maxTemplatesPerLibrary))
      await _inspectFile(file, library),
  ];
  return found..sort((a, b) => a.title.compareTo(b.title));
}

Future<CustomTemplate> _inspectFile(File file, LibraryFolder library) async {
  final read = await _readTemplateFile(file);
  final source = read.source;
  if (source == null) {
    return CustomTemplate(
      path: file.path,
      title: p.basenameWithoutExtension(file.path),
      library: library,
      problem: read.problem,
    );
  }
  return describeCustomTemplate(
    path: file.path,
    source: source,
    library: library,
  );
}

/// Beoordeelt de inhoud van één sjabloon: soort, titel en of het bruikbaar is.
/// Losgetrokken van de schijf zodat de regels zonder bestanden te toetsen zijn.
CustomTemplate describeCustomTemplate({
  required String path,
  required String source,
  required LibraryFolder library,
}) {
  final markdown = MarkdownService();
  final kind = markdown.sniffFrontmatter(source).marp
      ? MarkdownKind.presentation
      : MarkdownKind.document;
  final headings = buildMarkdownOutline(source);
  final title = headings.isEmpty
      ? p.basenameWithoutExtension(path)
      : headings.first.title;
  CustomTemplateProblem? problem;
  // Leeg is: niets ná de front matter. Alleen `marp: true` en een thema
  // levert een deck met één lege dia op — dat is geen sjabloon maar een
  // vergissing, en die hoort de gebruiker te zien.
  if (MarkdownDocument.parse(source).body.trim().isEmpty) {
    problem = CustomTemplateProblem.empty;
  } else if (kind.isPresentation) {
    try {
      final deck = markdown.parseDeck(source);
      if (deck == null || deck.slides.isEmpty) {
        problem = CustomTemplateProblem.noSlides;
      }
    } catch (e, s) {
      logError('describeCustomTemplate: parseDeck', e, s);
      problem = CustomTemplateProblem.noSlides;
    }
  }
  return CustomTemplate(
    path: path,
    title: title,
    library: library,
    kind: kind,
    problem: problem,
  );
}

/// Leest een sjabloon opnieuw van schijf, op het moment dat het gebruikt
/// wordt — het kan sinds de scan gewijzigd of verdwenen zijn. Gooit een
/// [CustomTemplateException] wanneer het niet (meer) te lezen is.
Future<String> readCustomTemplate(CustomTemplate template) async {
  final read = await _readTemplateFile(File(template.path));
  final source = read.source;
  if (source == null) throw CustomTemplateException(read.problem!);
  return source;
}

/// Een sjabloon dat niet te lezen of niet te gebruiken is.
class CustomTemplateException implements Exception {
  const CustomTemplateException(this.problem);
  final CustomTemplateProblem problem;

  @override
  String toString() => 'CustomTemplateException(${problem.name})';
}

/// Schrijft [source] als nieuw sjabloon in de sjabloonmap van [library] en
/// levert het pad. De map ontstaat hier, bij het eerste sjabloon. Een bestaand
/// sjabloon wordt nooit overschreven: bezette namen krijgen een volgnummer.
/// De inhoud gaat ongewijzigd mee, ook relatieve paden — die wijzen na een
/// nieuw deck of document naar dezelfde plek naast het nieuwe bestand.
Future<String> saveCustomTemplate(
  LibraryFolder library, {
  required String name,
  required String source,
}) async {
  final dir = Directory(customTemplatesDir(library));
  await dir.create(recursive: true);
  final file = await _claimFreeFile(
    dir,
    sanitizeFilename(name, fallback: 'template'),
  );
  try {
    await writeStringAtomic(file, source);
  } on FileSystemException {
    // Geen half sjabloon achterlaten: een leeg bestand zou bij de volgende
    // scan als kapot verschijnen.
    try {
      await file.delete();
    } on FileSystemException catch (e) {
      logWarning('saveCustomTemplate: opruimen mislukt', e);
    }
    rethrow;
  }
  return file.path;
}

/// Kopieert het `.md` op [sourcePath] naar de sjabloonmap van [library]. Een
/// bestand dat geen bruikbaar sjabloon is wordt niet gekopieerd; de gebruiker
/// krijgt dan de reden in plaats van een kapotte regel in de lijst.
Future<String> importCustomTemplate(
  LibraryFolder library,
  String sourcePath,
) async {
  final read = await _readTemplateFile(File(sourcePath));
  final source = read.source;
  if (source == null) throw CustomTemplateException(read.problem!);
  final problem = describeCustomTemplate(
    path: sourcePath,
    source: source,
    library: library,
  ).problem;
  if (problem != null) throw CustomTemplateException(problem);
  return saveCustomTemplate(
    library,
    name: p.basenameWithoutExtension(sourcePath),
    source: source,
  );
}

/// Claimt `<stem>.md`, of `<stem>_2.md` enzovoort wanneer die naam bezet is.
/// Exclusief aanmaken (O_EXCL), zodat een tweede venster dat tegelijk opslaat
/// nooit hetzelfde bestand overschrijft.
Future<File> _claimFreeFile(Directory dir, String stem) async {
  for (var i = 1; i <= 999; i++) {
    final file = File(p.join(dir.path, i == 1 ? '$stem.md' : '${stem}_$i.md'));
    if (await file.exists()) continue;
    try {
      await file.create(exclusive: true);
      return file;
    } on FileSystemException {
      if (!await file.exists()) rethrow;
    }
  }
  throw FileSystemException('Geen vrije sjabloonnaam', p.join(dir.path, stem));
}

Future<({String? source, CustomTemplateProblem? problem})> _readTemplateFile(
  File file,
) async {
  try {
    if (await file.length() > FileService.maxDeckMarkdownBytes) {
      return (source: null, problem: CustomTemplateProblem.tooLarge);
    }
    final text = utf8.decode(await file.readAsBytes());
    // Een BOM aan het begin verbergt de front matter voor de soortbepaling.
    return (
      source: text.startsWith('\uFEFF') ? text.substring(1) : text,
      problem: null,
    );
  } on FormatException {
    return (source: null, problem: CustomTemplateProblem.notText);
  } on FileSystemException catch (e) {
    logWarning('customTemplate: bestand niet leesbaar', e);
    return (source: null, problem: CustomTemplateProblem.unreadable);
  }
}
