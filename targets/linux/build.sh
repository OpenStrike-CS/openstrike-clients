#!/usr/bin/env bash
#
# The Linux target (arm64 or amd64, Release).
#
# A port of the working build from the monorepo this repo was split out
# of (MELI_CS16: scripts/build/{build,assemble-from-build}.sh and the
# cs16-build-linux skill). The waf/cmake flags are reused verbatim from
# that build; none are invented. It is the same 8-step shape as the macOS
# driver (targets/macos/build.sh) with the Linux equivalents substituted:
# no codesign, rpath $ORIGIN in place of @loader_path, .so in place of
# .dylib.
#
# Output in $OPENSTRIKE_OUT: a runnable CS 1.6 client tree that launches
# on a stock Linux box of the built arch with nothing installed beyond the
# base OS. Every bundled library (SDL2, the engine modules) is COPIED and
# its rpath rewritten to $ORIGIN, so no Homebrew/apt engine lib is needed
# at runtime.
#
# Two routes, one entry point:
#   * Container (default, CI-authoritative). Builds the toolchain image
#     from targets/linux/Dockerfile (base pinned by digest), then runs
#     this same script inside it with OPENSTRIKE_LINUX_NATIVE=1 over a
#     bind mount of the repo. On Apple Silicon the platform is linux/arm64,
#     on an x86 host linux/amd64.
#   * Native (OPENSTRIKE_LINUX_NATIVE=1). The real waf + cmake + assemble,
#     on a Linux machine (or inside the container above) with the deps
#     present.
set -uo pipefail
cd "$(dirname "$0")/../.."
ROOT="$PWD"

OUT="${OPENSTRIKE_OUT:?set by scripts/build.sh}"

die()  { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }

# Host arch -> our platform names. aarch64/arm64 and x86_64/amd64 are the
# same targets under different kernel spellings.
case "$(uname -m)" in
  arm64|aarch64) ARCH=arm64; DOCKER_PLATFORM=linux/arm64; ELF_MACHINE="b700" ;;
  x86_64|amd64)  ARCH=amd64; DOCKER_PLATFORM=linux/amd64; ELF_MACHINE="3e00" ;;
  *) die "unsupported arch $(uname -m); this target builds arm64 or amd64." ;;
esac
SUFFIX="_$ARCH"

# ELF detection by magic bytes, not the `file` command: trixie-slim ships no
# `file`, and coreutils (head/od) are always present. ELF magic is 7f454c46
# ("\177ELF"); e_machine lives at byte 18 (2 bytes, little-endian): b700 is
# AArch64, 3e00 is x86-64.
is_elf() { [ "$(head -c4 "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')" = "7f454c46" ]; }
elf_machine() { od -An -tx1 -j18 -N2 "$1" 2>/dev/null | tr -d ' \n'; }

NATIVE="${OPENSTRIKE_LINUX_NATIVE:-0}"

# ===========================================================================
# Container route (default). Build the toolchain image, then re-enter this
# script natively inside it. Everything below the `exit` runs on a Linux box.
# ===========================================================================
if [ "$NATIVE" != "1" ]; then
  step "0. Container route"
  command -v docker >/dev/null || die "docker not on PATH.
Set OPENSTRIKE_LINUX_NATIVE=1 to build directly on a Linux box instead."
  docker info >/dev/null 2>&1 || die "docker daemon not reachable (try: colima start)."

  # Build for the arch the active docker daemon runs natively, never under
  # emulation: a cross-arch emulated build is slow and is not the artifact
  # a player on that arch would run. On Apple Silicon an arm64 daemon gives
  # a linux/arm64 client; on an x86 daemon a linux/amd64 one. Select the
  # daemon with DOCKER_CONTEXT / `docker context use` before running. This
  # overrides the host-arch guess above (which only matters for the native
  # route on a bare-metal Linux box).
  daemon_arch="$(docker info --format '{{.Architecture}}' 2>/dev/null)"
  case "$daemon_arch" in
    aarch64|arm64) ARCH=arm64; DOCKER_PLATFORM=linux/arm64; ELF_MACHINE="b700" ;;
    x86_64|amd64)  ARCH=amd64; DOCKER_PLATFORM=linux/amd64; ELF_MACHINE="3e00" ;;
    *) die "cannot read a supported arch from the docker daemon (got '$daemon_arch')." ;;
  esac
  SUFFIX="_$ARCH"
  note "docker daemon arch $daemon_arch -> building $DOCKER_PLATFORM"

  IMAGE="openstrike-linux-builder:trixie-$ARCH"
  note "building toolchain image $IMAGE (cached after first run)"
  docker build --platform "$DOCKER_PLATFORM" \
    -t "$IMAGE" -f targets/linux/Dockerfile targets/linux \
    || die "toolchain image build failed"

  # $OUT is an absolute host path under $ROOT; the repo is bind-mounted at
  # /work, so translate it to the in-container path.
  case "$OUT" in
    "$ROOT"/*) rel_out="${OUT#"$ROOT"/}" ;;
    *) die "OPENSTRIKE_OUT ($OUT) is not under the repo ($ROOT); the container route needs it bind-mounted." ;;
  esac
  JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

  note "building inside the container"
  docker run --rm --platform "$DOCKER_PLATFORM" \
    -v "$ROOT":/work -w /work \
    -e OPENSTRIKE_OUT="/work/$rel_out" \
    -e OPENSTRIKE_LINUX_NATIVE=1 \
    -e OPENSTRIKE_LINUX_JOBS="$JOBS" \
    "$IMAGE" bash targets/linux/build.sh \
    || die "in-container build failed"

  step "Linux client assembled in $OUT (via container)"
  exit 0
fi

# ===========================================================================
# Native route. From here on we are on a Linux box (bare metal or the
# container above). This mirrors targets/macos/build.sh step for step.
# ===========================================================================
JOBS="${OPENSTRIKE_LINUX_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || nproc 2>/dev/null || echo 4)}"

# --- 1. preflight ----------------------------------------------------------
step "1. Preflight  (native, $ARCH)"

[ -d src/engine-native ] || die "no src/engine-native. Run scripts/fetch.sh first."
[ -d src/client ]        || die "no src/client. Run scripts/fetch.sh first."

need() { command -v "$1" >/dev/null || die "$2 not on PATH ($1 missing)"; }
need python3 "python3 (waf needs it)"
need cmake   "cmake"
need cc      "a C compiler (build-essential / gcc)"
need git     "git"
need pkg-config "pkg-config"
need patchelf "patchelf (rpath rewrite)"
[ -x src/engine-native/waf ] || die "src/engine-native/waf missing; the engine checkout is incomplete."
pkg-config --exists sdl2 || die "sdl2 dev package missing (libsdl2-dev)"

# The container runs as root over a bind mount owned by the host user;
# git refuses to read such a tree until it is marked safe. Harmless on a
# native box that already owns the checkout.
git config --global --add safe.directory '*' 2>/dev/null || true

# cmake prefers Ninja when present; plain Make works too.
GEN=(); command -v ninja >/dev/null && GEN=(-G Ninja)

note "python3  $(command -v python3)"
note "cc       $(cc --version | head -1)"
note "cmake    $(cmake --version | head -1)"
note "sdl2     $(pkg-config --modversion sdl2)"
note "jobs     $JOBS"

# Intermediate build/install trees live outside $OUT (which holds only the
# runnable artifact) and are gitignored under /build and /content.
WORK="$ROOT/build/linux-$ARCH"
ENGINE_STAGE="$WORK/engine"
CS16_BUILD="$WORK/cs16-build"
CS16_STAGE="$WORK/cs16"
CONTENT="$ROOT/content"
mkdir -p "$WORK"

# --- 2. engine (waf, Release) ----------------------------------------------
step "2. Engine  (waf -T release, $ARCH)"
# -T release: optimized build. -8 on amd64 forces the 64-bit target on an
# intel host; arm64 has no 32-bit mode to opt out of, so it is omitted
# there. No --sdl-use-pkgconfig: that flag is a macOS-only escape from
# /Library/Frameworks; on Linux waf finds SDL2 through pkg-config already.
# Ported verbatim from the monorepo build (scripts/build/build.sh).
EXTRA=(); [ "$ARCH" = amd64 ] && EXTRA=(-8)
# Purge the engine waf build dir before configure. It lives inside the
# pinned source tree (src/engine-native/build) and is shared by every
# target, so a prior target's objects (e.g. the Linux container's ELF .o)
# would reach this target's linker ("unknown file type"/"not a mach-o").
# distclean forces a clean reconfigure+rebuild for this toolchain.
( cd src/engine-native && ./waf distclean >/dev/null 2>&1 || true )
rm -rf "$ENGINE_STAGE"
( cd src/engine-native && ./waf configure -T release "${EXTRA[@]}" ) \
  || die "engine configure failed"
( cd src/engine-native && ./waf build -j"$JOBS" ) \
  || die "engine build failed"
( cd src/engine-native && ./waf install --destdir="$ENGINE_STAGE" ) \
  || die "engine install failed"

[ -x "$ENGINE_STAGE/xash3d" ] || die "engine install produced no xash3d binary"
[ -f "$ENGINE_STAGE/libxash.so" ] || die "engine install missing libxash.so"
[ -f "$ENGINE_STAGE/libref_gl.so" ] || die "engine install missing libref_gl.so (GL renderer)"
[ -f "$ENGINE_STAGE/filesystem_stdio.so" ] || die "engine install missing filesystem_stdio.so"
note "engine staged at $ENGINE_STAGE"

# --- 3. client (cmake Release) ---------------------------------------------
step "3. Client  (cmake Release)"
# The two MAINUI flags are mandatory: without them cmake goes looking for
# Freetype and dies in FindFreetype, which reads as a missing system
# package rather than the wrong renderer being selected. BUILD_SERVER=OFF:
# the player client ships no server. No -Wno-#warnings here: that is a
# clang-only flag the macOS build needs; gcc does not recognise it and
# would error, and the monorepo only adds it on darwin.
rm -rf "$CS16_BUILD" "$CS16_STAGE"
cmake -S src/client -B "$CS16_BUILD" "${GEN[@]}" \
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
# The engine dlopen()s its side modules (libxash, libref_gl,
# filesystem_stdio) from the directory holding the binary, and loads the
# client/menu/game .so from cstrike/{cl_dlls,dlls}. cmake and waf leave
# them under their own install prefixes, so every file is COPIED into one
# tree (never symlinked: a symlink into build/ breaks the moment build/ is
# wiped, and a release archive of symlinks ships dangling links). Ported
# from the monorepo assemble.
rm -rf "$OUT"
mkdir -p "$OUT"

# Order matters: game content first, then the freshly built binaries
# overlay it, so a build always wins over anything of the same name that
# might ship in the content pack.
note "cstrike/ content via scripts/fetch-content.sh"
scripts/fetch-content.sh --into "$CONTENT" || die "content fetch failed"
[ -d "$CONTENT/cstrike" ] || die "fetch-content produced no $CONTENT/cstrike"
mkdir -p "$OUT/cstrike"
cp -R "$CONTENT/cstrike"/. "$OUT/cstrike"/

note "engine binary + side .so modules"
cp -R "$ENGINE_STAGE"/. "$OUT"/

note "client cstrike/cl_dlls (built, overlaid on content)"
cp -R "$CS16_STAGE"/. "$OUT"/

# Drop CI-only tooling and AppImage scaffolding we never launch.
for junk in xash-clang-format xrcon-tui mdldec AppRun .DirIcon \
            xash3d-fwgs.png xash3d-fwgs.desktop; do
  [ -e "$OUT/$junk" ] && rm -f "$OUT/$junk" && note "removed $junk"
done

# --- 5. SDL runtime + rpath ------------------------------------------------
step "5. Bundle SDL runtime, rpath \$ORIGIN"
# The engine links SDL2 through the distro's absolute path. Copy the real
# library next to the binary and point every ELF's rpath at its own
# directory so a clean machine with no libsdl2 still loads it. This is the
# Linux equivalent of the macOS @loader_path rewrite.
SDL_SO="$(ldconfig -p 2>/dev/null | awk '/libSDL2-2\.0\.so\.0 /{print $NF; exit}')"
[ -n "$SDL_SO" ] || SDL_SO="$(find /usr/lib /usr/lib64 /lib -name 'libSDL2-2.0.so.0*' 2>/dev/null | head -1)"
[ -n "$SDL_SO" ] && [ -f "$SDL_SO" ] || die "libSDL2-2.0.so.0 not found (libsdl2-dev / libsdl2-2.0-0)"
cp -L "$SDL_SO" "$OUT/libSDL2-2.0.so.0" && note "bundled $(basename "$SDL_SO")"

# Root-level ELF (xash3d + the engine .so + bundled SDL) look beside
# themselves. The cstrike/{cl_dlls,dlls} modules are two dirs down, so they
# look up at the tree root for the same SDL/engine libs.
set_rpath() { patchelf --force-rpath --set-rpath "$2" "$1" 2>/dev/null \
  && note "rpath $2  ${1#"$OUT"/}"; }

find "$OUT" -maxdepth 1 -type f \( -name '*.so' -o -name '*.so.*' -o -name 'xash3d' \) 2>/dev/null \
  | while read -r f; do
      is_elf "$f" || continue
      set_rpath "$f" '$ORIGIN'
    done
find "$OUT/cstrike" -type f \( -name '*.so' -o -name '*.so.*' \) 2>/dev/null \
  | while read -r f; do
      is_elf "$f" || continue
      # cstrike/cl_dlls/x.so and cstrike/dlls/x.so are both two levels deep.
      set_rpath "$f" '$ORIGIN:$ORIGIN/../..'
    done

# --- 6. launcher -----------------------------------------------------------
cat > "$OUT/play.sh" <<'EOS'
#!/usr/bin/env bash
# Generated by targets/linux/build.sh. Source build.
set -uo pipefail
DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LD_LIBRARY_PATH="$DIR${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
exec "$DIR/xash3d" -game cstrike "$@"
EOS
chmod +x "$OUT/play.sh"

# --- 7. layout gates -------------------------------------------------------
step "7. Verify layout"
# BUILD_SERVER=OFF (a mandatory flag): this is the player client, so there
# is no cstrike/dlls server game library gate. The engine side modules and
# the client/menu .so are what must be present. Client libs carry the arch
# suffix cmake stamps on them (client_arm64.so / client_amd64.so).
[ -x "$OUT/xash3d" ] || die "xash3d binary missing"
[ -f "$OUT/libxash.so" ] || die "libxash.so missing"
[ -f "$OUT/filesystem_stdio.so" ] || die "filesystem_stdio.so missing"
[ -f "$OUT/libref_gl.so" ] || die "libref_gl.so missing (GL renderer)"
[ -f "$OUT/libSDL2-2.0.so.0" ] || die "bundled libSDL2-2.0.so.0 missing"
[ -f "$OUT/cstrike/cl_dlls/client$SUFFIX.so" ] || die "cstrike/cl_dlls/client$SUFFIX.so missing"
[ -f "$OUT/cstrike/cl_dlls/menu$SUFFIX.so" ] || die "cstrike/cl_dlls/menu$SUFFIX.so missing"
is_elf "$OUT/xash3d" || die "xash3d is not an ELF binary"
[ "$(elf_machine "$OUT/xash3d")" = "$ELF_MACHINE" ] \
  || die "xash3d e_machine $(elf_machine "$OUT/xash3d") != expected $ELF_MACHINE ($ARCH)"
# rpath actually landed (no system engine libs needed at runtime).
patchelf --print-rpath "$OUT/xash3d" | grep -q '\$ORIGIN' \
  || die "xash3d rpath is not \$ORIGIN"
note "layout ok"

# --- 8. strip + checksum ---------------------------------------------------
step "8. Strip + checksum"
# No codesign on Linux (that is the macOS Gatekeeper step). Strip the
# binaries to shrink the tree, then record hashes for the release.
find "$OUT" -maxdepth 2 -type f \( -name '*.so' -o -name '*.so.*' -o -name 'xash3d' \) 2>/dev/null \
  | while read -r f; do
      is_elf "$f" || continue
      strip --strip-unneeded "$f" 2>/dev/null && note "stripped ${f#"$OUT"/}"
    done
( cd "$OUT" && { sha256sum xash3d ./*.so ./*.so.* 2>/dev/null; } > SHA256SUMS || true )

step "Linux client assembled in $OUT"
