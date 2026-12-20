# OciServe-bestanden, deellinks en passkeys

Bestand → OciServe opent de catalogus van een actieve organisatie. De bron staat
ook in het Openen-venster en op het beginscherm. De gebruiker kiest de organisatie,
bladert met breadcrumbs en opent een Markdown-bestand of `.ocideck`-pakket.
Volgende pagina laadt maximaal honderd volgende resultaten. Servers zonder deze
catalogus en accounts zonder rechten krijgen een melding met een herhaalactie.
Handmatige WebDAV-, Git-, S3-, lokale en gewone URL-bronnen behouden hun eigen pad.

OciDeck controleert de tekst, het pakket en de bijlagen bij het openen. In de
ingebouwde catalogus is de download begrensd op 32 MiB en dertig seconden.
Annuleren sluit de netwerkverbinding. Een ander account kan geen wijzigingen
opslaan vanuit het tabblad van het vorige account.

## Openen vanuit de webinterface van OciServe

De bestandslijst op `/files/` leest de ondersteunde extensies uit de gebundelde
`/ocideck/ociserve-formats.json`. De koppeling naar `/ocideck/` bevat alleen de
inhouds-URL van een organisatiebestand of een gedeeld bestand op dezelfde HTTPS-host.
OciDeck haalt de inhoud rechtstreeks op met de huidige browsersessie. De server
controleert de rechten opnieuw en levert de naam in `Content-Disposition`.

Bij het eerste bezoek blijft de bestandskeuze in het geopende tabblad bewaard
terwijl je de licentie en privacyinformatie leest. Na akkoord opent OciDeck
het gekozen bestand automatisch. Is je sessie intussen verlopen, meld je dan
opnieuw aan bij Bestanden en klik weer op de bestandsnaam.

Het mappictogram in de bestandsbalk opent **Bestanden** in een nieuw
tabblad. Voor een organisatiebestand wordt de huidige organisatie
voorgeselecteerd. Bij een e-maildeling opent **Gedeeld met mij**.
Beheerders kunnen vanuit een organisatiebestand ook **Beheer in Keiko**
kiezen. OciServe controleert de bevoegdheid opnieuw bij het openen.

Tekst en OciDeck-pakketten openen in een tabblad. Office-, OpenDocument- en
Keynote-bestanden en CSV volgen de gewone importstappen. Bij een presentatie
bevestig je de import. OciDeck schakelt de module Importeren automatisch in
zodra het de presentatie met succes heeft gelezen. Een pdf opent in
de lezer, een afbeelding als dia en audio of video in de transcriptievoorbeschouwing.

## Opslaan in OciServe

De balk bij het geopende bestand toont **Opslaan in OciServe** of **Alleen-lezen**.
OciDeck vraagt de server bij het openen om het schrijfrecht en de actuele
versie. Zonder beide blijft Opslaan uitgeschakeld, ook via de sneltoets.
Een publieke deellink geeft altijd alleen leesrechten. Bij een deling via
e-mail kiest de eigenaar in Bestanden of de ontvanger mag bewerken.

Bij opslaan vervangt OciDeck hetzelfde bestand via `PUT` met `If-Match`.
De server beoordeelt de rechten opnieuw. Na een geslaagde opslag gebruikt
het tabblad de nieuwe versie voor de volgende wijziging. Is de serverversie
gewijzigd, dan blijft de lokale tekst staan. **Actuele versie bekijken** haalt
de servertekst op zonder die te vervangen. Alleen een bevestigde keuze schrijft
opnieuw, en dan met de versie die op dat moment nog klopt. Verdwijnt het
antwoord, dan blijft de opslag onbevestigd tot je **Controleren** kiest.
OciDeck stuurt niet uit zichzelf een tweede `PUT`.

Verloopt de sessie, dan blijft het tabblad open. **Opnieuw aanmelden** gebruikt
de aanmeldpagina van dezelfde installatie. Terugschrijven blijft geblokkeerd
zolang hetzelfde account of dezelfde e-maildeling niet opnieuw is vastgesteld.

De balk noemt een bestand **Bewerkbaar** of **Beperkt bewerkbaar**. Bij een
beperkt formaat kun je bestaande tekst of cellen vervangen. Een extra dia of
rij blijft lokaal staan en gaat niet naar de bron. Een Office-bestand zonder
schrijfrecht blijft alleen-lezen, los van die beperking.

Relatieve afbeeldingen worden alleen opgehaald als ze in de listing van
dezelfde deling staan. Een los gedeeld bestand geeft geen andere bestanden.
Bij een accountbestand levert het detailverzoek de eigen `parent_id` (UUID
of `root`). OciDeck controleert bestand, oudermap en lijst voordat het de
bijlagen koppelt. Bij een oudere server zonder dit veld, een omleiding of
ingetrokken toegang blijft de index leeg. De Markdown-paden blijven intact.

Behalve tekst en geschikte OciDeck-pakketten kunnen eenvoudige tekst- of
celwijzigingen in DOCX, XLSX, PPTX, POTX, ODT, ODS, ODP en CSV terug naar de
bron. OciDeck leest de aangepaste inhoud eerst opnieuw in. Is de wijziging
niet eenduidig of wijkt het resultaat af, dan blijft het origineel intact.
Deze controle is begrensd op 32 MiB invoer en 64 MiB uitgepakte inhoud.
Keynote, pdf en andere voorvertoningen bieden geen opslag in de bron.

## Een opgeslagen versie per e-mail delen vanuit de webeditor

Open een eigen bestand vanuit **Bestanden**. Kies in de bestandsbalk
**Laatst opgeslagen versie delen**. Op een klein scherm staat er een
deelicoon. OciDeck opent het deelvenster in een nieuw tabblad op dezelfde
server. Het stuurt alleen de organisatie- en bestands-ID in het URL-fragment
mee. De editor behoudt eventuele niet-opgeslagen tekst.

Bestanden controleert je sessie en rechten opnieuw. Geef het e-mailadres op,
kies een lokale vervaldatum en tijd en bepaal of de ontvanger mag bewerken.
De standaardtermijn is zeven dagen, het maximum is negentig dagen. De
ontvanger krijgt standaard leesrechten en meldt zich aan met een e-mailcode.
Ook een gast met schrijfrechten krijgt geen deelknop. Gebruik voor bestanden
die in een voorvertoning openen de deelknop in **Bestanden**.

## Delen en beheren vanuit de OciServe-catalogus

Kies **Delen via e-mailcode** om een eigen bestand of map te delen.
Vul het e-mailadres van de ontvanger in en kies de lokale einddatum en
tijd. De ontvanger meldt zich aan bij Bestanden met een e-mailcode.
Standaard krijgt de ontvanger leesrechten. Met **Bewerken toestaan**
kan die ook de originele bestanden wijzigen. Bij een map geldt dit voor
de bestaande bestanden in de map en submappen. Bewaar de korte referentie
om de deling terug te vinden. Je kunt later de looptijd wijzigen,
schrijfrecht toekennen of terugnemen, of de toegang intrekken. De lijst
verandert pas nadat OciServe de nieuwe revisie bevestigt.

Je kunt alleen eigen bestanden en mappen delen. OciServe controleert
het eigendom en de bevoegdheden van je organisatie. De catalogus vereist
`can_share` per item. Het tabblad van een geopend bestand vereist ook
`X-OciServe-Can-Share: true` bij het ophalen van de inhoud. Zonder die
bevestiging ontbreekt de deelknop. Je kunt dan nog wel opslaan als je
schrijfrechten hebt. Een opslagactie verleent nooit een nieuw deelrecht.

Bij **Deellinks beheren** kun je als maker of beheerder eerder uitgegeven
links intrekken. Voor aanpassen, verlengen of het uitgeven van een nieuwe
link moet OciServe het deelrecht voor die deling bevestigen. Dit geldt ook
voor delingen waarvoor het eigendom nog niet is vastgelegd.

De server legt bij aanmaak de gepubliceerde versie vast. Lokale wijzigingen worden
niet geüpload. Een map wordt een vaste snapshot, inclusief lege submappen, met
maximaal 2.000 items. De virtuele root kan niet worden gedeeld. Beheer toont de vastgelegde doelnaam, itemtelling en byteomvang uit het
serverantwoord. Later toegevoegd materiaal valt buiten een bestaande
snapshot.

De standaardtermijn is zeven dagen. Je kunt een eindtijdstip tot maximaal
negentig dagen vooruit kiezen. Het beheer toont het lokale tijdstip met
zone én het tijdstip in UTC.
Een optioneel wachtwoord bevat 8–256 UTF-8-bytes. Het wachtwoord blijft alleen in
het invoervenster en het lopende verzoek; het wordt geen voorkeur, exportveld of
logbericht. Leeg laten bij aanpassen behoudt het bestaande wachtwoord; verwijderen
is een aparte keuze.

Een link verschijnt eenmalig bij aanmaak of rotatie. Kopiëren vereist een aparte
actie en een mislukte klembordactie blijft zichtbaar. Er wordt niet automatisch
gekopieerd. Bij verlies van het create-antwoord wordt geen nieuwe share aangemaakt:
het venster blokkeert een tweede aanmaak, behoudt de idempotencysleutel en verwijst
naar vernieuwen en rotatie van de bestaande share. Rotatie en intrekken vragen
bevestiging. Aanpassen maakt bestaande grants ongeldig. Een versieconflict vraagt
om verversen. Gedownloade lokale kopieën blijven bestaan na intrekken.

## Ontvangen en platformgrenzen

Bestand → Importeren → Openen via URL herkent uitsluitend de canonieke HTTPS-route
`/api/v1/public/file-shares/open#<share_id>.<token>`. Deze resolver loopt vóór de
gewone URL-import, mediaprobes en proxyfallback. Afwijkende vormen worden geweigerd.
Een ontvanger gebruikt geen organisatieaccount. Het wachtwoord gaat uitsluitend in
een TLS POST-body. De afzonderlijke client bewaart de kortlevende sharegrant alleen
in geheugen en stuurt hem naar dezelfde origin. Er is geen OIDC-token, tenantcache,
recent-bestand-URL of herstelveld met een deelgeheim. Sluiten ruimt de grant op.

Een gedeelde map gebruikt dezelfde browserweergave met eigen breadcrumbs,
paginering en bestandsselectie. Het openen levert een lokale kopie zonder
schrijfcredential. Een ongeldig, ingetrokken of verlopen geheim krijgt de generieke
servermelding. Een wachtwoordvraag kan opnieuw worden geprobeerd; bij rate limiting
vraagt de app minstens een minuut te wachten.

| Platform/pad | Gedrag in deze implementatie |
| --- | --- |
| macOS, Windows, Linux met bestaande OciServe-aanmelding | Organisatiecatalogus, linkbeheer en geplakte publieke links via begrensde HTTPS-transporten. |
| Web met publieke link | Afzonderlijke Fetch-client; geen cookies, referrer, redirects of proxy. De publieke OciServe-routes staan credentialloze CORS toe; accountcookies geven daar cross-origin geen toegang. |
| Web met organisatieaccount | OciServe-BFF op dezelfde HTTPS-origin; externe aanmelding met PKCE, HttpOnly-sessiecookie en CSRF. OAuth-tokens blijven op de server. |
| Web `?deck=` met OciServe-link | Gevalideerde share-resolver; de query wordt vóór ontgrendeling uit de adresbalk verwijderd. |
| Zelfgehoste private server | Native: alleen de expliciet vertrouwde serverorigin mag private DNS-adressen gebruiken. Web: de browser beheert DNS en vereist de eigen HTTPS-origin voor accounts. |
| Automatische native app-links | Er is geen universele OS-associatie voor willekeurige zelfgehoste origins. De gegarandeerde route is de HTTPS-browserlanding en expliciet plakken in OciDeck. Er wordt geen custom scheme met deelgeheim geïntroduceerd. |

## Webaanmelding voor eigen installaties

De origin is configureerbaar: `https://ocideck.librekat.nl` is een voorbeeld,
geen vaste dienst of allowlist voor alle gebruikers. Stel in OciServe
`OCISERVE_BFF_ENABLED=true`, de bestaande BFF-encryptiesleutel en
`OCISERVE_BFF_OCIDECK_ORIGIN=https://ocideck.librekat.nl` in. Dezelfde host moet
`/api/` met behoud van Host naar OciServe proxyen. Een OciDeck-installatie onder een
subpad gebruikt nog steeds `/api/` aan de origin-root. Vul in OciDeck die eigen
HTTPS-origin in als serveradres. Een andere API-origin voor accounts wordt geweigerd.

Provision Keycloak met `OCIDECK_WEB_ORIGIN` op dezelfde origin. Dit maakt de aparte
publieke client `ocideck-web`, met PKCE S256 en uitsluitend de exacte callback
`https://ocideck.librekat.nl/api/v1/auth/web/callback`. Bij een andere provider moet
de beheerder die client en callback zelf registreren en
`OCISERVE_OIDC_OCIDECK_WEB_CLIENT_ID` overeenkomstig instellen. De bestaande
Keiko-client blijft gescheiden. Zonder geconfigureerde webondersteuning meldt
OciDeck dat de server moet worden ingericht.

De knop reserveert een aanmeldvenster binnen de gebruikersklik. Het oorspronkelijke
tabblad bewaart het werk en wacht op de eigen, met het verzoek gecorreleerde
sessiehandshake. Bij een geblokkeerd venster kan de gebruiker opnieuw klikken.
Sessiemetadata en CSRF blijven in geheugen; de cookie is Secure en HttpOnly.
Herstel na herladen leest de bestaande serversessie. Iedere accountaanvraag is
gebonden aan de geaccepteerde sessie-ID, zodat een ander tabblad niet ongemerkt het
account voor een lopende bewerking kan vervangen. Uitloggen trekt de serversessie
in. Niet-verstuurde webvoortgang blijft alleen in het tabblad; er komt geen
OAuth-token of versleutelde native outbox in browseropslag. Een step-up zonder
actieve gebruikersklik biedt een expliciete heraanmeldknop.

## Passkeys

Inloggen met passkey of andere methode gebruikt de bestaande externe browser,
Authorization Code, PKCE, state, nonce, issuerbinding en callback. De provider
bepaalt de aangeboden methoden. OciDeck implementeert zelf geen authenticator en
stuurt geen Keycloak-specifieke aanname naar een externe IdP. Wachtwoord/OTP,
annulering, browser-timeout, refresh en ingelogd blijven houden hun bestaande pad.

Passkeys beheren staat bij het accountprofiel en bij Instellingen → eLearning als
`provider_features.passwordless_enrollable` en `passkey_management_url` beschikbaar
zijn. Alleen een HTTPS-adres op de gevalideerde issuer-origin, zonder userinfo of
fragment, wordt geopend. Registratie en herstel blijven bij de provider. Step-up
vraagt de bestaande ACR/freshness en herhaalt een uitdaging maximaal eenmaal; een
passkey bewijst niet op zichzelf een extra factor of een hoger niveau.

De server-PR [OciServe #781](https://pawprint.vigilis.online/brenno/OciServe/pulls/781)
bevat de echte HTTPS-Keycloakproef met de gepinde image, virtuele authenticator en
native clientconfiguratie: de passkey-route gaf `swk` en ACR `0`, en voldeed niet
alleen aan `phr`. Dat serverbewijs vervangt geen proef op elke fysieke authenticator
of elk desktopplatform. Deze clientwijziging valideert de contracten en UI met
unit- en widgettests; fysieke passkey-interoperabiliteit blijft provider/platformwerk.

## Gedeelde Dart-code en verificatie

`packages/ociserve_file_contract` is een zelfstandige pure-Dart-package onder EUPL-1.2
voor OciDeck en Keiko. Hij bevat identifiers, catalogus- en sharemodellen, canonieke
linkparsing, cursorweergave, statusgegevens en datum-/wachtwoordvalidatie.
Transport, OAuth/BFF, foutvertaling, browserlaunch en Flutter-shell staan erbuiten.
Keiko kan dezelfde package met een gepinde repositoryrevisie overnemen; er wordt
geen tweede deelprotocol ontworpen.

De OpenAPI-fixture is gepind op OciServe
`fe6594a15c64b217adf7bff50683e40da06d7972`. De driftpoort controleert alle nieuwe
routes en antwoordvelden, inclusief providerfeatures. Contracttests oefenen de
originbinding, omvang, ETag, wachtwoordvalidatie, rate limiting, verlopen/intrekken,
annulering, idempotency, rotatie en redactie van canarywaarden. Widgettests oefenen
root → map → bestand, breadcrumbs, paginering, orgwissel met een laat antwoord,
uitloggen, bevestiging bij intrekken en expliciet kopiëren. De bestaande tekst- en
pakketpoort blijft verantwoordelijk voor corrupte of onveilige inhoud.
