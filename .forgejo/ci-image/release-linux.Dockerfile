# Refresh outside a release. Candidate jobs consume the published digest.
FROM pawprint.vigilis.online/librekat/ocideck-ci:flutter-3.50.2@sha256:0be1592381f0de628a5fb8e04b9391d692b17dd2c613754fa6304d3f8985156b
ARG SOURCE_REVISION
LABEL org.opencontainers.image.revision=$SOURCE_REVISION
RUN apt-get -o APT::Update::Error-Mode=any update \
 && apt-get install -y --no-install-recommends \
      file liblzma-dev libsecret-1-dev libayatana-appindicator3-dev \
      libwebkit2gtk-4.1-dev libmpv-dev libpulse-dev libgstreamer1.0-dev \
      gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-libav rpm \
 && pkg-config --print-errors --exists gstreamer-1.0 libpulse libpulse-simple \
 && rm -rf /var/lib/apt/lists/*
