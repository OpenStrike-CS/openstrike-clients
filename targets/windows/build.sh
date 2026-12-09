#!/usr/bin/env bash
#
# The Windows target (x86_64, Release), cross-compiled with mingw-w64.
#
# NOTES.md chose mingw over MSVC so CI needs no Windows runner: the same
# container route as the Linux target produces xash.exe and its DLLs from a
# Linux box. This driver has NOT yet been run end to end -- it is the first
# Windows build, written from the Linux/macOS drivers and the engine's
# documented mingw cross path. Expect the lab's first run to adjust the waf
# flags, the SDL2 pin and the exact output names; those are called out inline.
#
# Output in $OPENSTRIKE_OUT: a CS 1.6 client tree that runs on a stock
# Windows x64 box. SDL2.dll and the mingw runtime DLLs ship beside xash.exe
# (Windows loads DLLs from the binary's directory, so there is no rpath step
# -- that is the macOS/Linux equivalent this target does not need).
#
# Two routes, one entry point (mirrors targets/linux/build.sh):
#   * Container (default, CI-authoritative). Builds the mingw toolchain
#     image from targets/windows/Dockerfile, then runs this script inside it
#     with OPENSTRIKE_WIN_NATIVE=1 over a bind mount.
#   * Native (OPENSTRIKE_WIN_NATIVE=1). The real waf + cmake + assemble on a
#     Linux box (or the container above) with mingw-w64 and SDL2-mingw present.
set -uo pipefail
cd "$(dirname "$0")/../.."
ROOT="$PWD"

OUT="${OPENSTRIKE_OUT:?set by scripts/build.sh}"

die()  { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }

# x86_64 Windows only for v1 (matches the Linux target's single-arch stance).
# A 32-bit target would swap the mingw prefix to i686-w64-mingw32 and the
# SDL2 prefix likewise.
HOST=x86_64-w64-mingw32
SUFFIX="_amd64"   # cmake stamps the arch on client/menu libs

# PE detection by magic bytes (no `file` in trixie-slim): a PE/DOS image
# starts with "MZ" = 4d5a.
is_pe() { [ "$(head -c2 "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')" = "4d5a" ]; }

NATIVE="${OPENSTRIKE_WIN_NATIVE:-0}"

# ===========================================================================
# Container route (default). Build the toolchain image, re-enter natively.
# ===========================================================================
if [ "$NATIVE" != "1" ]; then
  step "0. Container route"
  command -v docker >/dev/null || die "docker not on PATH.
Set OPENSTRIKE_WIN_NATIVE=1 to build on a Linux box with mingw-w64 installed."
  docker info >/dev/null 2>&1 || die "docker daemon not reachable (try: colima start)."

  # The cross toolchain runs on the daemon's native arch; the *target* is
  # always Windows x86_64 regardless. Use amd64 when available to avoid
  # emulation, else build on whatever the daemon is.
  daemon_arch="$(docker info --format '{{.Architecture}}' 2>/dev/null)"
  case "$daemon_arch" in
    x86_64|amd64)  DOCKER_PLATFORM=linux/amd64 ;;
    aarch64|arm64) DOCKER_PLATFORM=linux/arm64 ;;
    *) DOCKER_PLATFORM="" ;;
  esac
  PLAT=(); [ -n "$DOCKER_PLATFORM" ] && PLAT=(--platform "$DOCKER_PLATFORM")

  IMAGE="openstrike-windows-builder:trixie-mingw"
  note "building toolchain image $IMAGE (cached after first run)"
  # Pass SDL2_SHA256 through if the operator has pinned it.
  SDLARG=(); [ -n "${SDL2_SHA256:-}" ] && SDLARG=(--build-arg "SDL2_SHA256=$SDL2_SHA256")
  docker build "${PLAT[@]}" "${SDLARG[@]}" \
    -t "$IMAGE" -f targets/windows/Dockerfile targets/windows \
    || die "toolchain image build failed"

  case "$OUT" in
    "$ROOT"/*) rel_out="${OUT#"$ROOT"/}" ;;
    *) die "OPENSTRIKE_OUT ($OUT) is not under the repo ($ROOT); the container route needs it bind-mounted." ;;
  esac
  JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

  note "building inside the container"
  docker run --rm "${PLAT[@]}" \
    -v "$ROOT":/work -w /work \
    -e OPENSTRIKE_OUT="/work/$rel_out" \
    -e OPENSTRIKE_WIN_NATIVE=1 \
    -e OPENSTRIKE_WIN_JOBS="$JOBS" \
    "$IMAGE" bash targets/windows/build.sh \
    || die "in-container build failed"

  step "Windows client assembled in $OUT (via container)"
  exit 0
fi

# ===========================================================================
# Native route. On a Linux box with mingw-w64 + SDL2-mingw. Mirrors the
# Linux driver step for step, with the Windows substitutions.
# ===========================================================================
JOBS="${OPENSTRIKE_WIN_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc 2>/dev/null || echo 4)}"

# --- 1. preflight ----------------------------------------------------------
step "1. Preflight  (native cross -> Windows x86_64)"
[ -d src/engine-native ] || die "no src/engine-native. Run scripts/fetch.sh first."
[ -d src/client ]        || die "no src/client. Run scripts/fetch.sh first."

need() { command -v "$1" >/dev/null || die "$2 not on PATH ($1 missing)"; }
need python3 "python3 (waf needs it)"
need cmake   "cmake"
need git     "git"
need "$HOST-gcc"     "mingw-w64 gcc ($HOST-gcc)"
need "$HOST-g++"     "mingw-w64 g++ ($HOST-g++)"
need "$HOST-windres" "mingw-w64 windres ($HOST-windres)"
[ -x src/engine-native/waf ] || die "src/engine-native/waf missing; the engine checkout is incomplete."

# SDL2 mingw prefix: from the Docker image env, or pointed at by the operator
# on a native box. Must hold lib/pkgconfig/sdl2.pc and bin/SDL2.dll.
SDL2_PREFIX="${SDL2_MINGW_PREFIX:-/opt/sdl2-mingw/$HOST}"
[ -f "$SDL2_PREFIX/lib/pkgconfig/sdl2.pc" ] \
  || die "SDL2 mingw not found at $SDL2_PREFIX (set SDL2_MINGW_PREFIX). See targets/windows/Dockerfile."
export PKG_CONFIG_PATH="$SDL2_PREFIX/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
export PKG_CONFIG_LIBDIR="$SDL2_PREFIX/lib/pkgconfig"
# pkg-config for the host, so cmake/waf see the cross SDL2, not a native one.
export PKG_CONFIG="${PKG_CONFIG:-pkg-config}"

git config --global --add safe.directory '*' 2>/dev/null || true
GEN=(); command -v ninja >/dev/null && GEN=(-G Ninja)

note "gcc      $($HOST-gcc --version | head -1)"
note "cmake    $(cmake --version | head -1)"
note "sdl2     $SDL2_PREFIX"
note "jobs     $JOBS"

WORK="$ROOT/build/windows-amd64"
ENGINE_STAGE="$WORK/engine"
CS16_BUILD="$WORK/cs16-build"
CS16_STAGE="$WORK/cs16"
CONTENT="$ROOT/content"
mkdir -p "$WORK"

# --- 2. engine (waf, Release, mingw cross) ---------------------------------
step "2. Engine  (waf -T release, cross -> $HOST)"
# Xash3D FWGS waf cross-compiles when the mingw toolchain is handed to it via
# the standard env (CC/CXX/WINRC). -8 forces the 64-bit target. The SDL2 the
# engine links is the mingw one, found through PKG_CONFIG_PATH above. If the
# lab finds waf wants an explicit --sdl2=<prefix> or a --enable-* instead,
# that is the one flag to add here.
# Purge the engine waf build dir before configure. It lives inside the
# pinned source tree (src/engine-native/build) and is shared by every
# target, so a prior target's objects (e.g. the Linux container's ELF .o)
# would reach this target's linker ("unknown file type"/"not a mach-o").
# distclean forces a clean reconfigure+rebuild for this toolchain.
( cd src/engine-native && ./waf distclean >/dev/null 2>&1 || true )
rm -rf "$ENGINE_STAGE"
export CC="$HOST-gcc" CXX="$HOST-g++" WINRC="$HOST-windres" AR="$HOST-ar" STRIP="$HOST-strip"
( cd src/engine-native && ./waf configure -T release -8 ) \
  || die "engine configure failed (mingw cross)"
( cd src/engine-native && ./waf build -j"$JOBS" ) \
  || die "engine build failed"
( cd src/engine-native && ./waf install --destdir="$ENGINE_STAGE" ) \
  || die "engine install failed"

[ -f "$ENGINE_STAGE/xash.exe" ] || die "engine install produced no xash.exe (check the FWGS Windows binary name)"
note "engine staged at $ENGINE_STAGE"

# --- 3. client (cmake Release, mingw toolchain) ----------------------------
step "3. Client  (cmake Release, cross -> $HOST)"
# Same client flags as Linux/macOS (BUILD_SERVER=OFF player client, the two
# MAINUI flags that keep cmake off Freetype), plus the mingw cross switches.
# No clang -Wno flags here (that is the macOS/clang path).
rm -rf "$CS16_BUILD" "$CS16_STAGE"
cmake -S src/client -B "$CS16_BUILD" "${GEN[@]}" \
  -DCMAKE_SYSTEM_NAME=Windows \
  -DCMAKE_C_COMPILER="$HOST-gcc" \
  -DCMAKE_CXX_COMPILER="$HOST-g++" \
  -DCMAKE_RC_COMPILER="$HOST-windres" \
  -DCMAKE_FIND_ROOT_PATH="/usr/$HOST;$SDL2_PREFIX" \
  -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER \
  -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$CS16_STAGE" \
  -DBUILD_CLIENT=ON -DBUILD_MAINUI=ON -DBUILD_SERVER=OFF \
  -DMAINUI_USE_CUSTOM_FONT_RENDER=ON -DMAINUI_USE_STB=ON \
  || die "client configure failed"
cmake --build "$CS16_BUILD" -j"$JOBS" || die "client build failed"
cmake --install "$CS16_BUILD" --prefix "$CS16_STAGE" || die "client install failed"

[ -n "$(find "$CS16_STAGE" -path '*/cl_dlls/*' -type f)" ] || die "client install produced no cl_dlls"
note "client staged at $CS16_STAGE"

# --- 4. assemble -----------------------------------------------------------
step "4. Assemble  (into $OUT)"
rm -rf "$OUT"; mkdir -p "$OUT"

note "cstrike/ content via scripts/fetch-content.sh"
scripts/fetch-content.sh --into "$CONTENT" || die "content fetch failed"
[ -d "$CONTENT/cstrike" ] || die "fetch-content produced no $CONTENT/cstrike"
mkdir -p "$OUT/cstrike"
cp -R "$CONTENT/cstrike"/. "$OUT/cstrike"/

note "engine binary + side DLL modules"
cp -R "$ENGINE_STAGE"/. "$OUT"/
note "client cstrike/cl_dlls (built, overlaid on content)"
cp -R "$CS16_STAGE"/. "$OUT"/

# --- 5. bundle SDL2 + mingw runtime DLLs -----------------------------------
step "5. Bundle SDL2.dll + mingw runtime DLLs"
# Windows resolves DLLs from the directory of the running .exe, so copying
# them beside xash.exe is the whole story -- no rpath, no manifest.
cp "$SDL2_PREFIX/bin/SDL2.dll" "$OUT/SDL2.dll" || die "SDL2.dll missing in $SDL2_PREFIX/bin"
note "bundled SDL2.dll"

# The mingw C/C++ runtime the engine and client link against. seh is the
# x86_64 exception model; the 32-bit target would use libgcc_s_dw2-1.dll.
GCC_LIBDIR="$(dirname "$($HOST-gcc -print-libgcc-file-name 2>/dev/null)")"
for dll in libgcc_s_seh-1.dll libstdc++-6.dll libwinpthread-1.dll; do
  src="$(find /usr/lib/gcc/$HOST "$GCC_LIBDIR" /usr/$HOST/lib /usr/$HOST/bin -name "$dll" 2>/dev/null | head -1)"
  if [ -n "$src" ]; then cp "$src" "$OUT/$dll" && note "bundled $dll"
  else note "WARNING: $dll not found; a stock Windows box may refuse xash.exe"; fi
done

# --- 6. launcher -----------------------------------------------------------
# A .bat is the Windows equivalent of the Linux play.sh: double-clickable,
# and it keeps the working directory at the tree root.
cat > "$OUT/play.bat" <<'BAT'
@echo off
rem Generated by targets/windows/build.sh. Source build.
cd /d "%~dp0"
start "" "%~dp0xash.exe" -game cstrike %*
BAT
note "wrote play.bat"

# --- 7. layout gates -------------------------------------------------------
step "7. Verify layout"
[ -f "$OUT/xash.exe" ]      || die "xash.exe missing"
is_pe "$OUT/xash.exe"       || die "xash.exe is not a PE image (bad MZ magic)"
[ -f "$OUT/SDL2.dll" ]      || die "SDL2.dll missing"
[ -n "$(find "$OUT/cstrike/cl_dlls" -name "client*.dll" 2>/dev/null)" ] \
  || die "cstrike/cl_dlls/client*.dll missing"
[ -n "$(find "$OUT/cstrike/cl_dlls" -name "menu*.dll" 2>/dev/null)" ] \
  || note "note: menu*.dll not under cl_dlls (the engine may place menu.dll at the root); verify in the lab"
note "layout ok"

# --- 8. strip + checksum ---------------------------------------------------
step "8. Strip + checksum"
# No codesign (macOS Gatekeeper) and no rpath (Linux). Just strip and hash.
find "$OUT" -maxdepth 2 -type f \( -name '*.dll' -o -name '*.exe' \) 2>/dev/null \
  | while read -r f; do
      is_pe "$f" || continue
      "$HOST-strip" --strip-unneeded "$f" 2>/dev/null && note "stripped ${f#"$OUT"/}"
    done
( cd "$OUT" && { sha256sum xash.exe ./*.dll 2>/dev/null; } > SHA256SUMS || true )

step "Windows client assembled in $OUT"
