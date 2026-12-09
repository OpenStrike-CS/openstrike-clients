#!/usr/bin/env bash
#
# The macOS target (arm64, Release).
#
# A port of the working build from the monorepo this repo was split out
# of (MELI_CS16: scripts/build/{build,assemble-from-build}.sh, the
# cs16-build-mac and cs16-assemble skills). The flags here are reused
# verbatim from that build; none are invented.
#
# Output in $OPENSTRIKE_OUT: a runnable CS 1.6 client tree that launches
# on a clean arm64 Mac with nothing installed beyond the OS. The engine
# binary and every bundled dylib are ad-hoc codesigned so Gatekeeper
# does not refuse them on first run.
#
# x86_64 / universal is out of scope for v1 (arm64 only). A second arch
# is a future change: waf would configure a second target and the two
# installs would be lipo'd together.
set -uo pipefail
cd "$(dirname "$0")/../.."
ROOT="$PWD"

OUT="${OPENSTRIKE_OUT:?set by scripts/build.sh}"

die()  { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }

JOBS="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

# --- 1. preflight ----------------------------------------------------------
step "1. Preflight"

case "$(uname -m)" in
  arm64) ;;
  *) die "this target builds arm64 only; host is $(uname -m).
x86_64 / universal is out of scope for v1 (see the header of this file)." ;;
esac

[ -d src/engine-native ] || die "no src/engine-native. Run scripts/fetch.sh first."
[ -d src/client ]        || die "no src/client. Run scripts/fetch.sh first."

need() { command -v "$1" >/dev/null || die "$2 not on PATH ($1 missing)"; }
need python3 "python3 (waf needs it)"
need cmake   "cmake"
need git     "git"
need codesign "codesign (Xcode command line tools)"
[ -x src/engine-native/waf ] || die "src/engine-native/waf missing; the engine checkout is incomplete."

# waf finds SDL through pkg-config (--sdl-use-pkgconfig below), so brew's
# SDL2 is used instead of a framework under /Library/Frameworks. On Apple
# Silicon that package is sdl2 or its sdl2-compat drop-in.
SDL_PREFIX="$(brew --prefix sdl2 2>/dev/null || brew --prefix sdl2-compat 2>/dev/null || true)"
[ -n "$SDL_PREFIX" ] || die "sdl2 missing (brew install sdl2, or sdl2-compat)"
export PKG_CONFIG_PATH="$SDL_PREFIX/lib/pkgconfig:/opt/homebrew/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
note "python3  $(command -v python3)"
note "cmake    $(cmake --version | head -1)"
note "sdl2     $SDL_PREFIX"
note "jobs     $JOBS"

# Intermediate build/install trees live outside $OUT (which holds only the
# runnable artifact) and are gitignored by /build and /content.
WORK="$ROOT/build/macos"
ENGINE_STAGE="$WORK/engine"
CS16_BUILD="$WORK/cs16-build"
CS16_STAGE="$WORK/cs16"
CONTENT="$ROOT/content"
mkdir -p "$WORK"

# --- 2. engine (waf, arm64 Release) ----------------------------------------
step "2. Engine  (waf -T release, arm64)"
# -T release: optimized build. --sdl-use-pkgconfig: link brew SDL2, not a
# system framework. No -8 here: that flag forces a 64-bit target on an
# intel host, and arm64 has no 32-bit mode to opt out of. Ported verbatim
# from the monorepo build (cs16-build-mac).
# Purge the engine waf build dir before configure. It lives inside the
# pinned source tree (src/engine-native/build) and is shared by every
# target, so a prior target's objects (e.g. the Linux container's ELF .o)
# would reach this target's linker ("unknown file type"/"not a mach-o").
# distclean forces a clean reconfigure+rebuild for this toolchain.
( cd src/engine-native && ./waf distclean >/dev/null 2>&1 || true )
rm -rf "$ENGINE_STAGE"
( cd src/engine-native && ./waf configure -T release --sdl-use-pkgconfig ) \
  || die "engine configure failed"
( cd src/engine-native && ./waf build -j"$JOBS" ) \
  || die "engine build failed"
( cd src/engine-native && ./waf install --destdir="$ENGINE_STAGE" ) \
  || die "engine install failed"

[ -x "$ENGINE_STAGE/xash3d" ] || die "engine install produced no xash3d binary"
[ -f "$ENGINE_STAGE/libxash.dylib" ] || die "engine install missing libxash.dylib"
[ -f "$ENGINE_STAGE/libref_gl.dylib" ] || die "engine install missing libref_gl.dylib (GL renderer)"
[ -f "$ENGINE_STAGE/filesystem_stdio.dylib" ] || die "engine install missing filesystem_stdio.dylib"
note "engine staged at $ENGINE_STAGE"

# --- 3. client (cmake Release) ---------------------------------------------
step "3. Client  (cmake Release)"
# The two MAINUI flags are mandatory: without them cmake goes looking for
# Freetype and dies in FindFreetype, which reads as a missing system
# package rather than the wrong renderer being selected (same trap the web
# target documents). BUILD_SERVER=OFF: the player client ships no server.
#
# -Wno-#warnings: YaPB targets macOS 10.9 and the current SDK's libc++
# emits "#warning selected platform no longer supported"; YaPB also sets
# -Werror, which would turn that into a build failure. clang-only flag,
# ported from the monorepo build.
rm -rf "$CS16_BUILD" "$CS16_STAGE"
cmake -S src/client -B "$CS16_BUILD" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$CS16_STAGE" \
  -DBUILD_CLIENT=ON -DBUILD_MAINUI=ON -DBUILD_SERVER=OFF \
  -DMAINUI_USE_CUSTOM_FONT_RENDER=ON -DMAINUI_USE_STB=ON \
  -DCMAKE_C_FLAGS="-Wno-#warnings" \
  -DCMAKE_CXX_FLAGS="-Wno-#warnings" \
  || die "client configure failed"
cmake --build "$CS16_BUILD" -j"$JOBS" || die "client build failed"
cmake --install "$CS16_BUILD" --prefix "$CS16_STAGE" || die "client install failed"

[ -n "$(find "$CS16_STAGE" -path '*/cl_dlls/*' -type f)" ] || die "client install produced no cl_dlls"
note "client staged at $CS16_STAGE"

# --- 4. assemble -----------------------------------------------------------
step "4. Assemble  (into $OUT)"
# The engine dlopen()s its side modules (libxash, libref_gl,
# filesystem_stdio, libmenu) from the directory holding the binary, and
# loads the client/menu/game dylibs from cstrike/{cl_dlls,dlls} inside the
# game dir. cmake and waf leave them under their own install prefixes, not
# in that one tree, so every file is COPIED into place (never symlinked:
# a symlink into build/ breaks the moment build/ is wiped, and a release
# archive of symlinks ships dangling links). Ported from cs16-assemble.
rm -rf "$OUT"
mkdir -p "$OUT"

# Order matters: the game content (Valve's assets) goes down first, then the
# freshly built binaries overlay it, so a build always wins over anything of
# the same name that might ship in the content pack.
note "cstrike/ content via scripts/fetch-content.sh"
scripts/fetch-content.sh --into "$CONTENT" || die "content fetch failed"
[ -d "$CONTENT/cstrike" ] || die "fetch-content produced no $CONTENT/cstrike"
mkdir -p "$OUT/cstrike"
cp -R "$CONTENT/cstrike"/. "$OUT/cstrike"/

note "engine binary + side dylibs"
cp -R "$ENGINE_STAGE"/ "$OUT"/

note "client cstrike/cl_dlls (built, overlaid on content)"
cp -R "$CS16_STAGE"/ "$OUT"/

# Drop CI-only tooling we never launch (present only if waf installed it).
for junk in xash-clang-format xrcon-tui mdldec; do
  [ -e "$OUT/$junk" ] && rm -f "$OUT/$junk" && note "removed tool $junk"
done

# --- 5. SDL runtime --------------------------------------------------------
step "5. Bundle SDL runtime"
# The engine links SDL through brew's absolute path. Copy the dylibs next
# to the binary and rewrite every /opt/homebrew or /usr/local reference to
# @loader_path so a clean machine with no Homebrew still loads them.
# sdl2-compat is a shim over SDL3, so SDL3 comes along too. Ported from the
# monorepo assemble (bundle_sdl_darwin).
for f in "$SDL_PREFIX"/lib/libSDL2*.dylib "$SDL_PREFIX"/lib/libSDL3*.dylib; do
  [ -f "$f" ] && cp -f "$f" "$OUT/" && note "bundled $(basename "$f")"
done
SDL3_PREFIX="$(brew --prefix sdl3 2>/dev/null || true)"
if [ -n "$SDL3_PREFIX" ] && [ -d "$SDL3_PREFIX/lib" ]; then
  for f in "$SDL3_PREFIX"/lib/libSDL3*.dylib; do
    [ -f "$f" ] && cp -f "$f" "$OUT/" && note "bundled $(basename "$f")"
  done
fi
# A bundled dylib's own id (LC_ID_DYLIB) is still its absolute brew path;
# -change rewrites dependencies but not the id, so set the id separately.
# Otherwise a module that resolved it by that absolute path would miss it on
# a machine with no Homebrew.
for f in "$OUT"/libSDL2*.dylib "$OUT"/libSDL3*.dylib; do
  [ -f "$f" ] || continue
  install_name_tool -id "@loader_path/$(basename "$f")" "$f" 2>/dev/null || true
done
find "$OUT" -maxdepth 3 -type f \( -name '*.dylib' -o -perm -u+x \) 2>/dev/null | while read -r f; do
  file "$f" | grep -q Mach-O || continue
  otool -L "$f" 2>/dev/null | awk 'NR>1 {print $1}' | while read -r dep; do
    case "$dep" in
      /opt/homebrew/*|/usr/local/*)
        base="$(basename "$dep")"
        if [ -f "$OUT/$base" ]; then
          install_name_tool -change "$dep" "@loader_path/$base" "$f" 2>/dev/null || true
        fi
        ;;
    esac
  done
done

# --- 6. launcher -----------------------------------------------------------
cat > "$OUT/play.sh" <<'EOS'
#!/usr/bin/env bash
# Generated by targets/macos/build.sh. Source build.
set -uo pipefail
DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$DIR/xash3d" -game cstrike "$@"
EOS
chmod +x "$OUT/play.sh"

# --- 7. layout gates -------------------------------------------------------
step "7. Verify layout"
# BUILD_SERVER=OFF (a mandatory flag): this is the player client, so there
# is no cstrike/dlls/cs_arm64.dylib server game library. The engine side
# modules and the client/menu dylibs are what must be present.
[ -x "$OUT/xash3d" ] || die "xash3d binary missing"
[ -f "$OUT/libxash.dylib" ] || die "libxash.dylib missing"
[ -f "$OUT/filesystem_stdio.dylib" ] || die "filesystem_stdio.dylib missing"
[ -f "$OUT/libref_gl.dylib" ] || die "libref_gl.dylib missing (GL renderer)"
[ -f "$OUT/cstrike/cl_dlls/client_arm64.dylib" ] || die "client_arm64.dylib missing"
[ -f "$OUT/cstrike/cl_dlls/menu_arm64.dylib" ] || die "menu_arm64.dylib missing"
file "$OUT/xash3d" | grep -q arm64 || die "xash3d is not arm64"
note "layout ok"

# --- 8. ad-hoc codesign ----------------------------------------------------
step "8. Codesign (ad-hoc)"
# Gatekeeper refuses an unsigned dylib the first time the engine dlopen()s
# it. Ad-hoc (-s -) signing clears that without a developer identity. Sign
# every Mach-O individually, then the binary; --force replaces any stale CI
# signature. Quarantine is stripped first so a downloaded tree is testable.
xattr -dr com.apple.quarantine "$OUT" 2>/dev/null || true
find "$OUT" -type f \( -name '*.dylib' -o -perm -u+x \) 2>/dev/null | while read -r f; do
  file "$f" | grep -q Mach-O || continue
  codesign -s - --force "$f" >/dev/null 2>&1 && printf '  signed %s\n' "${f#"$OUT"/}"
done
codesign -s - --force "$OUT/xash3d" >/dev/null 2>&1 || die "codesign of xash3d failed"
codesign -dv "$OUT/xash3d" 2>&1 | grep -qi 'Signature=adhoc' \
  || die "xash3d does not report an ad-hoc signature after signing"
note "xash3d: ad-hoc signature verified"

(cd "$OUT" && shasum -a 256 xash3d ./*.dylib > SHA256SUMS 2>/dev/null || true)

step "macOS client assembled in $OUT"
