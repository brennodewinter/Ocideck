# OciDeck — Guide de l’utilisateur

> **Stichting LibreKAT** · 2026-11-30

Créez des présentations et des documents avec OciDeck. Commencez dans le navigateur ou installez l’application pour travailler dans des dossiers de projet locaux.

## Ouvrir ou installer OciDeck

### Navigateur

[Ouvrir OciDeck dans le navigateur](https://ocideck.librekat.nl/). Aucune installation nécessaire. Téléchargez votre travail avant de fermer l’onglet. Vous pouvez aussi conserver une copie d’une présentation dans le navigateur, mais elle peut disparaître si vous effacez les données du site.

### Windows

1. Sur la page des [versions d’OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest), téléchargez le programme d’installation Windows x64, `ocideck-windows-x64-setup-<version>.exe`.
2. Lancez-le, puis ouvrez OciDeck depuis le menu Démarrer. Sans droits administrateur, installez-le pour votre compte. Si SmartScreen signale un fichier non signé, suivez les étapes de vérification des notes de version. Si une règle bloque l’installation, contactez votre administrateur.
3. Pour mettre à jour, quittez OciDeck et lancez le nouveau programme d’installation. Vous pouvez aussi extraire le ZIP portable et ouvrir `OciDeck/ocideck.exe`.

### macOS

1. Téléchargez le ZIP macOS sur la page des [versions d’OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). L’application est signée et notariée. Elle nécessite macOS 12 ou ultérieur et fonctionne sur Apple Silicon et Intel.
2. Extrayez le ZIP, déplacez `OciDeck.app` dans Applications puis ouvrez-la. Pour mettre à jour, quittez OciDeck et remplacez l’application.
3. Sur Apple Silicon, vous pouvez aussi utiliser [le dépôt Homebrew d’OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Choisissez un paquet x86 64 bits sur la page des [versions d’OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu ou Linux Mint.** Installez le `.deb` avec le gestionnaire de paquets. Sur Debian 13, utilisez l’archive dédiée.
- **Fedora ou openSUSE.** Installez le `.rpm` avec le gestionnaire de paquets.
- **Autres distributions.** Rendez l’AppImage exécutable puis ouvrez-la. Les notes de version indiquent comment utiliser Flatpak ou l’archive portable.
- Pour mettre à jour, installez le nouveau paquet ou remplacez le fichier portable. Conservez votre travail hors du dossier de l’application.

## Créer ou ouvrir une présentation ou un document

1. À l’accueil, choisissez **Nouvelle présentation** ou **Nouveau document**. Utilisez **Ouvrir...** pour un fichier Markdown (`.md`) ou un paquet OciDeck (`.ocideck`).
2. Ajoutez une diapositive et choisissez un type, par exemple titre, liste ou image. Pour un document, écrivez dans l’éditeur visuel ou modifiez la source Markdown.
3. Enregistrez avec `Ctrl+S` sous Windows et Linux, ou `Cmd+S` sur Mac. Dans le navigateur, gardez le fichier téléchargé. Sur le bureau, conservez le dossier de projet entier avec ses médias.

## Présenter, exporter ou partager

- Choisissez **Présentation**. Utilisez les flèches et quittez avec `Esc`. Sous Linux avec Wayland, présentez dans la fenêtre actuelle. Pour un écran séparé, ouvrez l’export HTML hors ligne dans un navigateur sur cet écran.
- Choisissez **Exporter**. Utilisez PDF pour une mise en page fixe, HTML pour un navigateur ou `.ocideck` pour transmettre le travail modifiable et ses médias.
- Lisez les résultats du contrôle de confidentialité et vérifiez la copie à partager. L’export expurgé laisse les données d’origine dans la source. Le navigateur analyse le texte : vérifiez vous-même les photos de personnes.
- Si votre organisation utilise OciServe, ouvrez ses fichiers depuis l’accueil. Pour une invitation ou un lien de partage, suivez les instructions reçues.

## Adapter OciDeck à vos besoins

- Dans **Paramètres**, puis **Général**, choisissez la langue et agrandissez le texte de l’interface jusqu’à 200 %.
- Dans le guide, utilisez la recherche et les commandes de taille du texte.
- Donnez aux images un texte alternatif utile. Pour permettre la lecture par des outils d’assistance, choisissez l’alternative textuelle de l’export HTML et vérifiez le résultat.

## Trouver de l’aide

- [Raccourcis clavier](SHORTCUTS.md)
- [Fonctions et limites d’accessibilité](ACCESSIBILITY.md)
- [Résoudre les problèmes courants](TROUBLESHOOTING_GUIDE.md)
- [Configurer l’enregistrement et la transcription](TRANSCRIPTION_SETUP.md)
- [Référence détaillée en anglais et en néerlandais](USER_GUIDE.md)
