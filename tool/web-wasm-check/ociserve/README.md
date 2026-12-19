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

De webpoort en beide releasepaden gebruiken dezelfde actie. Geef de
workflow leestoegang tot de private repository `brenno/OciServe` via een
alleen voor die repository geldige `OCISERVE_READ_TOKEN` als het ingebouwde
taaktoken die toegang mist. De checkout bewaart de referenties niet.
Voer wijzigingen uit een fork na beoordeling op een eigen werkbranch uit.
Werk bij een nieuwe serverpin zowel `action.yml` als `run.sh` bij.
