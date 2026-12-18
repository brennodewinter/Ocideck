// Part of the settings_dialog library — see ../settings_dialog.dart.
// Split out for navigability (the "Over OciDeck" pane); all imports live in
// the main library file. Instance methods relocate verbatim into an extension
// on _SettingsDialogState — same library, same members, no behaviour change.
part of '../settings_dialog.dart';

/// One of Brenno's ocicats that serves as a project mascot. Name and project
/// are proper nouns (kept verbatim across languages); [description] is the one
/// translated line.
class _CatMascot {
  final String asset;
  final String name;
  final String description;

  const _CatMascot(this.asset, this.name, this.description);
}

/// Body of the publisher card. Top-level rather than a member of the state
/// extension: the text carries most of the lines, and the class-size ratchet
/// counts every extension member against _SettingsDialogState's ceiling.
/// [websiteLink] is passed in because the link builder lives on that state.
Widget _publisherCardBody(
  AppLocalizations l10n, {
  required Widget websiteLink,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              BrandLogo.libreKat.assetKey,
              width: 44,
              height: 44,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.d(
                'OciDeck wordt uitgegeven door Stichting LibreKAT. De stichting werkt aan een veiligere digitale samenleving via open, controleerbare informatiebeveiliging, met de nadruk op kennisdeling, community-vorming en het ondersteunen van opensource-oplossingen.',
              ),
              style: _SettingsAbout._aboutBodyStyle,
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        l10n.d(
          'De stichting is op 23 oktober 2025 bij notariële akte opgericht te Leeuwarden en heeft haar statutaire zetel in Noordwijk.',
        ),
        style: _SettingsAbout._aboutBodyStyle,
      ),
      const SizedBox(height: 12),
      Text(
        l10n.d(
          'Doelstellingen van de stichting:\n\n•  Opensource-software en -hardware voor veilige digitale infrastructuren stimuleren.\n•  Transparantie en reproduceerbaarheid in beveiligingsprocessen bevorderen.\n•  Onderzoek, trainingen en activiteiten rond digitale weerbaarheid organiseren.\n•  Burgers, bedrijven, overheid en maatschappelijke organisaties met elkaar verbinden.',
        ),
        style: _SettingsAbout._aboutBodyStyle,
      ),
      const SizedBox(height: 12),
      Text(
        l10n.d(
          'Kernwaarden: veiligheid, vrijheid en openheid, soevereiniteit, integriteit, kennisdeling, betrouwbaarheid, menselijkheid, luisteren en verbinden, "just culture" en duurzaamheid.',
        ),
        style: _SettingsAbout._aboutBodyStyle,
      ),
      const SizedBox(height: 12),
      Text(l10n.d('Bestuur'), style: _SettingsAbout._aboutLabelStyle),
      const SizedBox(height: 4),
      Text(
        l10n.d(
          'Brenno de Winter (voorzitter), Jan Klopper (secretaris) en Astrid Oosenbrug (penningmeester).',
        ),
        style: _SettingsAbout._aboutBodyStyle,
      ),
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerLeft, child: websiteLink),
    ],
  );
}

/// De titelrij van de banner: de naam "OciDeck" met het dankwoord-hartje ernaast.
///
/// Top-level en geen lid van de extension: zo blijft de banner-methode klein en
/// groeit het klasse-plafond van _SettingsDialogState niet mee met deze rij —
/// dezelfde reden als [_publisherCardBody] en [_aboutKeyValue].
Widget _aboutBannerTitle(BuildContext context, AppLocalizations l10n) {
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      // De merknaam krimpt liever dan dat hij afkapt of overloopt: bij 200%
      // interface-tekst op een smalle bannerkolom past "OciDeck" anders niet
      // naast het hartje. FittedBox houdt de naam heel en schaalt hem terug.
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            l10n.d('OciDeck'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      _thanksHeart(context, l10n),
    ],
  );
}

/// Het hartje naast de OciDeck-naam in de banner: opent het dankwoord
/// ([CONTRIBUTORS.md]) in de leesweergave. Bijdragen en hulp zijn de kern van
/// open source, en dit is de plek in de app die dat hardop zegt.
///
/// Top-level en geen lid van de extension, om dezelfde reden als
/// [_publisherCardBody] en [_aboutKeyValue]: de klasse-plafondratchet telt élk
/// extension-lid mee bij _SettingsDialogState, en dit knopje heeft niets van die
/// state nodig — alleen de [context] om de lezer op de wortelnavigator te duwen.
Widget _thanksHeart(BuildContext context, AppLocalizations l10n) {
  final label = l10n.d('Met dank aan');
  return IconButton(
    icon: const Icon(Icons.favorite, size: 18, color: AppTheme.coral),
    tooltip: label,
    visualDensity: VisualDensity.compact,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
    onPressed: () => DocumentReaderScreen.open(
      context,
      title: label,
      assetBase: 'CONTRIBUTORS.md',
    ),
  );
}

/// De inhoud van de kaart onder "Mogelijk gemaakt door": het Vigilis-logo en,
/// op dezelfde regel, de tegel naar het dankwoord. Ze staan op één hoogte omdat
/// ze dezelfde vraag beantwoorden — wat OciDeck mogelijk maakt is geld én
/// mensen. "Vigilis" is een eigennaam en blijft in elke taal gelijk.
///
/// `spaceBetween` en geen vaste tussenruimte: het logo houdt de linkerrand van
/// de kaart, de tegel de rechterrand. Vlak naast elkaar leken het één blok en
/// leek de tegel bij het merk te horen; met de kaartbreedte ertussen leest het
/// als twee dingen naast elkaar.
///
/// Wrap en geen Row: bij 200% interface-tekst of een smalle dialoogkolom groeit
/// de tegel tot hij niet meer naast het logo past, en dan zakt hij eronder in
/// plaats van over de rand van de kaart te lopen. Een eigen regel krijgt hij
/// links, niet rechts — een losse tegel tegen de rechterrand zweeft.
///
/// Top-level en geen lid van de extension, om dezelfde reden als
/// [_publisherCardBody]: de klasse-plafondratchet telt élk extension-lid mee bij
/// _SettingsDialogState.
Widget _madePossibleByBody(BuildContext context, AppLocalizations l10n) {
  return Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 16,
    runSpacing: 12,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Image.asset(
        BrandLogo.vigilis.assetKey,
        height: 34,
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        filterQuality: FilterQuality.high,
        semanticLabel: l10n.d('Vigilis'),
      ),
      _thanksTile(context, l10n),
    ],
  );
}

/// De dankwoord-tegel rechts in de kaart onder "Mogelijk gemaakt door", op
/// dezelfde regel als het Vigilis-logo: dezelfde route als [_thanksHeart], maar
/// met het woord erbij. Het hartje alleen bleek
/// te stil — wie de namen zoekt moet ze kunnen zíen staan in plaats van te
/// moeten raden dat een icoontje klikbaar is. De vulling is `slate50` en niet
/// `paper`, want de kaart eromheen is al `paper` en dan verdwijnt de tegel erin.
///
/// Top-level en geen lid van de extension, om dezelfde reden als
/// [_publisherCardBody] en [_thanksHeart]: de klasse-plafondratchet telt élk
/// extension-lid mee bij _SettingsDialogState, en deze tegel heeft niets van die
/// state nodig — alleen de [context] om de lezer op de wortelnavigator te duwen.
Widget _thanksTile(BuildContext context, AppLocalizations l10n) {
  final label = l10n.d('Met dank aan');
  return Material(
    color: AppTheme.slate50,
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => DocumentReaderScreen.open(
        context,
        title: label,
        assetBase: 'CONTRIBUTORS.md',
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: AppTheme.slate300),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.favorite, size: 18, color: AppTheme.coral),
            const SizedBox(width: 10),
            // Flexible: bij 200% interface-tekst groeit het label voorbij de
            // kaartbreedte, en dan hoort het af te breken, niet over te lopen.
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.slate700,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, size: 18, color: AppTheme.slate400),
          ],
        ),
      ),
    ),
  );
}

/// Een label-waarderegel uit de contactkaart, eventueel als link.
///
/// Top-level en geen lid van de extension, om dezelfde reden als
/// [_publisherCardBody]: de klasse-plafondratchet telt élk extension-lid mee bij
/// _SettingsDialogState, en deze helper heeft niets van die state nodig.
Widget _aboutKeyValue(String label, String value, {String? linkUrl}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.slate500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: linkUrl == null
              ? SelectableText(value, style: _SettingsAbout._aboutBodyStyle)
              : InkWell(
                  onTap: () => openExternalUrl(linkUrl),
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: AppTheme.blue500,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
        ),
      ],
    ),
  );
}

extension _SettingsAbout on _SettingsDialogState {
  Widget _aboutTab() {
    final l10n = context.l10n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _aboutBanner(l10n),
        const SizedBox(height: 22),

        // ── Version: SECURITY.md asks reporters to state it ──────────────────
        _aboutVersion(l10n),
        const SizedBox(height: 18),

        // ── Versiecheck: opt-in ping + handmatige controle (web draait altijd
        // de gedeployde versie, dus daar staat deze kaart niet) ──────────────
        if (!isWebPlatform) ...const [_UpdateCheckCard(), SizedBox(height: 18)],

        // ── Diagnose: het lokale logbestand, om bij een melding te delen ─────
        if (!isWebPlatform) ...const [_DiagnosticsCard(), SizedBox(height: 18)],

        // ── Origin: the Pilot Informatieautonomie ────────────────────────────
        _aboutOrigin(l10n),
        const SizedBox(height: 18),

        // ── Where the name comes from ────────────────────────────────────────
        _aboutHeading(
          Icons.badge_outlined,
          l10n.d('Waar komt de naam vandaan?'),
        ),
        _aboutCard(
          Text(
            l10n.d(
              '"Oci" verwijst naar de ocicat, het kattenras van de katten van Brenno de Winter. "Deck" is het Engelse woord voor een diaset. OciDeck maakt van eenvoudige tekst een verzorgde presentatie.',
            ),
            style: _aboutBodyStyle,
          ),
        ),
        const SizedBox(height: 18),

        // ── Publisher: Stichting LibreKAT ────────────────────────────────────
        _aboutPublisher(l10n),
        const SizedBox(height: 18),

        // ── Made possible by: Vigilis ────────────────────────────────────────
        _aboutMadePossibleBy(l10n),
        const SizedBox(height: 18),

        // ── Contact details ──────────────────────────────────────────────────
        _standardsSection(l10n),
        const SizedBox(height: 18),

        _aboutLicenses(l10n),
        const SizedBox(height: 18),

        _aboutHeading(Icons.contact_mail_outlined, l10n.d('Contact')),
        _aboutCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.d('Stichting LibreKAT'), style: _aboutLabelStyle),
              const SizedBox(height: 8),
              _aboutKeyValue(
                l10n.d('Adressen'),
                l10n.d(
                  'Weidemolen 12, 2211 PW Noordwijkerhout\nWilhelminaplein 12, 8911 BS Leeuwarden',
                ),
              ),
              _aboutKeyValue(l10n.d('Telefoon'), '+31 85 333 2942'),
              _aboutKeyValue(
                l10n.d('E-mail'),
                l10n.d('stichting@librekat.nl'),
                linkUrl: 'stichting@librekat.nl',
              ),
              // De vier onderste regels zijn registratiegegevens: een
              // kamer-van-koophandelnummer, een rekening en een bank. Ze lopen
              // door d() omdat de poort dat van elke zichtbare string eist, en
              // staan op unchangedInAllLanguages — vertalen zou ze onvindbaar
              // maken bij de instantie die ze uitgaf.
              _aboutKeyValue(l10n.d('KvK'), '98657836'),
              _aboutKeyValue(l10n.d('IBAN'), l10n.d('NL63 TRIO 0321 2051 89')),
              _aboutKeyValue(l10n.d('BIC'), l10n.d('TRIONL2U')),
              // Keyed, not d('Bank'): the source word "Bank" collides with the
              // cockpit artificial-horizon roll angle, which is translated as
              // aviation "bank" (Roulis/Rollen/…). This is the financial bank.
              _aboutKeyValue(l10n.t('bankLabel'), l10n.d('Triodos N.V.')),
            ],
          ),
        ),
        const SizedBox(height: 18),

        _aboutCatsSection(l10n),
      ],
    );
  }

  /// Publisher section: who Stichting LibreKAT is. The card body lives in the
  /// top-level [_publisherCardBody] so the class ceiling in
  /// tool/check_conventions.dart does not grow with prose.
  Widget _aboutPublisher(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _aboutHeading(
        Icons.volunteer_activism_outlined,
        l10n.d('Uitgever: Stichting LibreKAT'),
      ),
      _aboutCard(
        _publisherCardBody(
          l10n,
          websiteLink: _aboutLink(
            l10n.d('Website van de stichting'),
            'https://librekat.nl/',
          ),
        ),
      ),
    ],
  );

  /// The sponsor credit, as its own block under the publisher: the heading
  /// carries the translated "made possible by" line, the card the logo and the
  /// thank-you tile. Body in the top-level [_madePossibleByBody] so the class
  /// ceiling in tool/check_conventions.dart does not grow with layout.
  Widget _aboutMadePossibleBy(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _aboutHeading(Icons.handshake_outlined, l10n.d('Mogelijk gemaakt door')),
      _aboutCard(_madePossibleByBody(context, l10n)),
    ],
  );

  /// Third-party licences: a link into Flutter's own licence page.
  ///
  /// That page reads the `NOTICES` asset, which already carries the full text
  /// for every resolved Dart/Flutter package — including the vendored forks
  /// in `third_party/`. `BundledLicenses.register()` adds what Flutter cannot
  /// know about: the five font families, the YuNet model and the JavaScript
  /// inlined into the HTML export. Without this route the app shipped fonts
  /// under OFL-1.1 with no notice a user could ever reach.
  Widget _aboutLicenses(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _aboutHeading(Icons.gavel_outlined, l10n.d('Licenties van derden')),
      _aboutCard(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.d(
                'OciDeck zelf staat onder de EUPL-1.2. Daarnaast bundelt het software van derden: de Dart- en Flutter-pakketten, twee gevendorde pakketten, vijf lettertypefamilies, het gezichtsmodel voor de privacycontrole en de JavaScript die in een HTML-export meegaat. Elk daarvan houdt zijn eigen licentie.',
              ),
              style: _aboutBodyStyle,
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'OciDeck',
                  applicationLegalese: 'EUPL-1.2',
                  applicationIcon: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Image.asset(
                      BrandLogo.ociDeck.assetKey,
                      width: 48,
                      height: 48,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                icon: const Icon(Icons.description_outlined, size: 16),
                label: Text(l10n.d('Alle licentieteksten tonen')),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  /// Heading, intro line and one card per mascot cat.
  Widget _aboutCatsSection(AppLocalizations l10n) {
    final cats = [
      _CatMascot(
        'assets/images/cat-branie.jpg',
        'Branie',
        l10n.d('Mascotte van de checklisttool.'),
      ),
      _CatMascot(
        'assets/images/cat-keiko.jpg',
        'Keiko',
        l10n.d('Mascotte van OpenKAT.'),
      ),
      _CatMascot(
        'assets/images/cat-otis.jpg',
        'Otis',
        l10n.d('Mascotte van MIAUW.'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _aboutHeading(Icons.pets_outlined, l10n.d('De katten van Brenno')),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            l10n.d(
              'De mascottes van OciDeck en verwante projecten zijn de ocicats van Brenno de Winter.',
            ),
            style: _aboutBodyStyle,
          ),
        ),
        for (final cat in cats) ...[_catCard(cat), const SizedBox(height: 10)],
      ],
    );
  }

  static const _aboutBodyStyle = TextStyle(fontSize: 12, height: 1.45);
  static TextStyle get _aboutLabelStyle => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppTheme.slate700,
  );

  /// Branded header banner with the logo, app name and a one-line tagline.
  Widget _aboutBanner(AppLocalizations l10n) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.navySoft, AppTheme.navy],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Image.asset(
            'assets/images/ocideck-logo-eu.png',
            width: 48,
            height: 48,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _aboutBannerTitle(context, l10n),
                const SizedBox(height: 4),
                Text(
                  l10n.d(
                    'Verzorgde presentaties uit eenvoudige tekst — vrij, controleerbaar en met je gegevens op je eigen apparaat.',
                  ),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aboutVersion(AppLocalizations l10n) {
    final devBuild = ref.watch(ociDeckDevBuildProvider);
    final identifier = ref.watch(ociDeckBuildIdentifierProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _aboutHeading(Icons.info_outline, l10n.d('Versie')),
        _aboutCard(
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (identifier != null)
                Text(
                  identifier,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
              if (devBuild) ...[
                if (identifier != null) const SizedBox(width: 6),
                _devBuildLabel(l10n),
              ],
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  devBuild
                      ? l10n.d('Ontwikkelversie (debug-build) — geen release.')
                      : l10n.d(
                          'Vermeld dit versienummer wanneer u een beveiligingsprobleem meldt.',
                        ),
                  style: _aboutBodyStyle,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Where the project came from. The pilot is a proper noun and its domain a
  /// bare URL, so both stay out of the translated line.
  Widget _aboutOrigin(AppLocalizations l10n) => _aboutCard(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.d('Dit project is bijvangst van de Pilot Informatieautonomie.'),
          style: _aboutBodyStyle,
        ),
        _aboutLink(
          l10n.d('www.pilotinformatieautonomie.nl'),
          'https://www.pilotinformatieautonomie.nl',
        ),
      ],
    ),
  );

  Widget _catCard(_CatMascot cat) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.paper,
        border: Border.all(color: AppTheme.slate300),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      // IntrinsicHeight bounds the Row's cross axis so the stretched image can
      // fill the card height (which grows with the text) instead of being
      // asked for an infinite height inside the scroll view.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _catPhoto(cat),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cat.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.slate700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(cat.description, style: _aboutBodyStyle),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The card's photo, clickable: a 116px sliver cropped to the card height
  /// shows little of the cat, so a tap opens the picture full-size in the same
  /// zoom viewer the question slides use.
  Widget _catPhoto(_CatMascot cat) {
    final label = context.l10n.d('Bekijk de foto op ware grootte');
    return Tooltip(
      message: label,
      child: SizedBox(
        width: 116,
        child: Semantics(
          button: true,
          label: '${cat.name} — $label',
          child: InkWell(
            onTap: () => showImageProviderZoomDialog(
              context,
              image: AssetImage(cat.asset),
              caption: cat.name,
            ),
            child: Image.asset(
              cat.asset,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      ),
    );
  }
}

Widget _aboutHeading(IconData icon, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Row(
    children: [
      Icon(icon, size: 18, color: AppTheme.blue500),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  ),
);

// `AppTheme.paper` and not `Colors.white`: these cards are chrome, not slide
// content, so they follow the appearance profile. Hardcoded white kept the
// whole pane bright in dark mode — and, being white, hid that the LibreKAT
// and Vigilis marks on it were dark ink that would vanish the moment it went
// dark (#735).
Widget _aboutCard(Widget child) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: AppTheme.paper,
    border: Border.all(color: AppTheme.slate300),
    borderRadius: BorderRadius.circular(10),
  ),
  child: child,
);

Widget _aboutLink(String label, String url) => TextButton.icon(
  onPressed: () => openExternalUrl(url),
  style: TextButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    minimumSize: const Size(0, 32),
  ),
  icon: const Icon(Icons.open_in_new, size: 15),
  label: Text(label),
);

/// De versiecheck-kaart op het Over-tabblad: een opt-in automatische controle
/// (maximaal één ping per dag naar de forge) plus een handmatige knop — die is
/// zelf de actie van de gebruiker en mag dus altijd, óók als de automatische
/// uit staat.
///
/// Een eigen widget in plaats van een methode op _SettingsDialogState: de
/// klasse-omvangratchet telt elk extension-member mee en deze kaart heeft
/// verder niets van de dialoogstate nodig.
class _UpdateCheckCard extends ConsumerWidget {
  const _UpdateCheckCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final update = ref.watch(updateCheckProvider);
    final enabled = ref.watch(
      settingsProvider.select((s) => s.updateChecksEnabled),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _aboutHeading(Icons.update, l10n.d('Nieuwe versies')),
        _aboutCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.d('Controleer automatisch op nieuwe versies'),
                          style: _SettingsAbout._aboutLabelStyle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.d(
                            'OciDeck vraagt dan maximaal eenmaal per dag aan pawprint.vigilis.online of er een nieuwere versie is.',
                          ),
                          style: _SettingsAbout._aboutBodyStyle,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: enabled,
                    onChanged: (v) => unawaited(
                      ref
                          .read(settingsProvider.notifier)
                          .setUpdateChecksEnabled(v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: update.checking
                        ? null
                        : () => unawaited(
                            ref.read(updateCheckProvider.notifier).checkNow(),
                          ),
                    child: Text(l10n.d('Controleer nu')),
                  ),
                  _updateCheckStatus(l10n, update),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Het logbestand dat OciDeck op deze computer bijhoudt (#2618), en de twee
/// routes om het bij een melding te voegen: de map openen om het bestand mee
/// te sturen, of de samenvatting kopiëren om in een issue te plakken. Er gaat
/// niets vanzelf de deur uit; de gebruiker ziet wat hij deelt.
class _DiagnosticsCard extends StatelessWidget {
  const _DiagnosticsCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasLog = Diagnostics.logDirectory != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _aboutHeading(Icons.monitor_heart_outlined, l10n.d('Diagnose')),
        _aboutCard(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.d(
                  'OciDeck houdt op deze computer een logboek bij van fouten, vastlopers en het opstarten. Er staat geen inhoud van presentaties of documenten in, en bestandsnamen zijn onherkenbaar gemaakt. Het logboek verlaat deze computer nooit vanzelf: deel het alleen als u een probleem meldt.',
                ),
                style: _SettingsAbout._aboutBodyStyle,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => unawaited(_copyDiagnostics(context)),
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    label: Text(l10n.d('Diagnose kopiëren')),
                  ),
                  OutlinedButton.icon(
                    onPressed: hasLog
                        ? () => unawaited(_openLogFolder(context))
                        : null,
                    icon: const Icon(Icons.folder_open_outlined, size: 18),
                    label: Text(l10n.d('Logmap openen')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _copyDiagnostics(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final done = context.l10n.d('Diagnose gekopieerd naar het klembord.');
  await Clipboard.setData(ClipboardData(text: await Diagnostics.report()));
  messenger.showSnackBar(SnackBar(content: Text(done)));
}

Future<void> _openLogFolder(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = context.l10n.d('De logmap kon niet worden geopend.');
  if (!await Diagnostics.openLogDirectory()) {
    messenger.showSnackBar(SnackBar(content: CopyableMessage(failed)));
  }
}

/// De statusregel naast "Controleer nu": spinner-tekst tijdens de check,
/// een mislukt-melding alleen na een handmatige poging, en anders de
/// uitkomst — een nieuwere versie met downloadlink, of "geen nieuwere
/// versie". Zonder ooit geslaagde check blijft de plek leeg.
Widget _updateCheckStatus(AppLocalizations l10n, UpdateCheckState update) {
  if (update.checking) {
    return Text(l10n.d('Controleren…'), style: _SettingsAbout._aboutBodyStyle);
  }
  if (update.checkFailed) {
    return CopyableMessage(
      l10n.d('De controle is mislukt — probeer het later opnieuw.'),
      style: _SettingsAbout._aboutBodyStyle,
    );
  }
  final latest = update.latestVersion;
  if (latest == null) return const SizedBox.shrink();
  if (!update.updateAvailable) {
    return Text(
      l10n.d('Er is geen nieuwere versie.'),
      style: _SettingsAbout._aboutBodyStyle,
    );
  }
  return Wrap(
    spacing: 8,
    runSpacing: 4,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        l10n
            .d('OciDeck {versie} is beschikbaar.')
            .replaceAll('{versie}', latest),
        style: _SettingsAbout._aboutBodyStyle,
      ),
      _aboutLink(l10n.d('Download'), releasesPageUri.toString()),
    ],
  );
}

/// Blauw `dev`-label achter het versienummer voor een debug-build; de ballon
/// legt uit waarom deze build geen release is. Top-level, niet op de state:
/// `_SettingsDialogState` zit op zijn klasseplafond.
Widget _devBuildLabel(AppLocalizations l10n) => Tooltip(
  message: l10n.d('Ontwikkelversie (debug-build) — geen release.'),
  child: Text(
    l10n.d('dev'),
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: AppTheme.infoAccent,
    ),
  ),
);
