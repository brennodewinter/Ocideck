# OciDeck — Guía del usuario

> **Stichting LibreKAT** · 2026-11-30

Crea presentaciones y documentos con OciDeck. Empieza en el navegador o instala la aplicación de escritorio para trabajar con carpetas de proyecto locales.

## Abrir o instalar OciDeck

### Navegador

[Abrir OciDeck en el navegador](https://ocideck.librekat.nl/). No necesitas instalar nada. Descarga tu trabajo antes de cerrar la pestaña. La copia opcional de una presentación en el navegador puede desaparecer si borras los datos del sitio.

### Windows

1. Descarga el instalador de Windows x64 `ocideck-windows-x64-setup-<version>.exe` desde las [versiones de OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).
2. Ejecuta el instalador y abre OciDeck desde el menú Inicio. Sin permisos de administrador, elige la instalación para tu cuenta. Si SmartScreen avisa de que el instalador no está firmado, verifica la descarga siguiendo las notas de la versión. Si una política bloquea la instalación, consulta al administrador.
3. Para actualizar, cierra OciDeck y ejecuta el instalador nuevo. Si prefieres el ZIP portátil, extráelo y abre `OciDeck/ocideck.exe`.

### macOS

1. Descarga el ZIP para macOS desde las [versiones de OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest). La aplicación está firmada y certificada por Apple. Requiere macOS 12 o posterior y funciona en Apple Silicon e Intel.
2. Extrae el ZIP, mueve `OciDeck.app` a Aplicaciones y ábrela. Para actualizar, cierra OciDeck y reemplaza la aplicación.
3. En Apple Silicon también puedes usar [el repositorio de Homebrew de OciDeck](https://pawprint.vigilis.online/LibreKAT/homebrew-ocideck).

### Linux

Elige un paquete x86 de 64 bits en las [versiones de OciDeck](https://pawprint.vigilis.online/LibreKAT/Ocideck/releases/latest).

- **Debian 13, Ubuntu o Linux Mint.** Instala el `.deb` con el gestor de paquetes. En Debian 13, usa el archivo específico.
- **Fedora u openSUSE.** Instala el `.rpm` con el gestor de paquetes.
- **Otras distribuciones.** Da permiso de ejecución al AppImage y ábrelo. Las notas explican cómo usar Flatpak y el archivo portátil.
- Para actualizar, instala el paquete nuevo o reemplaza la descarga portátil. Guarda tu trabajo fuera de la carpeta de la aplicación.

## Crear o abrir una presentación o un documento

1. En la pantalla de inicio elige **Nueva presentación** o **Nuevo documento**. Usa **Abrir...** para un archivo Markdown (`.md`) o un paquete de OciDeck (`.ocideck`).
2. Añade una diapositiva y elige un tipo, como título, lista o imagen. Puedes escribir un documento en el editor visual o editar el código Markdown.
3. Guarda con `Ctrl+S` en Windows y Linux, o `Cmd+S` en Mac. En el navegador, conserva la descarga. En el escritorio, mantén la carpeta del proyecto completa con sus archivos multimedia.

## Presentar, exportar o compartir

- Elige **Presentación**. Usa las flechas y sal con `Esc`. En Linux con Wayland, presenta en la ventana actual. Si usas otra pantalla, abre la exportación HTML sin conexión en un navegador en esa pantalla.
- Elige **Exportar**. Usa PDF para un diseño fijo, HTML para un navegador o `.ocideck` para compartir el trabajo editable y sus medios.
- Revisa el control de privacidad y la copia exacta que vas a compartir. Al exportar con datos ocultos, la fuente conserva los datos originales. En el navegador se analiza el texto, así que revisa también las fotos de personas.
- Si tu organización usa OciServe, abre sus archivos desde la pantalla de inicio. Para enlaces de invitación o compartidos, sigue las instrucciones que recibiste.

## Adaptar OciDeck a tus necesidades

- En **Configuración**, **General**, puedes elegir el idioma y ampliar el texto de la interfaz hasta el 200 %.
- Busca una palabra con el botón de búsqueda de esta guía y cambia el tamaño con los botones de texto.
- Escribe texto alternativo útil para las imágenes. Para facilitar el uso de tecnologías de asistencia, activa la alternativa textual al exportar a HTML y comprueba el archivo.

## Encontrar más ayuda

- [Atajos de teclado](SHORTCUTS.md)
- [Funciones y límites de accesibilidad](ACCESSIBILITY.md)
- [Solucionar problemas frecuentes](TROUBLESHOOTING_GUIDE.md)
- [Configurar grabación y transcripción](TRANSCRIPTION_SETUP.md)
- [Referencia detallada en inglés y neerlandés](USER_GUIDE.md)
