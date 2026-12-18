# Refresh outside a release. The package installation tests still use their
# own clean consumer images, never either of these desktop CI targets.
FROM pawprint.vigilis.online/librekat/ocideck-ci:flutter-3.50.3@sha256:d7604e2e1522f6643c7054de78debf79057803eb54f35542b45d1d9e62ab8f66 AS session
COPY scripts/prepare_linux_probe.sh /usr/local/lib/ocideck/prepare_linux_probe.sh
RUN apt-get -o APT::Update::Error-Mode=any update \
 && bash /usr/local/lib/ocideck/prepare_linux_probe.sh desktop \
 && apt-get install -y --no-install-recommends \
      openbox xdotool x11-utils python3-pil tesseract-ocr sway grim wtype xwayland libwayland-dev \
      libsecret-1-0 libayatana-appindicator3-1 libwebkit2gtk-4.1-0 libpulse0 libgstreamer1.0-0 \
      gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-libav libmpv2 \
      libgl1-mesa-dri libegl-mesa0 \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /usr/share/ocideck-linux-ci \
 && echo session > /usr/share/ocideck-linux-ci/profile \
 && dpkg-query -W > /usr/share/ocideck-linux-ci/packages.tsv
ARG SOURCE_REVISION
LABEL org.opencontainers.image.revision=$SOURCE_REVISION

# The app journey builds against the development libraries. The session
# target above exercises the same bundle on X11 and Wayland without these.
FROM session AS build
RUN apt-get -o APT::Update::Error-Mode=any update \
 && apt-get install -y --no-install-recommends \
      liblzma-dev libsecret-1-dev libayatana-appindicator3-dev libwebkit2gtk-4.1-dev \
      libpulse-dev libgstreamer1.0-dev libmpv-dev \
 && rm -rf /var/lib/apt/lists/* \
 && echo build > /usr/share/ocideck-linux-ci/profile \
 && dpkg-query -W > /usr/share/ocideck-linux-ci/packages.tsv
