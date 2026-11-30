# OciDeck Jitsi

Deze package bevat de Jitsi-provider, sessie, WebRTC-mediakern en XMPP-onderdelen
die OciDeck gebruikt voor native vergaderingen. Ze zijn overgenomen uit
OciDeck `ae3137d69` met behoud van de EUPL-1.2-licentie. OciDeck gebruikt de
package via de bestaande imports, zodat beide apps dezelfde implementatie kunnen
gebruiken.

Importeer `package:ocideck_jitsi/ocideck_jitsi.dart` voor preflight, deelnemen,
microfoonbediening en vertrekken. Een app kan het eigen vertaalmechanisme
doorgeven aan `JitsiLocalization.translate`. De consument beheert de
kamerkeuze, sessierol en zendtoestemming.

Met `MeetingJoinRequest.deferMicrophone` blijft de microfoon dicht tijdens
deelnemen en heronderhandelen. OciDeck levert de PCM-lezer van zijn eigen
WebRTC-binding via `WebrtcMediaCore.readPcmFrames`. Deze optie bepaalt of
de verbinding afzonderlijke audiotracks voor opname beschikbaar heeft.

De bestaande OciDeck-tests onder `test/meetings/` oefenen configuratie,
signalering, media en sessiegedrag via dezelfde implementatie uit.

Voor één besloten kamer kan een native client de provider bouwen met een
`JitsiRoomToken` en een expliciet goedgekeurde serverorigin. De token blijft
buiten `XmppSettings` en profielopslag. Preflight en deelname openen alleen
het WSS-eindpunt zonder query of fragment van dezelfde origin op het primaire XMPP-domein.
De authenticator van Prosody controleert vervolgens de JWT en de kamer.
De bestaande gaststroom blijft de standaard.
