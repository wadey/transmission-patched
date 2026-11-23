# syntax=docker/dockerfile:1

ARG BASE_IMAGE=lscr.io/linuxserver/transmission:latest

# Stage 1: compile Transmission from source on the exact same Alpine Edge base
FROM ${BASE_IMAGE} AS builder

RUN \
  apk add --no-cache \
    build-base \
    cmake \
    curl \
    curl-dev \
    git \
    libdeflate-dev \
    libdeflate-static \
    libevent-dev \
    libpsl-dev \
    linux-headers \
    miniupnpc-dev \
    openssl-dev \
    samurai \
    zlib-dev

# Set to a release tag (e.g. 4.1.4) or branch (e.g. main) that the PR applies cleanly to
ARG TRANSMISSION_REF=main
# .diff is a single squashed unified diff, avoiding multi-commit git-apply conflicts
ARG PATCH_URL

RUN  git clone --depth=1 --branch "${TRANSMISSION_REF}" \
    --recurse-submodules --shallow-submodules \
    https://github.com/transmission/transmission.git /src && \
  cd /src && \
  curl -fsSL "${PATCH_URL}" -o /tmp/pr.diff && \
  git apply --stat /tmp/pr.diff && \
  git apply /tmp/pr.diff && \
  cmake -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DENABLE_CLI=ON \
    -DENABLE_DAEMON=ON \
    -DENABLE_GTK=OFF \
    -DENABLE_MAC=OFF \
    -DENABLE_QT=OFF \
    -DENABLE_TESTS=OFF \
    -DENABLE_UTILS=ON \
    -DENABLE_WEB=OFF \
    -DINSTALL_DOC=OFF \
    -DINSTALL_WEB=OFF \
    -DUSE_SYSTEM_DEFLATE=ON \
    -DUSE_SYSTEM_MINIUPNPC=ON \
    -DUSE_SYSTEM_PSL=ON && \
  cmake --build build -j"$(nproc)" && \
  DESTDIR=/staging cmake --install build --strip

# Stage 2: drop patched binaries into the official LinuxServer.io image
FROM ${BASE_IMAGE}

COPY --from=builder /staging/usr/bin/transmission-* /usr/bin/

# Fail the build early if any shared library is missing
RUN transmission-daemon --version && transmission-remote --version
