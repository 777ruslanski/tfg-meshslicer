FROM ubuntu:24.04

ARG BAMBU_STUDIO_VERSION=02.09.02.62
ARG BAMBU_STUDIO_APPIMAGE_SHA256=01a9d25179df6495ecb3d402628232b31a10cff1f8991f052988383adf680eea

RUN apt-get update \
    && apt-get install --no-install-recommends --yes \
        ca-certificates \
        curl \
        libfuse2t64 \
        libgl1 \
        libglu1-mesa \
        libgtk-3-0t64 \
        libgstreamer1.0-0 \
        libgstreamer-plugins-base1.0-0 \
        libwebkit2gtk-4.1-0 \
        libxcb-cursor0 \
        libxcb-xinerama0 \
        libxkbcommon0 \
    && rm -rf /var/lib/apt/lists/*

RUN curl --fail --location --silent --show-error \
        "https://github.com/bambulab/BambuStudio/releases/download/v${BAMBU_STUDIO_VERSION}/BambuStudio_ubu24-v${BAMBU_STUDIO_VERSION}-20261124164959.AppImage" \
        --output /tmp/bambu-studio.AppImage \
    && echo "${BAMBU_STUDIO_APPIMAGE_SHA256}  /tmp/bambu-studio.AppImage" | sha256sum --check --status \
    && chmod +x /tmp/bambu-studio.AppImage \
    && cd /opt \
    && /tmp/bambu-studio.AppImage --appimage-extract \
    && mv /opt/squashfs-root /opt/bambu-studio \
    && printf '#!/bin/sh\nexec /opt/bambu-studio/AppRun "$@"\n' > /usr/local/bin/bambu-studio \
    && chmod +x /usr/local/bin/bambu-studio \
    && rm /tmp/bambu-studio.AppImage

RUN mkdir -p /data/input /data/output /profiles

WORKDIR /data
