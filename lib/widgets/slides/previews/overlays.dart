// Part of the slide_preview library — see ../slide_preview.dart.
// Split out for navigability; all imports live in the main library file.
part of '../slide_preview.dart';

class _LogoOverlay extends StatelessWidget {
  final String logoPath;
  final String? projectPath;
  final String position;
  final double size;
  final double slideWidth;
  final double anchorX;
  final String? brandStripPath;
  final double brandStripHeight;
  final String titleSubtitle;
  final String font;
  final String accentColor;

  const _LogoOverlay({
    required this.logoPath,
    required this.projectPath,
    required this.position,
    required this.size,
    required this.slideWidth,
    required this.anchorX,
    this.brandStripPath,
    this.brandStripHeight = 0,
    this.titleSubtitle = '',
    this.font = 'Arial',
    this.accentColor = '#222222',
  });

  @override
  Widget build(BuildContext context) {
    final stripPath = brandStripPath?.trim();
    if (stripPath != null && stripPath.isNotEmpty && brandStripHeight > 0) {
      final atTop = position.startsWith('top');
      return Positioned(
        top: atTop ? 0 : null,
        bottom: atTop ? null : 0,
        left: 0,
        right: 0,
        height: slideWidth / SlideAspectScope.of(context) * brandStripHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _resolvedImage(
              context,
              stripPath,
              projectPath,
              fit: BoxFit.fill,
              trustedAsset: true,
            ),
            if (titleSubtitle.trim().isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: slideWidth * 0.045),
                  child: _md(
                    context,
                    titleSubtitle,
                    _applyFont(
                      font,
                      TextStyle(
                        color: AppTheme.parseHexColor(accentColor),
                        fontSize: slideWidth * 0.014,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    linkColor: AppTheme.parseHexColor(accentColor),
                  ),
                ),
              ),
          ],
        ),
      );
    }
    final centered = position == 'top-center';
    final horizontalInset = size * kLogoHorizontalInsetFraction;
    final topInset = size * kLogoTopInsetFraction;
    final bottomInset = size * kLogoBottomInsetFraction;
    return Positioned(
      top: centered ? 0 : (position.startsWith('top') ? topInset : null),
      bottom: position.startsWith('bottom') ? bottomInset : null,
      left: centered
          ? slideWidth / 2 - size * anchorX
          : (position.endsWith('left') ? horizontalInset : null),
      right: position.endsWith('right') ? horizontalInset : null,
      child: SizedBox(
        width: size,
        height: size,
        child: _resolvedImage(
          context,
          logoPath,
          projectPath,
          fit: BoxFit.contain,
          alignment: centered
              ? Alignment(2 * anchorX - 1, -1)
              : Alignment.center,
          // The logo is the user's trusted style profile, applied to every
          // deck regardless of where it lives on disk.
          trustedAsset: true,
        ),
      ),
    );
  }
}

class _RoundedSlidePanel extends StatelessWidget {
  const _RoundedSlidePanel({
    required this.w,
    required this.profile,
    required this.hasLogo,
  });

  final double w;
  final ThemeProfile profile;
  final bool hasLogo;

  @override
  Widget build(BuildContext context) {
    final scale = w / 1280;
    final edge = scale * kSlidePanelInset;
    final (logoTop, _) = hasLogo
        ? logoSafeReserveEdges(
            w,
            profile,
            slideAspect: SlideAspectScope.of(context),
          )
        : (0.0, 0.0);
    return Positioned(
      left: edge,
      right: edge,
      top: math.max(edge, logoTop),
      bottom: scale * kSlidePanelBottomInset,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: AppTheme.parseHexColor(
              profile.accentColor,
            ).withValues(alpha: kSlidePanelOpacity),
            width: scale * kSlidePanelBorderWidth,
          ),
          borderRadius: BorderRadius.only(
            topRight: Radius.circular(scale * kSlidePanelRadius),
          ),
        ),
      ),
    );
  }
}

// ── TLP-markering: maten gedeeld door de badge en de footer-uitsparing ──────
const double _kTlpFont = 0.018; // × slidebreedte

const double _kTlpEdge = 0.025; // afstand tot de slidehoek (× breedte)

const double _kTlpHPad = 0.011;

const double _kTlpVPad = 0.005;

double _tlpBottomInset(double w) => w * 0.022;

/// Geschatte breedte van de TLP-badge, zodat de footer ervoor kan uitwijken.
double _tlpBadgeWidth(double w, TlpLevel tlp) =>
    tlp.label.length * w * _kTlpFont * 0.62 + 2 * (w * _kTlpHPad);

/// Verticale ruimte die een TLP-badge rechtsonder inneemt (voor bijschriften).
double _tlpVerticalReserve(double w) =>
    w * _kTlpFont + 2 * (w * _kTlpVPad) + _tlpBottomInset(w);

/// De hoogte die de hoek rechtsonder op de dia al bezet is — de TLP-badge, of
/// het logo als dát er staat (de badge wijkt dan naar links, zie
/// [_TlpOverlay]). Sessie-chrome zoals de kostenteller (#2437) legt zijn
/// onderrand bóven deze reserve in plaats van er overheen te vallen — dezelfde
/// uitwijkregel als footer en paginacontroles. `0` wanneer de hoek vrij is.
double bottomRightCornerReserve(
  Slide slide,
  ThemeProfile profile,
  TlpLevel tlp,
  double w,
) {
  final hasLogo = profile.logoPath?.isNotEmpty == true && slide.showLogo;
  if (hasLogo && profile.logoPosition == 'bottom-right') {
    // Een merkstrook beslaat de hele onderrand; de teller mag er net als de
    // TLP-badge gewoon op staan en hoeft niet uit te wijken.
    final strip =
        profile.brandStripPath?.trim().isNotEmpty == true &&
        profile.brandStripHeight > 0;
    return strip
        ? 0
        : w * (profile.logoSize / 1280) * (1 + kLogoBottomInsetFraction);
  }
  return tlp == TlpLevel.none ? 0 : _tlpVerticalReserve(w);
}

TextStyle _tlpMarkingTextStyle(double w, TlpLevel tlp) => TextStyle(
  color: Color(tlp.foreground),
  fontSize: w * _kTlpFont,
  fontWeight: FontWeight.w700,
  letterSpacing: 0.4,
  fontFamily: 'monospace',
  fontFamilyFallback: const ['Menlo', 'Consolas', 'Courier New'],
  height: 1.0,
);

/// Optioneel diagonaal watermerk over de slide-inhoud.
class _ClassificationWatermark extends StatelessWidget {
  final TlpLevel tlp;
  final double w;
  final String organization;

  const _ClassificationWatermark({
    required this.tlp,
    required this.w,
    this.organization = '',
  });

  String get _label {
    final org = organization.trim();
    return org.isEmpty ? tlp.label : '${tlp.label} · $org';
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Transform.rotate(
            angle: -0.35,
            child: Text(
              _label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(tlp.foreground).withValues(alpha: 0.12),
                fontSize: w * 0.105,
                fontWeight: FontWeight.w800,
                letterSpacing: w * 0.003,
                fontFamily: 'monospace',
                fontFamilyFallback: const ['Menlo', 'Consolas', 'Courier New'],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Officiële TLP 2.0-markering (FIRST): de gekleurde label op een zwart vlak,
/// rechtsonder. Wijkt uit naar linksonder als het logo rechtsonder staat.
class _TlpOverlay extends StatelessWidget {
  final TlpLevel tlp;
  final double w;
  final ThemeProfile profile;
  final bool hasLogo;

  const _TlpOverlay({
    required this.tlp,
    required this.w,
    required this.profile,
    required this.hasLogo,
  });

  @override
  Widget build(BuildContext context) {
    final toLeft = hasLogo && profile.logoPosition == 'bottom-right';
    return Positioned(
      bottom: _tlpBottomInset(w),
      left: toLeft ? w * _kTlpEdge : null,
      right: toLeft ? null : w * _kTlpEdge,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: w * _kTlpHPad,
          vertical: w * _kTlpVPad,
        ),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(w * 0.005),
        ),
        child: Text(tlp.label, style: _tlpMarkingTextStyle(w, tlp)),
      ),
    );
  }
}

/// De privacy-badge: waarschuwt de ontvanger dát er persoonsgegevens op deze
/// slide staan, zonder ze weg te halen. De tegenhanger van `redact`, voor wie de
/// gegevens wél moet tonen — een politiebriefing, een dossier — maar wil dat de
/// zaal weet wat ze voor zich hebben.
///
/// Staat linksonder, tegenover de TLP-badge, en wijkt naar rechts wanneer die
/// hoek al bezet is. De twee kunnen samen op één slide staan.
class _OciWachtOverlay extends StatelessWidget {
  final double w;
  final bool tlpTakesLeft;

  const _OciWachtOverlay({required this.w, required this.tlpTakesLeft});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Positioned(
      bottom: _tlpBottomInset(w),
      left: tlpTakesLeft ? null : w * _kTlpEdge,
      right: tlpTakesLeft ? w * _kTlpEdge : null,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: w * _kTlpHPad,
          vertical: w * _kTlpVPad,
        ),
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(w * 0.005),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // De PrivacyKat: het eigen merkteken voor persoonsgegevens, precies
            // waar het thuishoort — de badge die de ontvanger op de slide ziet.
            // De gele rand is gemaakt om leesbaar te blijven op een donkere
            // achtergrond, dus hij staat hier goed op het zwarte overlay.
            SvgPicture.string(privacyKatSvg, width: w * 0.02, height: w * 0.02),
            SizedBox(width: w * 0.006),
            Text(
              l10n.d('PERSOONSGEGEVENS'),
              style: TextStyle(
                // Vaste merkgeel, niet `warningFg`. Dit label staat op een dia
                // (zwart overlay), en `warningFg` is mode-afhankelijk: de export
                // schreef de lichte kant (#92400E) op zwart — 2,96:1 — terwijl de
                // donkere-modus-preview de amber toonde. Eén vaste kleur maakt
                // preview en export gelijk; EU-geel op zwart is 13,9:1 (#822).
                color: AppTheme.amberVivid,
                fontSize: w * 0.013,
                fontWeight: FontWeight.w700,
                letterSpacing: w * 0.0008,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterOverlay extends StatelessWidget {
  final Slide slide;
  final double w;
  final ThemeProfile profile;
  final int? slideNumber;
  final int? slideCount;
  final TlpLevel tlp;
  final bool isMarpFooter;

  const _FooterOverlay({
    required this.slide,
    required this.w,
    required this.profile,
    this.slideNumber,
    this.slideCount,
    this.tlp = TlpLevel.none,
    this.isMarpFooter = false,
  });

  String _applyTokens(String s) {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final date = '${two(now.day)}-${two(now.month)}-${now.year}';
    return s
        .replaceAll('{page}', slideNumber?.toString() ?? '')
        .replaceAll('{total}', slideCount?.toString() ?? '')
        .replaceAll('{date}', date)
        .replaceAll('{title}', slide.title);
  }

  @override
  Widget build(BuildContext context) {
    if (!slide.showFooter) return const SizedBox.shrink();
    if (slide.type.isHeading && !isMarpFooter) {
      return const SizedBox.shrink();
    }

    final footerText = _applyTokens(profile.footerText).trim();
    final showPages = profile.footerShowPageNumbers && slideNumber != null;
    if (footerText.isEmpty && !showPages) return const SizedBox.shrink();

    // Iets kleiner dan voorheen, zodat 'ie niet tegen het logo aan drukt.
    final fontSize = profile.slideFooterFontSizeAt(w);
    final style = TextStyle(
      color: AppTheme.parseHexColor(profile.textColor).withValues(alpha: 0.7),
      fontSize: fontSize,
      // Lichte schaduw zodat de footer ook over een afbeelding leesbaar blijft.
      shadows: [
        Shadow(
          color: Colors.white.withValues(alpha: 0.5),
          blurRadius: w * 0.003,
        ),
      ],
    );

    // Onderhoeken vrijhouden: de footer wijkt horizontaal uit voor het logo en
    // de TLP-badge, zodat ze netjes uitlijnen i.p.v. over elkaar te vallen.
    double mx(double a, double b) => a > b ? a : b;
    final hasLogo = profile.logoPath?.isNotEmpty == true && slide.showLogo;
    final logoBottom = hasLogo && profile.logoPosition.startsWith('bottom');
    final logoOnLeft = profile.logoPosition.endsWith('left');
    final logoSpan = w * (profile.logoSize / 1280) * 1.28 + w * 0.012;
    final logoLeftEdge = w * (profile.logoSize / 1280) * 0.28;
    final tlpOnRight = !(hasLogo && profile.logoPosition == 'bottom-right');
    final tlpSpan = tlp == TlpLevel.none
        ? 0.0
        : w * _kTlpEdge + _tlpBadgeWidth(w, tlp) + w * 0.012;
    final footerLeftAligned = profile.footerPosition == 'left';

    // Links uitgelijnd begint de footer waar het logo of de bullets beginnen,
    // voor een consistente linkermarge. Anders de standaardmarge.
    var left = footerLeftAligned
        ? (logoBottom && logoOnLeft
              ? logoLeftEdge
              : _contentLeftInset(slide, w))
        : w * 0.04;
    var right = w * 0.04;
    if (logoBottom) {
      if (logoOnLeft) {
        // Een links-uitgelijnde footer mag bewust met de logo-linkerkant
        // uitlijnen; anders schuift 'ie rechts van het logo om overlap te
        // voorkomen.
        if (!footerLeftAligned) left = mx(left, logoSpan);
      } else {
        right = mx(right, logoSpan);
      }
    }
    if (tlp != TlpLevel.none) {
      if (tlpOnRight) {
        right = mx(right, tlpSpan);
      } else {
        left = mx(left, tlpSpan);
      }
    }

    final alignment = switch (profile.footerPosition) {
      'left' => Alignment.centerLeft,
      'center' => Alignment.center,
      _ => Alignment.centerRight,
    };
    final textAlign = switch (profile.footerPosition) {
      'left' => TextAlign.left,
      'center' => TextAlign.center,
      _ => TextAlign.right,
    };

    // Het paginanummer staat áltijd rechtsonder — de instelling belooft
    // "(rechtsonder)", ongeacht de footerpositie. Vroeger reed het mee met de
    // footertekst en belandde het bij een gecentreerde footer in het midden
    // i.p.v. in de hoek (#1330). Het krijgt daarom een eigen hoekplek, net
    // binnen het logo/de TLP-badge, en de footertekst houdt er ruimte voor vrij
    // zodat de twee elkaar niet overlappen.
    final pageLabel = showPages
        ? '$slideNumber / ${slideCount ?? slideNumber}'
        : '';
    // Geschatte breedte van het paginanummer, zodat de footertekst ervoor kan
    // uitwijken (zelfde aanpak als de TLP-badge hierboven).
    final pageWidth = showPages ? pageLabel.length * fontSize * 0.62 : 0.0;
    final textRight = showPages ? right + pageWidth + w * 0.02 : right;

    return Stack(
      children: [
        if (footerText.isNotEmpty)
          Positioned(
            left: left,
            right: textRight,
            bottom: w * 0.02,
            child: Align(
              alignment: alignment,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: w - left - textRight),
                child: _md(
                  context,
                  footerText,
                  style,
                  linkColor: style.color ?? Colors.black,
                  textAlign: textAlign,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        if (showPages)
          Positioned(
            right: right,
            bottom: w * 0.02,
            child: Text(pageLabel, style: style),
          ),
      ],
    );
  }
}

class _MarpHeaderOverlay extends StatelessWidget {
  final String text;
  final double w;
  final ThemeProfile profile;

  const _MarpHeaderOverlay({
    required this.text,
    required this.w,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.parseHexColor(
      profile.textColor,
    ).withValues(alpha: .7);
    final style = TextStyle(
      color: color,
      fontSize: profile.slideHeaderFontSizeAt(w),
      shadows: [
        Shadow(color: Colors.white.withValues(alpha: .5), blurRadius: w * .003),
      ],
    );
    return Positioned(
      left: w * .04,
      right: w * .04,
      top: w * .02,
      child: _md(context, text, style, linkColor: color),
    );
  }
}

/// Compact page navigation, placed beside the slide logo (or bottom-right).
class _RichTextPageControlsOverlay extends StatelessWidget {
  final Slide slide;
  final double w;
  final String font;
  final ThemeProfile profile;
  final TlpLevel tlp;
  final int pageIndex;
  final int pageCount;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _RichTextPageControlsOverlay({
    required this.slide,
    required this.w,
    required this.font,
    required this.profile,
    this.tlp = TlpLevel.none,
    required this.pageIndex,
    required this.pageCount,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final hasLogo = profile.logoPath?.isNotEmpty == true && slide.showLogo;
    final logoSize = w * (profile.logoSize / 1280);
    final logoHInset = logoSize * 0.28;
    final logoTopInset = logoSize * 0.42;
    final logoBottomInset = logoSize * 0.12;
    final controlH = w * 0.022;
    final gap = w * 0.008;

    final controls = _RichTextPageControls(
      pageIndex: pageIndex,
      pageCount: pageCount,
      w: w,
      font: font,
      profile: profile,
      onPrevious: onPrevious,
      onNext: onNext,
    );

    if (hasLogo) {
      final pos = profile.logoPosition;
      final onRight = pos.endsWith('right');
      final onLeft = pos.endsWith('left');
      final onBottom = pos.startsWith('bottom');
      final onTop = pos.startsWith('top');
      final verticalOffset = onBottom
          ? logoBottomInset + (logoSize - controlH) / 2
          : logoTopInset + (logoSize - controlH) / 2;

      if (onRight) {
        return Positioned(
          right: logoHInset + logoSize + gap,
          bottom: onBottom ? verticalOffset : null,
          top: onTop ? verticalOffset : null,
          child: controls,
        );
      }
      if (onLeft) {
        return Positioned(
          left: logoHInset + logoSize + gap,
          bottom: onBottom ? verticalOffset : null,
          top: onTop ? verticalOffset : null,
          child: controls,
        );
      }
    }

    return Positioned(
      right:
          w * 0.04 +
          (tlp != TlpLevel.none
              ? w * _kTlpEdge + _tlpBadgeWidth(w, tlp) + w * 0.012
              : 0),
      bottom: w * 0.022,
      child: controls,
    );
  }
}

class _RichTextPageControls extends StatelessWidget {
  final int pageIndex;
  final int pageCount;
  final double w;
  final String font;
  final ThemeProfile profile;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _RichTextPageControls({
    required this.pageIndex,
    required this.pageCount,
    required this.w,
    required this.font,
    required this.profile,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = AppTheme.parseHexColor(profile.textColor);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.parseHexColor(
          profile.slideBackgroundColor,
        ).withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(w * 0.004),
        border: Border.all(color: textColor.withValues(alpha: 0.12)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: w * 0.004),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _navButton(
              icon: Icons.chevron_left,
              enabled: onPrevious != null,
              onTap: onPrevious,
              textColor: textColor,
            ),
            Text(
              '${pageIndex + 1}/$pageCount',
              style: _applyFont(
                font,
                TextStyle(
                  fontSize: w * 0.013,
                  fontWeight: FontWeight.w500,
                  color: textColor.withValues(alpha: 0.6),
                  height: 1.0,
                ),
              ),
            ),
            _navButton(
              icon: Icons.chevron_right,
              enabled: onNext != null,
              onTap: onNext,
              textColor: textColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _navButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback? onTap,
    required Color textColor,
  }) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        width: w * 0.024,
        height: w * 0.022,
        child: Icon(
          icon,
          size: w * 0.014,
          color: enabled
              ? textColor.withValues(alpha: 0.5)
              : textColor.withValues(alpha: 0.18),
        ),
      ),
    );
  }
}

/// Footer onderaan een slide: vrije tekst (links) + paginanummers (rechts),
/// op basis van het stijlprofiel. Verborgen op titel-/sectieslides (daar is
/// een footer ongebruikelijk en valt 'ie weg tegen de donkere achtergrond).
/// Linkermarge waar de inhoud (bullets/tekst) van een slide begint. Wordt
/// gebruikt om een links-uitgelijnde footer ermee te laten uitlijnen, zodat het
/// geheel consistenter oogt. Moet overeenkomen met de `pad`-waarden van de
/// afzonderlijke slide-renderers hierboven.
double _contentLeftInset(Slide slide, double w) {
  switch (slide.type) {
    case SlideType.bullets:
    case SlideType.tree:
    case SlideType.flow:
    case SlideType.phaseGate:
    case SlideType.freeMarkdown:
    case SlideType.gantt:
    case SlideType.objective:
    case SlideType.module:
    case SlideType.feedback:
    case SlideType.assessmentSummary:
      return w * 0.07;
    case SlideType.code:
      return w * 0.05;
    case SlideType.chart:
    case SlideType.cockpit:
      return w * 0.06;
    case SlideType.twoBullets:
      return w * 0.065;
    case SlideType.table:
      return w * 0.06;
    case SlideType.bulletsImage:
      return w * 0.038;
    case SlideType.question:
      return w * 0.06;
    case SlideType.timeline:
      return w * 0.06;
    case SlideType.quote:
      return w * 0.08;
    // De rest deelt de standaardmarge — beeld en video hebben geen tekst om
    // mee uit te lijnen, de overige typen tekenen hun eigen padding. Bewust
    // uitgeschreven en niet als `default:`: die zet het compiler-vangnet uit,
    // en dan krijgt slidetype #25 stilzwijgend deze waarde toegewezen terwijl
    // zijn footer scheef onder de inhoud komt te staan.
    case SlideType.title ||
        SlideType.section ||
        SlideType.menu ||
        SlideType.twoImages ||
        SlideType.image ||
        SlideType.imageGallery ||
        SlideType.video ||
        SlideType.scorecard ||
        SlideType.assets ||
        SlideType.discoveries ||
        SlideType.finding ||
        SlideType.findingsSummary ||
        SlideType.checklist ||
        SlideType.scopeMatrix ||
        SlideType.controlStatus ||
        SlideType.signOff ||
        SlideType.matrix ||
        SlideType.canvas ||
        SlideType.tree ||
        SlideType.flow:
      return w * 0.04;
  }
}
