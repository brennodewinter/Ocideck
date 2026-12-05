// Part of the slide_preview library — see ../slide_preview.dart.
// Split out for navigability (image rendering helpers, captions & placeholders); all imports live in the main
// library file. These top-level preview classes/helpers relocate verbatim
// from media_previews.dart — same library, no behaviour change.
part of '../slide_preview.dart';

/// Rendert een afbeelding met zoomfactor op basis van BoxFit.contain.
///   imageSize = 0   → cover (Marp-standaard, vult frame, snijdt bij)
///   imageSize = 100 → volledige afbeelding zichtbaar (contain, evt. randen)
///   imageSize > 100 → inzoomen: groter dan contain, bijgesneden door ClipRect
///   imageSize < 100 → nog meer uitzoomen: afbeelding kleiner dan contain
Widget _zoomedImage(
  BuildContext context,
  String imagePath,
  String? projectPath,
  int imageSize, {
  Color bgColor = Colors.black,
  Alignment alignment = Alignment.center,
  String? semanticLabel,
}) {
  if (imageSize == 0) {
    return _resolvedImage(
      context,
      imagePath,
      projectPath,
      // Cover crops the overflow; honour the focal point so the author can pick
      // which part of the picture stays in view instead of always centring.
      alignment: alignment,
      semanticLabel: semanticLabel,
    ); // BoxFit.cover standaard
  }
  // Clamp here: imageZoom is parsed without bounds (markdown_service_parse.dart
  // does a bare int.tryParse), so this is the only guard against an extreme
  // value producing a huge layout box.
  final scale = imageSize.clamp(0, 400) / 100.0;
  // Size the image box to `scale` × the available area and let BoxFit.contain
  // fit the picture inside it. OverflowBox lets the child exceed the parent's
  // constraints — Align+SizedBox would silently clamp back to the slot (#1813).
  // No Transform.scale: a transform layer renders blank in RepaintBoundary
  // .toImage (used for exports), so the box-size approach is more reliable.
  return ClipRect(
    child: ColoredBox(
      color: _contentBackground(context, bgColor),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final boxW = constraints.maxWidth * scale;
          final boxH = constraints.maxHeight * scale;
          return OverflowBox(
            minWidth: boxW,
            maxWidth: boxW,
            minHeight: boxH,
            maxHeight: boxH,
            alignment: alignment,
            child: _resolvedImage(
              context,
              imagePath,
              projectPath,
              fit: BoxFit.contain,
              semanticLabel: semanticLabel,
            ),
          );
        },
      ),
    ),
  );
}

/// Alt text for a content image (WCAG 1.1.1): the per-usage [altText] when the
/// author set one (AI_ASSIST §6.1), else the visible caption, else a generic
/// "image" so a screen reader still announces that a picture is present (the
/// slide-quality analyzer nudges adding alt-text). Background/decorative images
/// pass `null` and stay out of the semantics tree.
String imageSemanticsLabel(
  BuildContext context,
  String caption, {
  String altText = '',
}) {
  final alt = altText.trim();
  if (alt.isNotEmpty) return alt;
  final text = caption.trim();
  return text.isEmpty ? context.l10n.d('Afbeelding') : text;
}

/// De plaatshouder voor een afbeelding die niet geladen kon worden — behalve
/// voor een vertrouwd asset (het thema-logo), dat stil wegvalt.
///
/// Een thema-logo is een merk-overlay die op élke dia van élk deck ligt. Kan het
/// bestand niet worden geresolveerd (een geïmporteerd stijlprofiel zonder zijn
/// logo, een gestript build-asset), dan hoort het weg te vallen in plaats van
/// een 'Bestand niet gevonden'-vlak op iedere geëxporteerde pagina te stampen
/// (#1174). Een ontbrekende *inhouds*afbeelding blijft wél zichtbaar — vandaar
/// dat dit alleen voor het vertrouwde asset geldt.
Widget _failedImage(
  BuildContext context,
  bool trustedAsset,
  ImagePlaceholderReason reason,
) =>
    trustedAsset ? const SizedBox.shrink() : _imagePlaceholder(context, reason);

Widget _resolvedImage(
  BuildContext context,
  String imagePath,
  String? projectPath, {
  BoxFit fit = BoxFit.cover,
  Alignment alignment = Alignment.center,
  bool trustedAsset = false,
  String? semanticLabel,
  bool applyMarpStyle = true,
}) {
  final marpStyle = applyMarpStyle
      ? SlideLinkScope.marpStyleOf(context)
      : const MarpStyle();
  if (fit == BoxFit.cover && marpStyle.imageFit == 'contain') {
    fit = BoxFit.contain;
  }

  Widget styled(Widget child) =>
      applyMarpStyle && !trustedAsset && marpStyle.imageFilters.isNotEmpty
      ? MarpFilteredImage(filters: marpStyle.imageFilters, child: child)
      : child;

  Widget failed(ImagePlaceholderReason reason) =>
      _failedImage(context, trustedAsset, reason);

  if (imagePath.isEmpty) {
    // Een leeg pad heeft twee heel verschillende betekenissen, en alleen de
    // scope weet welke: de auteur heeft nog niets gekozen, óf de projectie
    // heeft de afbeelding weggehaald. Zie `SlideLinkScope.mediaRedacted`.
    return _imagePlaceholder(
      context,
      SlideLinkScope.mediaRedactedOf(context)
          ? ImagePlaceholderReason.redacted
          : ImagePlaceholderReason.noImage,
    );
  }

  // Méégebundelde asset (ingebouwde stijlprofielen, bv. het LibreKAT-logo):
  // rendert op elk platform, ook op web waar geen bestandssysteem bestaat.
  if (isBundledAssetPath(imagePath)) {
    return styled(
      Image(
        image: cappedBundledAssetImage(bundledAssetKey(imagePath)),
        fit: fit,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
        errorBuilder: (context, error, stackTrace) =>
            failed(ImagePlaceholderReason.missing),
      ),
    );
  }

  // In-memory afbeelding (webversie): een `mem:`-pad wijst naar bytes in de
  // WebAssetStore in plaats van naar een bestand.
  final memoryImage = _memoryImage(
    context,
    imagePath,
    fit: fit,
    alignment: alignment,
    semanticLabel: semanticLabel,
    styled: styled,
    failed: failed,
  );
  if (memoryImage != null) return memoryImage;

  // Online afbeelding: render live via NetworkImage (zelfde decode-cap als
  // bestanden), maar alleen als de remote-media-gate open staat én de URL door
  // de SSRF-gate komt. Anders een placeholder met de URL.
  if (VideoSource.looksLikeUrl(imagePath)) {
    return _resolvedRemoteImage(
      context,
      imagePath,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
      styled: styled,
      failed: failed,
    );
  }

  // The logo is trusted style-profile config and may live outside the opened
  // deck's project folder; slide images stay project-contained (untrusted deck
  // content must not read arbitrary files).
  final resolved = trustedAsset
      ? resolveTrustedAssetPath(imagePath, projectPath)
      : resolveSlideAssetPath(imagePath, projectPath);
  if (resolved == null) {
    // Een deck dat via een URL is geopend (web `?deck=`, URL-import) heeft
    // geen projectPath; een relatief pad wijst dan naar een bestand nàást het
    // deck op die server (#2282). De remote-media-schakelaar staat hierbuiten
    // om dezelfde reden dat een bestand naast het deck op schijf hem ook niet
    // vraagt: de bytes komen van precies de host die de gebruiker voor het
    // deck aanwees. Het thema-logo (trustedAsset) is app-config en mag nooit
    // iets van de deck-server halen.
    final deckImage = trustedAsset
        ? null
        : _deckAssetImage(
            context,
            imagePath,
            fit: fit,
            alignment: alignment,
            semanticLabel: semanticLabel,
            styled: styled,
            failed: failed,
          );
    // Op web bestaat er geen bestandssysteem: het bestand is er domweg niet.
    // Op desktop kan dit alleen door de containment-grens komen.
    return deckImage ??
        failed(
          kIsWeb
              ? ImagePlaceholderReason.missing
              : ImagePlaceholderReason.outsideDeck,
        );
  }
  return _localFileImage(
    context,
    resolved,
    // Een vertrouwd asset (thema-logo) is app-config en kan bewust búiten het
    // project liggen; voor de rest dwingt de loader de deckgrens af.
    projectPath: trustedAsset ? null : projectPath,
    fit: fit,
    alignment: alignment,
    semanticLabel: semanticLabel,
    styled: styled,
    failed: failed,
  );
}

/// Afbeelding van een gecontroleerd lokaal pad. Cap de decode zodat een
/// enorm (mogelijk onbetrouwbaar) beeld het geheugen niet leegtrekt. De
/// strook houdt 512 px (#612). Andere oppervlakken ronden het vak af op
/// 1024, 2048 of 4096, en een GIF die in die trede past blijft animeren
/// (#2625). Een telefoonfoto op bronresolutie kost anders tientallen MiB
/// per oppervlak.
///
/// De version-teller forceert een cache-miss nadat een afbeelding op schijf
/// is herschreven (bv. na rotatie in de crop-dialoog) — zonder dit blijft de
/// Image-widget de oude decode tonen omdat de provider `==` niet verandert.
///
/// De symlink-containment zit *in* de byte-lezing van de provider
/// ([readContainedImageBytes]): één async realpath per decode in plaats van
/// twee synchrone per build (#2624). Een pad dat het project ontsnapt werpt
/// daar [ProjectEscapeException], die hier de `outsideDeck`-placeholder kiest
/// — hetzelfde zichtbare antwoord als de oude build-tijd-controle.
Widget _localFileImage(
  BuildContext context,
  String resolved, {
  String? projectPath,
  required BoxFit fit,
  required Alignment alignment,
  required String? semanticLabel,
  required Widget Function(Widget child) styled,
  required Widget Function(ImagePlaceholderReason reason) failed,
}) {
  if (isSvgImagePath(resolved)) {
    return styled(
      SafeSvgImage.file(
        resolved,
        projectPath: projectPath,
        fit: fit,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: semanticLabel,
        errorBuilder: (_) => failed(ImagePlaceholderReason.missing),
        errorBuilderWithCause: (_, error) => failed(
          error is ProjectEscapeException
              ? ImagePlaceholderReason.outsideDeck
              : ImagePlaceholderReason.missing,
        ),
      ),
    );
  }
  final version = imageVersionOf(resolved);
  return ResolvedDecodeImage(
    explicitEdge: SlideLinkScope.decodeMaxEdgeOf(context),
    imageFor: (plan) => plan.hardResize
        ? boundedFileImage(
            File(resolved),
            plan.edge,
            version: version,
            projectPath: projectPath,
          )
        : cappedFileImage(
            File(resolved),
            version: version,
            projectPath: projectPath,
            maxEdge: plan.edge,
          ),
    child: (image) => styled(
      RetryingImage(
        image: image,
        fit: fit,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: semanticLabel,
        // Keep showing the previous frame while the next image decodes. Without
        // this the widget paints nothing for a frame on a source change, which
        // shows up as a black flash between slides — fatal when recording video.
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => failed(
          error is ProjectEscapeException
              ? ImagePlaceholderReason.outsideDeck
              : ImagePlaceholderReason.missing,
        ),
      ),
    ),
  );
}

Uint8List? _inlineImageBytes(String path) {
  if (path.length > 12 * 1024 * 1024) return null;
  try {
    final data = UriData.parse(path);
    if (!data.isBase64 ||
        !const {
          'image/png',
          'image/jpeg',
          'image/gif',
          'image/webp',
          'image/svg+xml',
        }.contains(data.mimeType))
      return null;
    return data.contentAsBytes();
  } on FormatException catch (error) {
    return null;
  }
}

/// `mem:`-pad (in-memory web-afbeelding): bytes uit de WebAssetStore i.p.v.
/// een bestand. Zelfde decode-cap; na een herlaad van de pagina is de store
/// leeg en toont dit de placeholder. Null → het pad was geen `mem:`-pad.
Widget? _memoryImage(
  BuildContext context,
  String imagePath, {
  required BoxFit fit,
  required Alignment alignment,
  required String? semanticLabel,
  required Widget Function(Widget child) styled,
  required Widget Function(ImagePlaceholderReason reason) failed,
}) {
  final embedded = imagePath.startsWith('data:image/');
  if (!embedded && !WebAssetStore.isMemPath(imagePath)) return null;
  final memBytes = embedded
      ? _inlineImageBytes(imagePath)
      : WebAssetStore.bytesFor(imagePath);
  if (memBytes == null) return failed(ImagePlaceholderReason.memoryGone);
  if (isSvgImagePath(imagePath) ||
      imagePath.startsWith('data:image/svg+xml;')) {
    return styled(
      SafeSvgImage.memory(
        memBytes,
        fit: fit,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        semanticLabel: semanticLabel,
        errorBuilder: (_) => failed(ImagePlaceholderReason.missing),
      ),
    );
  }
  return ResolvedDecodeImage(
    explicitEdge: SlideLinkScope.decodeMaxEdgeOf(context),
    imageFor: (plan) => cappedMemoryImage(memBytes, maxEdge: plan.edge),
    child: (image) => styled(
      Image(
        image: image,
        fit: fit,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
        errorBuilder: (context, error, stackTrace) =>
            failed(ImagePlaceholderReason.missing),
      ),
    ),
  );
}

/// Relatief pad in een via URL geopend deck: opgelost tegen de deck-URL uit
/// [DeckAssetScope] (#2282). [resolveDeckAssetUrl] houdt de uitkomst
/// same-origin én binnen de deckmap — deck-inhoud kan zo geen willekeurige
/// URL laten ophalen. Null → geen (geldige) deck-URL of pad in de scope.
Widget? _deckAssetImage(
  BuildContext context,
  String imagePath, {
  required BoxFit fit,
  required Alignment alignment,
  required String? semanticLabel,
  required Widget Function(Widget child) styled,
  required Widget Function(ImagePlaceholderReason reason) failed,
}) {
  final deckAsset = resolveDeckAssetUrl(
    imagePath,
    DeckAssetScope.maybeOf(context),
  );
  if (deckAsset == null) return null;
  return styled(
    RetryingImage(
      image: guardedNetworkImage(deckAsset),
      fit: fit,
      alignment: alignment,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) =>
          failed(ImagePlaceholderReason.remoteUnavailable),
    ),
  );
}

Widget _resolvedRemoteImage(
  BuildContext context,
  String imagePath, {
  required BoxFit fit,
  required Alignment alignment,
  required String? semanticLabel,
  required Widget Function(Widget child) styled,
  required Widget Function(ImagePlaceholderReason reason) failed,
}) {
  if (!SlideLinkScope.allowRemoteMediaOf(context)) {
    return _remoteBlockedPlaceholder(context, imagePath);
  }
  // Een host die naar een intern adres wijst is een SSRF-poging. Daarom wordt
  // het netwerkbeeld pas gebouwd nadat de asynchrone DNS-controle slaagt.
  return FutureBuilder<bool>(
    future: NetGuard.isAllowedRemoteUrlResolved(imagePath),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _imagePlaceholder(context, ImagePlaceholderReason.noImage);
      }
      if (snapshot.data != true) {
        return _remoteBlockedPlaceholder(context, imagePath);
      }
      return styled(
        RetryingImage(
          image: guardedNetworkImage(imagePath),
          fit: fit,
          alignment: alignment,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          semanticLabel: semanticLabel,
          // De bron kwam door de SSRF-poort, maar ophalen mislukte. Dat is iets
          // anders dan een lokaal bestand dat niet bestaat.
          errorBuilder: (context, error, stackTrace) =>
              failed(ImagePlaceholderReason.remoteUnavailable),
        ),
      );
    },
  );
}

Widget _captionOverlay(
  BuildContext context,
  String caption,
  double w, {
  double? right,
  double? bottom,
}) {
  final text = caption.trim();
  if (text.isEmpty) return const SizedBox.shrink();
  // Een copyright/bijschrift staat rechtsonder; als daar een TLP-markering
  // staat, schuift het bijschrift erboven zodat het niet wordt overschreven.
  final lift = SlideLinkScope.hasBottomTlpOf(context)
      ? _tlpVerticalReserve(w)
      : 0.0;
  return Positioned(
    right: right ?? w * _kTlpEdge,
    bottom: (bottom ?? _tlpBottomInset(w)) + lift,
    child: Container(
      constraints: BoxConstraints(maxWidth: w * 0.5),
      padding: EdgeInsets.symmetric(horizontal: w * 0.008, vertical: w * 0.005),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        textAlign: TextAlign.right,
        style: TextStyle(
          color: Colors.white,
          fontSize: w * 0.011,
          height: 1.25,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}

/// Waaróm online media niet live geladen wordt — de drie gevallen die elk een
/// eigen melding (en wel/geen instelling-sprong) verdienen.
enum RemoteBlockedReason {
  /// Op web blokkeert de browser externe media sowieso (de web-CSP), ongeacht de
  /// instelling. Aanzetten helpt daar niet.
  web,

  /// De instelling 'online media' staat uit (de desktop-standaard). Hier hoort
  /// de sprong naar Instellingen → Beveiliging.
  settingOff,

  /// De instelling staat aan, maar de bron-URL is door de beveiliging (de
  /// SSRF-gate) afgewezen. Aanzetten is al gebeurd; het ligt aan de URL.
  urlRejected,
}

/// Bepaalt de reden uit het platform en de instelling. Puur en publiek zodat een
/// test de drie gevallen — inclusief het web-geval dat onder `flutter test` niet
/// vanzelf ontstaat — kan vastpinnen zonder de widgetboom.
@visibleForTesting
RemoteBlockedReason remoteBlockedReasonFor({
  required bool isWeb,
  required bool allowRemoteMedia,
}) {
  if (isWeb) return RemoteBlockedReason.web;
  if (!allowRemoteMedia) return RemoteBlockedReason.settingOff;
  return RemoteBlockedReason.urlRejected;
}

/// Placeholder voor online media die niet live geladen wordt. Toont de URL zodat
/// de gebruiker ziet waar de media vandaan zou komen, plus een reden die past
/// bij wáárom het niet speelt — en, waar dat helpt, een sprong naar de
/// instelling (#852).
///
/// Drie situaties, elk met een eigen eerlijke reden:
///  * **web** — de browser blokkeert media van een externe bron, ongeacht de
///    instelling (de web-CSP van `web/index.html`). Aanzetten helpt daar niet,
///    dus geen knop; de melding benoemt het webspecifieke gedrag.
///  * **de instelling staat uit** — de gewone desktop-standaard, bewust uit voor
///    de privacy. Hier hoort de sprong naar Instellingen → Beveiliging, maar
///    alleen in de editor-preview (daar zet [SlideLinkScope.onEnableOnlineMedia]
///    de callback; in presenter/thumbnails/export/play-only is hij null).
///  * **de instelling staat aan maar de URL is geweigerd** — de SSRF-gate wees
///    de bron af. Aanzetten is al gebeurd; het ligt aan de URL, dus geen knop.
Widget _remoteBlockedPlaceholder(BuildContext context, String url) {
  final l10n = context.l10n;
  final reason = remoteBlockedReasonFor(
    isWeb: kIsWeb,
    allowRemoteMedia: SlideLinkScope.allowRemoteMediaOf(context),
  );

  final String title;
  String? detail;
  VoidCallback? onEnable;
  switch (reason) {
    case RemoteBlockedReason.web:
      title = l10n.d('Online media werkt niet in de webversie');
      detail = l10n.d(
        'De browser blokkeert media van een externe bron. Open deze presentatie in de app om online media te tonen.',
      );
    case RemoteBlockedReason.settingOff:
      title = l10n.d('Online media staat uit');
      // De sprong naar de instelling bestaat alleen in de editor-preview.
      onEnable = SlideLinkScope.onEnableOnlineMediaOf(context);
    case RemoteBlockedReason.urlRejected:
      title = l10n.d('Bron niet toegestaan');
      detail = l10n.d('Deze URL is door de beveiliging geweigerd.');
  }

  final tint = _placeholderTint(context);
  final fullPlaceholder = Container(
    color: _contentBackground(context, tint.fill),
    padding: const EdgeInsets.all(16),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, color: tint.icon, size: 32),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: tint.text,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          if (detail != null) ...[
            const SizedBox(height: 4),
            Text(
              detail,
              style: TextStyle(color: tint.icon, fontSize: 11),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 4),
          Text(
            url,
            style: TextStyle(color: tint.text, fontSize: 10),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (onEnable != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onEnable,
              icon: const Icon(Icons.settings_outlined, size: 16),
              label: Text(l10n.d('Aanzetten in instellingen')),
              // Const dia-inkt, geen mode-afhankelijke UI-accent: wat op een dia
              // landt volgt het app-thema niet (zie slide_content_theme_
              // independent_test). Het icoon maakt de knop herkenbaar zonder
              // accentkleur.
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.slideInk,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
  return LayoutBuilder(
    builder: (context, constraints) {
      // A video embed can be much smaller than its slide in the thumbnail rail.
      // Keep the reason visible there without laying out the URL and settings
      // action in a slot that cannot fit them.
      if (constraints.maxHeight < 180 || constraints.maxWidth < 220) {
        return Container(
          color: _contentBackground(context, tint.fill),
          padding: const EdgeInsets.all(4),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              color: tint.text,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        );
      }
      return fullPlaceholder;
    },
  );
}

/// Het vak voor video en audio zonder bron.
///
/// Neemt een [context] om dezelfde reden als [_resolvedImage]: een geredigeerde
/// video is óók media die is weggehaald, en die hoort hetzelfde zwarte vlak te
/// krijgen als een geredigeerde foto. Zonder deze tak toont een geredigeerde
/// videoslide een grijs vak met het woord "Video" — hetzelfde gat, andere naam.
Widget _mediaPlaceholder(BuildContext context, IconData icon, String label) {
  if (SlideLinkScope.mediaRedactedOf(context)) {
    return _redactedMediaPlaceholder(context);
  }
  final tint = _placeholderTint(context);
  return Container(
    color: _contentBackground(context, tint.fill),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tint.icon, size: 32),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(color: tint.text, fontSize: 12)),
        ],
      ),
    ),
  );
}

/// Waarom er geen afbeelding staat.
///
/// Deze gevallen zagen er tot nu toe identiek uit: hetzelfde grijze vlak
/// met het woord "Afbeelding". Dat is precies verkeerd om — een leeg veld is
/// werk dat nog moet gebeuren, een ontbrekend bestand is een presentatie die
/// stuk is, en dat verschil moet je kunnen zien zonder de code te kennen.
enum ImagePlaceholderReason {
  /// Er is nog geen afbeelding gekozen.
  noImage,

  /// De privacyprojectie heeft de afbeelding weggehaald.
  ///
  /// Dit is de enige reden die geen grijs vak krijgt maar een zwart. Een
  /// geredigeerde foto onder hetzelfde lichte "Afbeelding"-vak als een lege
  /// plek zetten leest als vergeetachtigheid, terwijl de tekst ernaast wél
  /// zwarte blokken toont — en de ontvanger die het verschil niet ziet, kan het
  /// verschil ook niet controleren. Zie `privacy_projection.dart`.
  redacted,

  /// Er is een verwijzing, maar het bestand is er niet (meer).
  missing,

  /// Een online afbeelding (http-URL) die de SSRF-poort wél passeerde, maar niet
  /// kon worden opgehaald: 404, time-out, een TLS-fout, een omleiding of te
  /// groot. Eigen reden omdat "bestand niet gevonden" hier misleidt — het
  /// bestand kán bestaan; het ophalen lukte niet.
  remoteUnavailable,

  /// Het pad wijst buiten de presentatiemap en wordt daarom niet geladen.
  outsideDeck,

  /// Webversie: de afbeelding stond alleen in het geheugen en de pagina is
  /// herladen.
  memoryGone,
}

/// Het vlak dat in de plaats komt van weggeredigeerde media.
///
/// Zwart en dekkend, want dat is wat "geredigeerd" er in elk vrijgegeven
/// document uitziet, en het is dezelfde taal als de `█`-blokken die de
/// tekstredactie gebruikt (`kRedactionToken` in `privacy_projection.dart`).
/// Grijs zou hier niet alleen lelijk zijn maar onwaar: grijs is in deze app de
/// kleur van "er staat nog niets". Waaróm die kleuren de themastand niet volgen
/// staat bij [AppTheme.redactionInk].
///
/// Het label erbij, en niet alleen het vlak, omdat een zwart vlak op een dia
/// ook een ontwerpkeuze kan zijn. De ontvanger hoort te kunnen zien dát hier is
/// ingegrepen — dat is het hele punt van redigeren in plaats van weglaten.
/// Onder de 48 px is er geen ruimte voor tekst en blijft het vlak met het
/// icoon over; onder de 16 px alleen het vlak.
Widget _redactedMediaPlaceholder(BuildContext context) {
  return ColoredBox(
    color: AppTheme.redactionInk,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final shortestSide = constraints.biggest.shortestSide;
        if (shortestSide < 16) return const SizedBox.expand();
        if (shortestSide < 48) {
          return Center(
            child: Icon(
              Icons.block,
              color: AppTheme.redactionMark,
              size: shortestSide * 0.5,
            ),
          );
        }

        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block, color: AppTheme.redactionMark, size: 24),
              const SizedBox(height: 4),
              Text(
                context.l10n.d('Geredigeerd'),
                style: TextStyle(
                  color: AppTheme.redactionMark,
                  fontSize: 10,
                  letterSpacing: 0.5,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// De kleuren van een plaatshouder, gemengd uit de kleuren van déze dia.
///
/// De drie plaatshouders in dit bestand stonden op `slideRuleSoft` met
/// `slideInkMuted`/`slideInkSoft` erop: keurig gewogen tegen een wítte dia
/// (#780), maar op een donker thema een fel lichtgrijs blok midden in het beeld
/// (#1162, beeldkeuring). De verhoudingen blijven wat ze waren — vlak dicht bij
/// de achtergrond, tekst goed leesbaar, pictogram iets zachter — maar nu gemengd
/// uit tekst- en achtergrondkleur, dus kloppen ze op elk profiel.
///
/// De alfa's zijn gekozen op de oude, witte referentie: 0,12 geeft daar bijna
/// exact `slideRuleSoft`, 0,78 haalt ruim de 4,5:1 die het bijschrift nodig
/// heeft, en 0,5 de 3:1 voor een grafisch object (WCAG 1.4.11). Omdat ze tegen
/// de eigen achtergrond mengen, gelden diezelfde verhoudingen op een donkere dia.
({Color fill, Color text, Color icon}) _placeholderTint(BuildContext context) {
  final ink = SlideLinkScope.slideTextOf(context);
  final ground = SlideLinkScope.slideBackgroundOf(context);
  final fill = Color.alphaBlend(ink.withValues(alpha: 0.12), ground);
  return (
    fill: fill,
    text: Color.alphaBlend(ink.withValues(alpha: 0.78), fill),
    icon: Color.alphaBlend(ink.withValues(alpha: 0.5), fill),
  );
}

Widget _imagePlaceholder(BuildContext context, ImagePlaceholderReason reason) {
  if (reason == ImagePlaceholderReason.redacted) {
    return _redactedMediaPlaceholder(context);
  }

  final (icon, label) = switch (reason) {
    // `redacted` is hierboven al afgevangen en komt hier nooit; de tak staat er
    // omdat Dart de switch volledig wil hebben.
    ImagePlaceholderReason.redacted || ImagePlaceholderReason.noImage => (
      Icons.image_outlined,
      context.l10n.d('Afbeelding'),
    ),
    ImagePlaceholderReason.missing => (
      Icons.broken_image_outlined,
      context.l10n.d('Bestand niet gevonden'),
    ),
    ImagePlaceholderReason.remoteUnavailable => (
      Icons.cloud_off,
      context.l10n.d('Afbeelding niet opgehaald'),
    ),
    ImagePlaceholderReason.outsideDeck => (
      Icons.link_off,
      context.l10n.d('Buiten de presentatie'),
    ),
    ImagePlaceholderReason.memoryGone => (
      Icons.broken_image_outlined,
      context.l10n.d('Weg na herladen'),
    ),
  };

  // Zie [_placeholderTint]: het bijschrift is geen decoratie maar het enige wat
  // vertelt waaróm er een vlak op de dia staat, dus het haalt de contrastvloer.
  final tint = _placeholderTint(context);
  return ColoredBox(
    color: _contentBackground(context, tint.fill),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final shortestSide = constraints.biggest.shortestSide;
        if (shortestSide < 48) {
          return Center(
            child: Icon(icon, color: tint.icon, size: shortestSide * 0.65),
          );
        }

        // Pictogram + tekst vragen samen zo'n 50 tot 60 pixels. Net boven de
        // drempel hierboven is dat meer dan er is — een `Flexible` laat het
        // bijschrift dan inbinden in plaats van de kolom te laten overlopen
        // (gezien bij de kleine blokafbeelding van een keuzemenu, #1162).
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: tint.icon, size: 24),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: tint.text, fontSize: 10),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
