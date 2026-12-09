# syntax=docker/dockerfile:1
#
# Toolchain image for the native Linux CS 1.6 build.
#
# Sources are NOT baked into this image. scripts/build.sh patches the
# pinned tree on the host, then targets/linux/build.sh bind-mounts the
# repo at /work and re-invokes itself inside a container of this image
# with OPENSTRIKE_LINUX_NATIVE=1. So the container path and a native
# Linux dev box run the exact same build steps; the container is just
# the reproducible way to get the toolchain.
#
# The base is pinned by DIGEST, not by tag. A tag moves and defeats every
# other pin in the repo (the whole reason PINS.md exists). This is the
# multi-arch index digest of debian:trixie-slim, so it resolves to
# linux/arm64 on Apple Silicon and linux/amd64 on an x86 host from the one
# line below.
ARG BASE=debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
FROM ${BASE}

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV DEBIAN_FRONTEND=noninteractive

# build-essential / cmake / ninja-build / python3: engine waf + client cmake.
# libsdl2-dev + pkg-config: the engine resolves SDL2 through pkg-config.
# libfreetype-dev: the menu font backend links it.
# patchelf: rewrite rpath to $ORIGIN so the assembled tree runs with no
#   system engine libraries present.
# zstd / curl / ca-certificates: scripts/fetch-content.sh unpacks the pack.
# git: waf reads the engine commit for the build number.
# xvfb / xauth / libgl1 / mesa DRI / glu: a software-GL framebuffer for the
#   boot smoke test (a headless container has no DISPLAY).
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      build-essential \
      cmake \
      ninja-build \
      python3 \
      libsdl2-dev \
      libfreetype-dev \
      pkg-config \
      patchelf \
      git \
      zstd \
      curl \
      ca-certificates \
      xvfb \
      xauth \
      libgl1 \
      libgl1-mesa-dri \
      libglu1-mesa \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /work
