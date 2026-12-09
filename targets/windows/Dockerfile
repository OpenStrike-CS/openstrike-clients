# syntax=docker/dockerfile:1
#
# Toolchain image for the Windows CS 1.6 build, cross-compiled from Linux
# with mingw-w64 (the route chosen in NOTES.md: no Windows runner in CI).
#
# Like the Linux image, sources are NOT baked in: scripts/build.sh patches
# the pinned tree on the host, then targets/windows/build.sh bind-mounts the
# repo and re-invokes itself inside this container with
# OPENSTRIKE_WIN_NATIVE=1, so the container and a native Linux+mingw box run
# the identical build.
#
# Base pinned by digest (a tag would defeat every other pin). Same
# debian:trixie-slim index digest the Linux target uses.
ARG BASE=debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0
FROM ${BASE}

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV DEBIAN_FRONTEND=noninteractive

# mingw-w64: the x86_64 Windows cross toolchain (gcc/g++/windres).
# cmake/ninja/python3/git: client cmake + engine waf + build number.
# zstd/curl/ca-certificates: content fetch and the SDL2 download below.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      mingw-w64 \
      mingw-w64-tools \
      cmake \
      ninja-build \
      python3 \
      git \
      zstd \
      curl \
      xz-utils \
      ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# SDL2 mingw development libraries, pinned by version. The engine (waf) and
# client (cmake) resolve SDL2 from here; SDL2.dll ships next to the binary.
# The tarball provides i686-w64-mingw32/ and x86_64-w64-mingw32/ prefixes
# (lib/pkgconfig/sdl2.pc, include, bin/SDL2.dll). Verified against the
# upstream checksum so a tampered mirror cannot slip a DLL into the client.
# SDL2_SHA256 is intentionally empty: this build has never run, so the real
# checksum is unknown and must be pinned from the lab, not guessed. Build with
#   --build-arg SDL2_SHA256=<sha256 of the tarball>
# to enforce it; left empty the download proceeds with a loud warning so the
# target is buildable while the pin is being confirmed. A wrong guessed hash
# would be worse: it would fail every build and hide the real value.
ARG SDL2_VER=2.30.9
ARG SDL2_SHA256=
RUN curl -fsSL -o /tmp/sdl2-mingw.tar.gz \
      "https://github.com/libsdl-org/SDL/releases/download/release-${SDL2_VER}/SDL2-devel-${SDL2_VER}-mingw.tar.gz" \
 && if [ -n "${SDL2_SHA256}" ]; then echo "${SDL2_SHA256}  /tmp/sdl2-mingw.tar.gz" | sha256sum -c -; \
    else echo "WARNING: SDL2 tarball UNPINNED (set --build-arg SDL2_SHA256=...)"; sha256sum /tmp/sdl2-mingw.tar.gz; fi \
 && mkdir -p /opt/sdl2-mingw \
 && tar -xzf /tmp/sdl2-mingw.tar.gz -C /opt/sdl2-mingw --strip-components=1 \
 && rm /tmp/sdl2-mingw.tar.gz

ENV SDL2_MINGW_PREFIX=/opt/sdl2-mingw/x86_64-w64-mingw32
WORKDIR /work
