# ==========================================
# Phase 1: Build Flutter Web bundle
# ==========================================
FROM --platform=linux/amd64 debian:bookworm-slim AS builder

ARG FLUTTER_VERSION=3.41.7
ARG FOLKSART_API=true
ARG FOLKSART_TOS_VERSION=

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    unzip \
    xz-utils \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    | tar -xJ -C /opt

ENV PATH="/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}" \
    PUB_CACHE="/root/.pub-cache"

RUN git config --global --add safe.directory /opt/flutter \
    && flutter config --no-analytics --enable-web

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY analysis_options.yaml ./
COPY lib ./lib
COPY web ./web
COPY assets ./assets

RUN flutter build web --release \
    --dart-define=FOLKSART_API=${FOLKSART_API} \
    --dart-define=FOLKSART_TOS_VERSION=${FOLKSART_TOS_VERSION} \
    --no-web-resources-cdn \
    --pwa-strategy=none

# ==========================================
# Phase 2: Minimal Node BFF runtime image
# ==========================================
FROM node:22-alpine

RUN addgroup -g 10001 -S folksart && adduser -u 10001 -S -G folksart folksart

WORKDIR /app

COPY --from=builder --chown=10001:10001 /app/build/web ./build/web
COPY --chown=10001:10001 integration/server.mjs ./integration/server.mjs

ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=8767 \
    FOLKSART_WEB_ROOT=/app/build/web

USER 10001:10001

EXPOSE 8767

CMD ["node", "integration/server.mjs"]
