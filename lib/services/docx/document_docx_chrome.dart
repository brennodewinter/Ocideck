import '../../utils/hex_color.dart';
import 'markdown_to_docx.dart';

/// `word/header1.xml` of `word/footer1.xml`: elke chrome-regel een alinea
/// in de bandstijl, met inline-markdown als runs (#3166).
String buildDocxBandXml(
  String tag,
  String text, {
  bool showPageNumber = false,
  String? pageNumberColor,
}) {
  final lines = text.isEmpty
      ? ''
      : text
            .split('\n')
            .map(
              (line) =>
                  '<w:p><w:pPr><w:pStyle w:val="${tag == 'hdr' ? 'Header' : 'Footer'}"/></w:pPr>'
                  '${markdownToDocxInline(line)}</w:p>',
            )
            .join();
  final runColor = pageNumberColor == null
      ? ''
      : '<w:rPr><w:color w:val="${hexRgbTriplet(pageNumberColor)}"/></w:rPr>';
  final pageNumber =
      '<w:p><w:pPr><w:pStyle w:val="Footer"/>'
      '<w:jc w:val="right"/></w:pPr>'
      '<w:fldSimple w:instr=" PAGE "><w:r>$runColor<w:t>1</w:t></w:r></w:fldSimple>'
      '</w:p>';
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<w:$tag xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '$lines${showPageNumber ? pageNumber : ''}'
      '</w:$tag>';
}
