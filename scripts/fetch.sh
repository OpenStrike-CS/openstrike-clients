#!/usr/bin/env bash
#
# Fetch the pinned sources into src/.
#
#   scripts/fetch.sh [component...]
#
# Every pin is a commit SHA in PINS.md, against a fork in this
# organization. Not a branch, not a tag, and not upstream: a branch
# moves under you and upstream is somebody else's infrastructure. The
# originals stay as a second remote so a deliberate pull is one
# command, and an accidental one is impossible.
set -uo pipefail
cd "$(dirname "$0")/.."

ORG="${OPENSTRIKE_ORG:-https://github.com/OpenStrike-CS}"
SRC="src"

# name|repo|commit|upstream
PINS=$(cat <<'EOF'
engine-web|xash3d-fwgs|1414fc281b6dc986378ea7ae35086c62d782a865|https://github.com/FWGS/xash3d-fwgs
engine-native|xash3d-fwgs|12203a90b8e913bc354cb4785c4c87af8f4b5f8f|https://github.com/FWGS/xash3d-fwgs
client|cs16-client|1f261dc26bcb87d2bd7b5a952fe717b9b918621c|https://github.com/FWGS/cs16-client
emsdk|emsdk|a533d4afb7acd6989c49416ebae43c06bb10c87e|https://github.com/emscripten-core/emsdk
sdl|SDL|7a44b1ab002cee6efa56d3b4c0e146b7fbaed80b|https://github.com/libsdl-org/SDL
EOF
)

die()  { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
note() { printf '  %s\n' "$*"; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }

fetch_one() {
  local name="$1" repo="$2" commit="$3" upstream="$4"
  local dir="$SRC/$name"

  step "$name  ($repo @ $commit)"

  if [ ! -d "$dir/.git" ]; then
    mkdir -p "$(dirname "$dir")"
    git clone --quiet "$ORG/$repo.git" "$dir" || die "clone of $repo failed"
    # Upstream is a remote we pull from on purpose, never a build
    # input. Naming it here means nobody has to go looking for it.
    git -C "$dir" remote add upstream "$upstream" 2>/dev/null || true
    note "cloned"
  fi

  # A pin that is not in the fork is the whole failure mode this
  # setup exists to prevent, so say so plainly rather than let the
  # checkout fail with git's wording.
  if ! git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null; then
    git -C "$dir" fetch --quiet origin || true
  fi
  git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null \
    || die "$commit is not in $ORG/$repo. The pin and the fork disagree; fix PINS.md or push the commit."

  git -C "$dir" checkout --quiet --detach "$commit" || die "checkout of $commit failed"
  git -C "$dir" submodule update --init --recursive --quiet
  note "at $(git -C "$dir" rev-parse --short HEAD)"
}

want=("$@")
printf '%s\n' "$PINS" | while IFS='|' read -r name repo commit upstream; do
  [ -z "$name" ] && continue
  if [ ${#want[@]} -gt 0 ]; then
    case " ${want[*]} " in *" $name "*) ;; *) continue ;; esac
  fi
  fetch_one "$name" "$repo" "$commit" "$upstream"
done

echo
echo "sources ready under $SRC/"
