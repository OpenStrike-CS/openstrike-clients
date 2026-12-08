#!/usr/bin/env bash
#
# The WebAssembly target.
#
# Output: the engine, the side modules the engine dlopen()s, and the
# client. openstrike-web consumes these from a release, never from a
# checkout.
set -uo pipefail
cd "$(dirname "$0")/../.."
OUT="${OPENSTRIKE_OUT:?set by scripts/build.sh}"

command -v emcc >/dev/null || {
  echo "emcc not on PATH. Activate the pinned emsdk:" >&2
  echo "  source src/emsdk/emsdk_env.sh" >&2
  exit 1
}

# The client, as a side module.
#
# Three flags here are not optional and the build fails in confusing
# ways without them:
#
#   MAINUI_USE_CUSTOM_FONT_RENDER and MAINUI_USE_STB
#     Without these cmake goes looking for Freetype and dies in
#     FindFreetype, which reads as a missing system package rather
#     than as the wrong renderer being selected.
#
#   EMCC_CFLAGS=-fPIC
#     A side module must be position independent. Without it the link
#     succeeds and the engine's dlopen() fails at runtime with
#     nothing useful in the console.
cd src/client
emcmake cmake -S . -B build-web \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_CLIENT=ON -DBUILD_MAINUI=ON -DBUILD_SERVER=OFF \
  -DMAINUI_USE_CUSTOM_FONT_RENDER=ON -DMAINUI_USE_STB=ON
EMCC_CFLAGS="-fPIC" make -C build-web -j"$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

# --whole-archive, because the engine resolves these symbols through
# dlopen() at runtime. Without it the linker drops everything it
# cannot see a caller for, which is all of it.
EMCC_CFLAGS="-fPIC" em++ -sSIDE_MODULE=1 -O2 \
  -o "$OUT/client_emscripten_wasm32.so" \
  -Wl,--whole-archive build-web/cl_dll/client_emscripten_wasm32.a \
  -Wl,--no-whole-archive

cd ../..
(cd "$OUT" && shasum -a 256 ./*.so > SHA256SUMS 2>/dev/null || true)
