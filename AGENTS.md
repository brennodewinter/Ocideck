# Repository en issues

- De hoofdrepository is **LibreKAT/Ocideck op Pawprint**:
  https://pawprint.vigilis.online/LibreKAT/Ocideck.
- Maak vóór een verbetering een issue aan in deze Pawprint-repository. Gebruik hiervoor de
  Pawprint/Forgejo-koppeling of `tea` met expliciet `--repo LibreKAT/Ocideck`
  en de login voor `https://pawprint.vigilis.online`.
- Voeg op Pawprint het label `in-progress` toe zodra je een issue oppakt, ook bij hervatting.
  Controleer vóór de eerste wijziging of het label zichtbaar is, zodat andere agents weten
  dat het werk al is opgepakt.
- De GitHub-repository `brennodewinter/Ocideck` is uitsluitend een spiegel
  voor de Windows-builds. Gebruik deze niet voor issues of als hoofdrepository.
- Als toegang tot Pawprint ontbreekt, meld dit dan; maak het issue niet als
  alternatief op GitHub aan.

# Releases

- Publiceer zodra alle verplichte controles en kanaalbewijzen groen zijn.
  Meet de doorlooptijd en registreer overschrijdingen van het vieruurdoel.
- Hervat bij een runneronderbreking de getroffen stap op de vastgelegde bron.
  Gebruik de bewaarde, geverifieerde resultaten van afgeronde stappen.

# Commits en back-up

- Leg wijzigingen altijd vast in kleine, logisch afgebakende commits.
- Gebruik `git commit --signoff` en `git merge --signoff` voor eigen commits.
  Controleer vóór het pushen van een PR-branch of elke nieuwe commit de DCO-trailer van de auteur bevat.
- Push afgeronde commits naar Pawprint als back-up. Gebruik een werkbranch
  tenzij de gebruiker vraagt om rechtstreeks naar de hoofdbranch te pushen.
