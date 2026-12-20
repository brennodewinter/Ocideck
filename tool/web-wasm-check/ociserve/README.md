# Bestanden openen en terugschrijven

Gebruik de Flutter-versie van de checkout, Node 22, Go 1.27.5 en PostgreSQL
met `pg_config` en de serverprogramma’s. Vanuit de OciDeck-hoofdmap werkt
de proef met een lokale OciServe-checkout die de gepinde commit bevat.

```sh
make check-web
npm ci --prefix tool/web-wasm-check
(cd tool/web-wasm-check && npx playwright install chromium webkit)
bash tool/web-wasm-check/ociserve/run.sh ../OciServe
```

De proef kopieert de vastgelegde serverbron en gebruikt per browser een
lege database op een tijdelijke Unix-socket. De normale HTTPS-routes,
sessies, opslag, rechten en mailwachtrij draaien lokaal. De identiteitsdienst
en de ontvanger van testmail zijn lokale testvoorzieningen. Alleen de naam
van een stap en de beide revisies gaan naar het log.

De webpoort en beide releasepaden gebruiken dezelfde actie. Registreer een
alleen-lezen deploysleutel bij `brenno/OciServe`. Bewaar de privésleutel in
base64 op één regel als Actions-geheim `OCISERVE_READ_KEY` bij
`LibreKAT/Ocideck`. Alleen de ophaalstap gebruikt de sleutel. Die stap
controleert de SSH-hostsleutel van Pawprint en de opgehaalde commit en
verwijdert het tijdelijke sleutelbestand vóór de bouw.

Forks draaien de afzonderlijke Chromium-proef. Voer de volledige proef na
beoordeling uit op een eigen werkbranch. Werk bij een nieuwe serverpin
zowel `checkout.sh` als `run.sh` bij.
