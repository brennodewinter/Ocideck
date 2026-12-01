// Part of the marp_html_service library — see ../marp_html_service.dart.
//
// Het script dat in het geopende document de ingesloten markdown omzet: marked,
// DOMPurify, highlight.js, mermaid, MathJax, en het terugzetten van de
// ingesloten afbeeldingen. Uitgetild uit de hoofdbibliotheek voor de
// bestandsgrootte-ratchet.
part of '../marp_html_service.dart';

/// De labels die het renderscript in het document zet, als JSON. Het script
/// is vaste, vendorloze code; alleen deze woorden zijn zichtbare tekst en gaan
/// dus door [AppLocalizations.d]. Een `</script` in een vertaling wordt door
/// [_guardScript] afgevangen, net als bij de bibliotheken.
String _renderScriptLabels() {
  const l10n = AppLocalizations(Locale('nl'));
  return jsonEncode({
    'mermaidFailed': l10n.d('Dit diagram kon niet worden getekend'),
    'mermaidSource': l10n.d('Brontekst van het diagram'),
  });
}

/// Het script dat de ingesloten markdown in het geopende document omzet.
///
/// Een functie en geen constante, omdat de zichtbare woorden erin
/// gelokaliseerd worden (zie [_renderScriptLabels]) en omdat de ingesloten
/// afbeeldingen als [dataUris] meegaan — één keer, hoe vaak een dia er ook
/// naar verwijst. In documentmodus worden de diagrammen op dezelfde manier
/// als in de lezer en PDF-export opgemaakt.
String _renderScript(
  List<String> dataUris, {
  ThemeProfile? theme,
  String? documentMarkdown,
}) =>
    'var OCIDECK_L=${_renderScriptLabels()};\n'
    'var OCIDECK_IMG=${jsonEncode(dataUris)};\n'
    'var OCIDECK_HEADING_ANCHORS=${jsonEncode(documentMarkdown == null ? [] : HeadingAnchorIndex(markdownHeadings(documentMarkdown).map((h) => h.text), plainText: true).entries.map((e) => e.toJson()).toList())};\n'
    'var OCIDECK_MERMAID_THEME=${jsonEncode(theme == null || documentMarkdown != null ? <String, Object>{} : {'themeVariables': mermaidThemeVariablesFor(theme)})};\n'
    'var OCIDECK_MERMAID_SOURCES=new Map(${jsonEncode(theme == null || documentMarkdown == null ? [] : _documentMermaidSources(documentMarkdown, theme))});\n'
    '$_renderScriptBody';

/// Match op de inhoud van het codeblok. Zo blijft de Markdown in de export
/// bruikbaar en kan een foutmelding de eigenlijke bron tonen.
List<List<String>> _documentMermaidSources(
  String markdown,
  ThemeProfile theme,
) {
  if (!markdown.contains('mermaid')) return const [];
  final sources = <String, String>{};
  final nodes = md.Document(
    encodeHtml: false,
    extensionSet: md.ExtensionSet.gitHubFlavored,
  ).parse(markdown);
  void visit(md.Node node) {
    if (node is! md.Element) return;
    if (node.tag == 'code' && node.attributes['class'] == 'language-mermaid') {
      final source = node.textContent.trim();
      sources.putIfAbsent(source, () => mermaidWithThemeColors(source, theme));
      return;
    }
    node.children?.forEach(visit);
  }

  nodes.forEach(visit);
  return [
    for (final entry in sources.entries) [entry.key, entry.value],
  ];
}

const _renderScriptBody = r'''
(function(){
// Defence-in-depth: mermaid injects its SVG into the DOM AFTER DOMPurify has
// run on the markdown, so sanitise the produced SVG ourselves too (mirrors
// the in-app sanitize_svg.dart). Mermaid also runs with securityLevel strict.
function sanitizeMermaid(){
  if(!window.DOMPurify)return;
  document.querySelectorAll('.mermaid svg').forEach(function(svg){
    try{
      var clean=DOMPurify.sanitize(svg.outerHTML,{USE_PROFILES:{svg:true,svgFilters:true}});
      var tpl=document.createElement('template');tpl.innerHTML=clean;
      var node=tpl.content.firstElementChild;
      if(node)svg.replaceWith(node);
    }catch(e){}
  });
}
if(window.marked&&marked.setOptions){marked.setOptions({gfm:true,breaks:false});}
function embeddedImage(index){
  var uri=OCIDECK_IMG[index];
  return typeof uri==='string'&&uri.indexOf('data:image/')===0?uri:null;
}
function appendMarkdown(target,html,source){
  if(!window.DOMPurify){target.textContent=source;return;}
  // Vervang afbeeldingsverwijzingen in het gesaniteerde fragment voordat de
  // browser ze als bronnen van het geopende document kan behandelen.
  var fragment=DOMPurify.sanitize(html,{RETURN_DOM_FRAGMENT:true});
  fragment.querySelectorAll('img[src^="#ocideck-img-"]').forEach(function(el){
    var match=el.getAttribute('src').match(/^#ocideck-img-(\d+)$/);
    var uri=match&&embeddedImage(match[1]);
    if(uri){el.setAttribute('src',uri);}
    else{el.removeAttribute('src');}
  });
  target.appendChild(fragment);
}
// section.slide (dia-modus) én section.document (doorlopende documentmodus):
// beide dragen hun body als inerte markdown-payload en worden hier client-side
// door marked+DOMPurify gerenderd — de enige renderroute.
document.querySelectorAll('section.slide,section.document').forEach(function(sec){
  var holder=sec.querySelector('script[type="text/markdown"]');
  var src=holder?holder.textContent:'';
  // De ontsnapping uit _guardMarkdown terugdraaien: die bestaat alleen om de
  // HTML-tokenizer binnen dit script-element te houden, niet om de markdown
  // te veranderen.
  src=src.split('<\\/').join('</').split('<\\!--').join('<!--');
  var div=document.createElement('div');div.className='content';
  var html;
  if(window.marked&&window.DOMPurify&&sec.classList.contains('document')&&src.includes('<!-- ocideck:plain_table v1 -->')){
    var tokens=marked.lexer(src);
    for(var i=0;i+1<tokens.length;i++){
      if(tokens[i].type!=='html'||typeof tokens[i].raw!=='string'||tokens[i].raw.trim()!=='<!-- ocideck:plain_table v1 -->'||
         !tokens[i].raw.endsWith('\n')||tokens[i].raw.endsWith('\n\n')||
         tokens[i+1].type!=='table')continue;
      // Render just this table from its parsed token. The original content
      // has never entered the live DOM, and still goes through DOMPurify.
      tokens[i+1]={type:'html',text:marked.parser([tokens[i+1]]).replace(
        '<table>','<table class="ocideck-plain-table">')};
    }
    html=marked.parser(tokens);
  }else{
    html=window.marked?marked.parse(src):src;
  }
  appendMarkdown(div,html,src);
  // De index komt uit Dart, dezelfde bron als TOC, lezer en PDF. Expliciete
  // HTML-id's blijven staan; extra doelen worden als veilige DOM-nodes gezet.
  if(sec.classList.contains('document')){
    var usedIds=new Set(Array.from(div.querySelectorAll('[id]')).map(function(n){return n.id;}));
    var cursor=0;
    div.querySelectorAll('h1,h2,h3,h4,h5,h6').forEach(function(heading){
      if(heading.closest('blockquote,li,td,th')||heading.id)return;
      var entry=OCIDECK_HEADING_ANCHORS[cursor];
      if(!entry||entry.title.trim()!==heading.textContent.trim())return;
      cursor++;
      if(!heading.id&&!usedIds.has(entry.id)){heading.id=entry.id;usedIds.add(entry.id);}
      [entry.id].concat(entry.aliases).forEach(function(id){
        if(usedIds.has(id))return;
        var anchor=document.createElement('span');anchor.id=id;
        heading.before(anchor);usedIds.add(id);
      });
    });
  }
  sec.innerHTML='';sec.appendChild(div);
});
// Het afdrukraam (zie .print-frame in de CSS). Een doorlopend document dat je
// afdrukt hoort op ELKE pagina zijn kop- en voetband te dragen, en de tekst
// hoort er niet onder te verdwijnen. Alleen een tabel met thead/tfoot doet
// allebei: een afdrukmotor herhaalt die groepen per pagina én houdt er ruimte
// voor vrij. De inhoud wordt hier alleen verplaatst — alles is dan al door
// DOMPurify gegaan, er komt geen nieuwe HTML bij — en `role="presentation"`
// houdt dit raam uit de voorleesvolgorde van een schermlezer.
document.querySelectorAll('section.document > .content').forEach(function(content){
  var header=content.querySelector('.document-header');
  var footer=content.querySelector('.document-footer');
  if(!header&&!footer)return;
  var table=document.createElement('table');
  table.className='print-frame';table.setAttribute('role','presentation');
  function band(group,node){
    var section=document.createElement(group);
    var row=document.createElement('tr');
    var cell=document.createElement('td');
    cell.appendChild(node);row.appendChild(cell);section.appendChild(row);
    table.appendChild(section);
  }
  if(header)band('thead',header);
  if(footer)band('tfoot',footer);
  var body=document.createElement('tbody');
  var bodyRow=document.createElement('tr');
  var bodyCell=document.createElement('td');
  while(content.firstChild)bodyCell.appendChild(content.firstChild);
  bodyRow.appendChild(bodyCell);body.appendChild(bodyRow);table.appendChild(body);
  content.appendChild(table);
});
// Een tijdlijn blijft in de bron een gewone tabel. Pas na de veilige Markdown-
// render wordt alleen een expliciet gemarkeerde tabel naar semantische HTML
// geprojecteerd; alle celinhoud is dan al door DOMPurify gegaan.
function ocideckTimelineMoment(value){
  var source=(value||'').trim();
  if(!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2}(?:\.\d{1,6})?)?(?:Z|[+-]\d{2}:\d{2})$/i.test(source))return null;
  var instant=new Date(source);if(Number.isNaN(instant.getTime()))return null;
  function pad(n){return String(n).padStart(2,'0');}
  var offset=-instant.getTimezoneOffset();
  var sign=offset<0?'-':'+';var absolute=Math.abs(offset);
  return instant.getFullYear()+'-'+pad(instant.getMonth()+1)+'-'+pad(instant.getDate())+' '+pad(instant.getHours())+':'+pad(instant.getMinutes())+' UTC'+sign+pad(Math.floor(absolute/60))+':'+pad(absolute%60);
}
document.querySelectorAll('.document .ocideck-timeline-marker').forEach(function(marker){
  var table=marker.nextElementSibling;
  if(!table||table.tagName!=='TABLE')return;
  var headers=Array.from(table.querySelectorAll('thead th'));
  if(headers.length<2||headers.length>3)return;
  var list=document.createElement('ol');list.className='ocideck-timeline';
  table.querySelectorAll('tbody tr').forEach(function(row){
    var cells=row.querySelectorAll('td');if(cells.length<2)return;
    var item=document.createElement('li');
    var time=document.createElement('div');time.className='ocideck-timeline-time';
    var timeLabel=document.createElement('div');timeLabel.className='ocideck-timeline-label';timeLabel.textContent=headers[0].textContent||'';time.appendChild(timeLabel);
    var timeValue=document.createElement('div');var localMoment=ocideckTimelineMoment(cells[0].textContent);if(localMoment===null){timeValue.innerHTML=cells[0].innerHTML;}else{timeValue.textContent=localMoment;}time.appendChild(timeValue);
    var card=document.createElement('article');card.className='ocideck-timeline-card';
    var eventLabel=document.createElement('div');eventLabel.className='ocideck-timeline-label';eventLabel.textContent=headers[1].textContent||'';card.appendChild(eventLabel);
    var event=document.createElement('div');event.className='ocideck-timeline-event';event.innerHTML=cells[1].innerHTML;card.appendChild(event);
    if(cells.length>2&&cells[2].textContent.trim()){
      var meta=document.createElement('div');meta.className='ocideck-timeline-meta';
      var label=document.createElement('strong');label.textContent=(headers[2].textContent||'')+': ';meta.appendChild(label);
      var value=document.createElement('span');value.innerHTML=cells[2].innerHTML;meta.appendChild(value);card.appendChild(meta);
    }
    item.appendChild(time);item.appendChild(card);list.appendChild(item);
  });
  marker.replaceWith(list);table.remove();
});
// Achtergronden delen dezelfde lijst als de overige ingesloten afbeeldingen.
document.querySelectorAll('section.slide').forEach(function(sec){
  var bgUri=embeddedImage(sec.dataset.marpBgIndex);
  if(bgUri){sec.style.backgroundImage='url("'+bgUri+'")';}
  var img=sec.querySelector('img');
  if(!img)return;
  if(sec.dataset.marpBgFit==='contain')img.style.objectFit='contain';
  if(sec.dataset.marpBgFilter)img.style.filter=sec.dataset.marpBgFilter;
});
function renderMarpChrome(sec,position){
  var source=sec.querySelector('.marp-'+position+'-source');
  if(!source)source=document.querySelector('main > .marp-'+position+'-source');
  if(!source)return;
  var node=document.createElement(position);
  node.className='marp-'+position;
  var markdown=source.dataset.markdown||'';
  // Meerregelige kop/foot: parseInline laat de regeleinden vallen (#3165);
  // de blok-parse levert <p>-regels en de css zet hun marge op nul.
  var html=window.marked
    ?(markdown.indexOf('\n')>=0?marked.parse(markdown):marked.parseInline(markdown))
    :markdown;
  appendMarkdown(node,html,markdown);
  if(source.parentElement===sec||sec.contains(source))source.replaceWith(node);
  else sec.appendChild(node);
  // Een kop hoger dan de standaard padding duwt de inhoud omlaag — zelfde
  // band als de app er voor de inhoud reserveert, hier na layout gemeten.
  if(position==='header'){
    var needed=18+node.offsetHeight+8;
    if(needed>48)sec.style.paddingTop=needed+'px';
  }
}
function fitMarpHeading(sec){
  var heading=sec.querySelector('h1,h2,h3,h4,h5,h6');
  if(!heading)return;
  var size=parseFloat(getComputedStyle(heading).fontSize)||48;
  var available=heading.parentElement?heading.parentElement.clientWidth:0;
  var measured=heading.scrollWidth;
  if(available>0&&measured>0){
    size=Math.max(16,Math.min(240,size*available/measured));
    heading.style.fontSize=size+'px';
  }
}
document.querySelectorAll('section.slide').forEach(function(sec){
  renderMarpChrome(sec,'header');renderMarpChrome(sec,'footer');
  if(sec.classList.contains('marp-heading-fit'))fitMarpHeading(sec);
});
var originalMermaidSources=new WeakMap();
document.querySelectorAll('code.language-mermaid').forEach(function(code){
  var pre=code.closest('pre');if(!pre)return;
  var holder=document.createElement('pre');holder.className='mermaid';
  var source=code.textContent;
  originalMermaidSources.set(holder,source);
  holder.textContent=OCIDECK_MERMAID_SOURCES.get(source.trim())||source;
  pre.replaceWith(holder);
});
if(window.hljs){document.querySelectorAll('pre code').forEach(function(el){try{hljs.highlightElement(el);}catch(e){}});}
// Een diagram dat mermaid niet kan lezen wordt een leesbare melding IN het
// document. De ontvanger van een export heeft geen console: zonder dit zag hij
// mermaids eigen Engelse bom-plaatje ("Syntax error in text") zonder enige
// aanwijzing wélk diagram het betrof of wat eraan mankeerde, en de auteur zag
// helemaal niets. Alles gaat via textContent, dus de brontekst van het
// diagram kan hier nooit opmaak of markup worden.
function mermaidNotice(pre,err){
  var box=document.createElement('div');box.className='mermaid-error';
  var title=document.createElement('p');
  title.className='mermaid-error-title';
  title.textContent=OCIDECK_L.mermaidFailed;
  box.appendChild(title);
  var detail=err&&err.message?String(err.message):'';
  if(detail){
    var d=document.createElement('pre');
    d.className='mermaid-error-detail';d.textContent=detail;
    box.appendChild(d);
  }
  var label=document.createElement('p');
  label.className='mermaid-error-label';
  label.textContent=OCIDECK_L.mermaidSource;
  var src=document.createElement('pre');
  src.className='mermaid-error-source';src.textContent=originalMermaidSources.get(pre)||pre.textContent;
  box.appendChild(label);box.appendChild(src);
  pre.replaceWith(box);
}
function noticeForUnrendered(err){
  document.querySelectorAll('pre.mermaid').forEach(function(pre){
    if(!pre.querySelector('svg'))mermaidNotice(pre,err);
  });
}
function runMermaid(){
  // htmlLabels UIT, per diagramsoort én globaal. Mermaid tekent labels
  // anders in een <foreignObject> met HTML erin, en juist dat element haalt
  // de sanitisatie hieronder weg (het is de plek waar HTML een SVG binnen kan
  // komen). Het resultaat waren lege vakjes en pijlen zonder één woord erbij
  // — een diagram dat er wél stond maar niets meer zei.
  mermaid.initialize(Object.assign({startOnLoad:false,securityLevel:'strict',
    htmlLabels:false,flowchart:{htmlLabels:false},class:{htmlLabels:false}},
    OCIDECK_MERMAID_THEME));
  // Elk diagram eerst apart laten controleren. Zo tekent mermaid zijn eigen
  // foutplaatje niet, blijft een kapot diagram beperkt tot zijn eigen dia, en
  // draait de sanitisatie hieronder ALTIJD — bij de oude stille catch sloeg
  // die voor het hele document over zodra er één diagram omviel, ook voor de
  // diagrammen die het wél deden.
  var checked=[];
  document.querySelectorAll('pre.mermaid').forEach(function(pre){
    checked.push(Promise.resolve()
      .then(function(){return mermaid.parse(pre.textContent);})
      .catch(function(e){mermaidNotice(pre,e);}));
  });
  return Promise.all(checked)
    .then(function(){return mermaid.run();})
    .catch(noticeForUnrendered)
    .then(sanitizeMermaid);
}
if(window.mermaid){try{runMermaid();}catch(e){noticeForUnrendered(e);}}
if(window.MathJax&&MathJax.typesetPromise){MathJax.typesetPromise();}
})();
''';
