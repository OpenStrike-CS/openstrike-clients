#!/usr/bin/env bash
#
# Build one target over the one patch set.
#
#   scripts/build.sh <macos|linux|windows|web> [--clean]
#
# Every target applies the SAME patches to the SAME pinned sources.
# That is the point of the layout: a fix for a target is a patch in
# patches/, not a fork of the tree per platform, because four
# divergent trees is how the web client ended up eleven weeks behind
# the native one with nobody noticing.
set -uo pipefail
cd "$(dirname "$0")/.."

TARGET="${1:-}"
CLEAN=0
[ "${2:-}" = "--clean" ] && CLEAN=1

case "$TARGET" in
  macos|linux|windows|web) ;;
  *) echo "usage: $0 <macos|linux|windows|web> [--clean]" >&2; exit 2 ;;
esac

die()  { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
note() { printf '  %s\n' "$*"; }

[ -d src ] || die "no src/. Run scripts/fetch.sh first."

step "1. Patches"
# Applied fresh every build, and checked before being applied: a patch
# that is already in the tree means the pin moved and the patch is
# either redundant or now wrong. Silently skipping it would hide that.
applied=0
for p in patches/*/*.patch; do
  [ -f "$p" ] || continue
  tree="src/$(basename "$(dirname "$p")")"
  [ -d "$tree" ] || { note "skip $(basename "$p"): no $tree"; continue; }
  if git -C "$tree" apply --reverse --check "../../$p" 2>/dev/null; then
    note "already applied: $(basename "$p")"
  elif git -C "$tree" apply "../../$p" 2>/dev/null; then
    note "applied: $(basename "$p")"
    applied=$((applied + 1))
  else
    die "patch does not apply: $p
The pin moved under it, or the patch is stale. Fix the patch; do not
build without it."
  fi
done
note "$applied newly applied"

step "2. Build"
driver="targets/$TARGET/build.sh"
[ -x "$driver" ] || die "no driver at $driver"
[ "$CLEAN" -eq 1 ] && rm -rf "out/$TARGET"
mkdir -p "out/$TARGET"
OPENSTRIKE_OUT="$PWD/out/$TARGET" "$driver" || die "$TARGET build failed"

step "3. What came out"
find "out/$TARGET" -type f -exec ls -l {} \; 2>/dev/null \
  | awk '{printf "  %10s  %s\n", $5, $NF}' | sort -k2
echo
echo "built: out/$TARGET"
