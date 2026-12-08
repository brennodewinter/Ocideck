# Refresh on the Linux image builder; release workflows use the published digest.
FROM debian:13-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
ARG SOURCE_REVISION
LABEL org.opencontainers.image.revision=$SOURCE_REVISION
LABEL online.vigilis.ocideck.consumer="debian13"
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
    && apt-get install -y --no-install-recommends nodejs ca-certificates xvfb xauth fonts-dejavu-core libgtk-3-0t64 libsecret-1-0 liblzma5 libayatana-appindicator3-1 libgles2 libegl1 libpulse0 libmpv2 libwebkit2gtk-4.1-0 gstreamer1.0-plugins-good gstreamer1.0-libav \
    && mkdir -p /usr/share/ocideck-consumer \
    && dpkg-query -W -f='${Package}=${Version}\n' | sort > /usr/share/ocideck-consumer/packages.txt \
    && rm -rf /var/lib/apt/lists/*
