# OciDeck — Guida utente

> **Stichting LibreKAT** · 2026-11-30

Con OciDeck puoi creare presentazioni e documenti. Inizia nel browser oppure installa l’app per lavorare con cartelle di progetto locali.

## Aprire o installare OciDeck

### Browser

[Apri OciDeck nel browser](https://ocideck.librekat.nl/). Non devi installare nulla. Scarica il lavoro prima di chiudere la scheda. Una copia della presentazione salvata nel browser è facoltativa e può andare persa se cancelli i dati del sito.

### Windows

1. Scarica il programma di installazione Windows x64 `ocideck-windows-x64-setup-<version>.exe` dalle [versioni di OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Avvia il programma di installazione e apri OciDeck dal menu Start. Se non hai i diritti di amministratore, scegli l’installazione per il tuo utente. Se SmartScreen segnala che il file non è firmato, segui i passaggi di verifica nelle note di rilascio. Se una regola blocca l’installazione, chiedi all’amministratore.
3. Per aggiornare, chiudi OciDeck e avvia il nuovo programma di installazione. In alternativa, estrai lo ZIP portatile e apri `OciDeck/ocideck.exe`.

### macOS

1. Scarica lo ZIP macOS dalle [versioni di OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). L’app è firmata e autenticata da Apple. Richiede macOS 12 o successivo e supporta Apple Silicon e Intel.
2. Estrai lo ZIP, sposta `OciDeck.app` in Applicazioni e aprila. Per aggiornare, esci da OciDeck e sostituisci l’app.
3. Su Apple Silicon puoi anche usare [il tap Homebrew per OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Scegli un pacchetto x86 a 64 bit dalle [versioni di OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu o Linux Mint.** Installa il `.deb` con il gestore dei pacchetti. Per Debian 13 usa l’archivio dedicato.
- **Fedora o openSUSE.** Installa il `.rpm` con il gestore dei pacchetti.
- **Altre distribuzioni.** Rendi eseguibile l’AppImage e aprila. Le note di rilascio spiegano come usare Flatpak e l’archivio portatile.
- Per aggiornare, installa il nuovo pacchetto o sostituisci la copia portatile. Conserva il lavoro fuori dalla cartella dell’app.

## Creare o aprire una presentazione o un documento

1. Nella schermata iniziale scegli **Nuova presentazione** o **Nuovo documento**. Usa **Apri...** per un file Markdown (`.md`) o un pacchetto OciDeck (`.ocideck`).
2. Aggiungi una diapositiva e scegli un tipo, ad esempio titolo, elenco o immagine. Per un documento, scrivi nell’editor visuale o modifica il sorgente Markdown.
3. Salva con `Ctrl+S` su Windows e Linux o con `Cmd+S` su Mac. Nel browser, conserva il file scaricato. Sul computer, mantieni insieme la cartella del progetto e i suoi contenuti multimediali.

## Presentare, esportare o condividere

- Scegli **Presentazione**, usa i tasti freccia ed esci con `Esc`. Su Linux con Wayland, presenta nella finestra corrente. Per un altro schermo, apri l’esportazione HTML offline nel browser di quello schermo.
- Scegli **Esporta**. Usa PDF per un’impaginazione fissa, HTML per il browser o `.ocideck` per condividere il lavoro modificabile con i suoi media.
- Esamina il controllo della privacy e la copia esatta da condividere. Nell’esportazione con dati oscurati, l’originale resta nel sorgente. Il browser controlla il testo: verifica tu le foto di persone.
- Se la tua organizzazione usa OciServe, apri i file dalla schermata iniziale. Per inviti e link di condivisione, segui le istruzioni ricevute.

## Adattare OciDeck alle tue esigenze

- In **Impostazioni**, **Generale**, scegli la lingua dell’interfaccia e ingrandisci il testo fino al 200%.
- In questa guida usa la ricerca per trovare una parola e i pulsanti della dimensione del testo per regolare la lettura.
- Aggiungi testo alternativo utile alle immagini. Per favorire l’uso delle tecnologie assistive, scegli l’alternativa testuale nell’esportazione HTML e verifica il file.

## Trovare altro aiuto

- [Scorciatoie da tastiera](SHORTCUTS.md)
- [Funzioni e limiti di accessibilità](ACCESSIBILITY.md)
- [Risolvere problemi comuni](TROUBLESHOOTING_GUIDE.md)
- [Configurare registrazione e trascrizione](TRANSCRIPTION_SETUP.md)
- [Riferimento dettagliato in inglese e olandese](USER_GUIDE.md)
