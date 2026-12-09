# OciDeck — Guia do utilizador

> **Stichting LibreKAT** · 2026-11-30

Crie apresentações e documentos com o OciDeck. Comece no navegador ou instale a aplicação para trabalhar com pastas de projeto locais.

## Abrir ou instalar o OciDeck

### Navegador

[Abrir o OciDeck no navegador](https://ocideck.librekat.nl/). Não precisa de instalar nada. Descarregue o seu trabalho antes de fechar o separador. A cópia opcional de uma apresentação no navegador pode desaparecer se limpar os dados do site.

### Windows

1. Descarregue o instalador Windows x64 `ocideck-windows-x64-setup-<version>.exe` nas [versões do OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Execute o instalador e abra o OciDeck no menu Iniciar. Sem permissões de administrador, escolha a instalação para o seu utilizador. Se o SmartScreen avisar que o ficheiro não está assinado, siga os passos de verificação nas notas da versão. Se uma política bloquear a instalação, contacte o administrador.
3. Para atualizar, feche o OciDeck e execute o novo instalador. Se preferir o ZIP portátil, extraia-o e abra `OciDeck/ocideck.exe`.

### macOS

1. Descarregue o ZIP para macOS nas [versões do OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). A aplicação é assinada e autenticada pela Apple. Requer macOS 12 ou posterior e suporta Apple Silicon e Intel.
2. Extraia o ZIP, mova `OciDeck.app` para Aplicações e abra-a. Para atualizar, feche o OciDeck e substitua a aplicação.
3. Em Apple Silicon, também pode usar [o repositório Homebrew do OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Escolha um pacote x86 de 64 bits nas [versões do OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu ou Linux Mint.** Instale o `.deb` com o gestor de pacotes. No Debian 13, use o arquivo próprio.
- **Fedora ou openSUSE.** Instale o `.rpm` com o gestor de pacotes.
- **Outras distribuições.** Dê permissão de execução à AppImage e abra-a. As notas da versão explicam o uso de Flatpak e do arquivo portátil.
- Para atualizar, instale o pacote novo ou substitua o ficheiro portátil. Guarde o seu trabalho fora da pasta da aplicação.

## Criar ou abrir uma apresentação ou documento

1. No ecrã inicial, escolha **Nova apresentação** ou **Novo documento**. Use **Abrir...** para um ficheiro Markdown (`.md`) ou pacote OciDeck (`.ocideck`).
2. Adicione um diapositivo e escolha um tipo, como título, lista ou imagem. Num documento, escreva no editor visual ou altere o código Markdown.
3. Guarde com `Ctrl+S` no Windows e Linux ou `Cmd+S` no Mac. No navegador, conserve o ficheiro descarregado. No computador, mantenha toda a pasta do projeto com os seus ficheiros multimédia.

## Apresentar, exportar ou partilhar

- Escolha **A apresentar**, navegue com as setas e saia com `Esc`. Em Linux com Wayland, apresente na janela atual. Para usar outro ecrã, abra a exportação HTML offline no navegador desse ecrã.
- Escolha **Exportar**. Use PDF para um formato fixo, HTML para o navegador ou `.ocideck` para entregar trabalho editável com os respetivos ficheiros multimédia.
- Reveja o controlo de privacidade e a cópia exata a partilhar. Uma exportação com dados ocultados mantém os originais na fonte. No navegador, o controlo analisa texto. Reveja as fotografias de pessoas.
- Se a sua organização usa OciServe, abra os ficheiros no ecrã inicial. Para convites ou ligações de partilha, siga as instruções que recebeu.

## Adaptar o OciDeck às suas necessidades

- Em **Definições**, **Geral**, escolha o idioma e amplie o texto da interface até 200%.
- Neste guia pode procurar uma palavra e ajustar o tamanho do texto com os botões do leitor.
- Adicione texto alternativo útil às imagens. Para permitir a leitura com tecnologias de apoio, escolha a alternativa textual na exportação HTML e verifique o ficheiro.

## Encontrar mais ajuda

- [Atalhos de teclado](SHORTCUTS.md)
- [Funcionalidades e limitações de acessibilidade](ACCESSIBILITY.md)
- [Resolver problemas comuns](TROUBLESHOOTING_GUIDE.md)
- [Configurar gravação e transcrição](TRANSCRIPTION_SETUP.md)
- [Referência detalhada em inglês e neerlandês](USER_GUIDE.md)
