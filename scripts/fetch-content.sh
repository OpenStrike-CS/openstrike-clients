#!/usr/bin/env bash
#
# Resolves the Counter-Strike content the client needs.
#
#   scripts/fetch-content.sh [--into DIR] [--from PATH] [--force-download]
#
# Order, and it is not negotiable:
#
#   1. The player's own installation. They own the game; reading their
#      copy redistributes nothing and downloads nothing.
#   2. Storage this project controls, pinned by SHA-256.
#   3. Nothing else. No third-party host is ever contacted, not as a
#      fallback and not as a default. If both of the above fail, this
#      script fails and says what to do.
#
# See CONTENT.md for the manifest and how to rebuild the pack.
set -uo pipefail

# --- the pin -----------------------------------------------------------
# Change these together, in one commit, and update CONTENT.md.
PACK_NAME="cstrike-pack.tar.zst"
PACK_SHA="247aa1ef854c2df8855e71fb7870b91ade30bce3bea831273c32747783906208"
PACK_BYTES="164522575"
# The project's own content host. This default is deliberate and
# required: someone who clones the repo has to be able to bring the
# environment up, and that means the script knows where to look without
# being told.
#
# The rule it has to satisfy is "no third-party default", not "no
# default". This host is ours. Nobody else can rotate the filename,
# take it down, or decide to stop serving us.
#
# Override with OPENSTRIKE_CONTENT_BASE to run against your own mirror.
CONTENT_DEFAULT=""   # TODO: set to the R2 public URL once the bucket is up
CONTENT_BASE="${OPENSTRIKE_CONTENT_BASE:-$CONTENT_DEFAULT}"

INTO="content"
FROM=""
FORCE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --into) INTO="$2"; shift 2 ;;
    --from) FROM="$2"; shift 2 ;;
    --force-download) FORCE=1; shift ;;
    -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

die()  { printf '\n\033[31m%s\033[0m\n' "$*" >&2; exit 1; }
note() { printf '  %s\n' "$*"; }
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }

sha_of() {
  if command -v shasum >/dev/null; then shasum -a 256 "$1" | cut -d' ' -f1
  else sha256sum "$1" | cut -d' ' -f1; fi
}

# --- 1. the player's own installation ----------------------------------
find_local_install() {
  [ -n "$FROM" ] && { [ -d "$FROM" ] && printf '%s' "$FROM"; return; }
  local c
  for c in \
    "$HOME/Library/Application Support/Steam/steamapps/common/Half-Life/cstrike" \
    "$HOME/.steam/steam/steamapps/common/Half-Life/cstrike" \
    "$HOME/.local/share/Steam/steamapps/common/Half-Life/cstrike" \
    "/mnt/c/Program Files (x86)/Steam/steamapps/common/Half-Life/cstrike" \
    "$HOME/Games/Half-Life/cstrike"
  do
    # pak0.pk3 is absent in GoldSrc; the giveaway is the wad plus maps
    if [ -d "$c" ] && [ -f "$c/cstrike.wad" ]; then printf '%s' "$c"; return; fi
  done
}

step "1. Looking for your own Counter-Strike installation"
if [ "$FORCE" -eq 1 ]; then
  note "skipped, --force-download given"
  SRC=""
else
  SRC=$(find_local_install)
fi

if [ -n "$SRC" ]; then
  note "found: $SRC"
  mkdir -p "$INTO"
  # copy rather than symlink: the build writes into this tree and must
  # never touch the player's install
  if command -v rsync >/dev/null; then
    rsync -a --delete "$SRC/" "$INTO/cstrike/"
  else
    rm -rf "$INTO/cstrike"; mkdir -p "$INTO/cstrike"; cp -R "$SRC/." "$INTO/cstrike/"
  fi
  note "copied into $INTO/cstrike"
  echo
  echo "content ready, nothing downloaded"
  exit 0
fi
note "not found"

# --- 2. storage this project controls ----------------------------------
step "2. Falling back to the project's own storage"
[ -z "$CONTENT_BASE" ] && die \
"No local installation found, and no content host is configured.

CONTENT_DEFAULT in this script is empty, which means the project's own
host has not been set up yet. That is a bug in the checkout, not
something you did wrong.

Meanwhile:

  install Counter-Strike 1.6 and run this again, or
  point --from at an existing cstrike directory, or
  set OPENSTRIKE_CONTENT_BASE to a mirror you control.

See CONTENT.md."

mkdir -p "$INTO"
PACK="$INTO/$PACK_NAME"

if [ -f "$PACK" ] && [ "$(sha_of "$PACK")" = "$PACK_SHA" ]; then
  note "already downloaded and verified"
else
  note "downloading from the configured host"
  curl -fL --retry 3 --retry-delay 2 --progress-bar \
    -o "$PACK.part" "$CONTENT_BASE/$PACK_NAME" \
    || die "download failed. The host is ours; if it is down, see CONTENT.md for how to rebuild the pack from an installation."
  mv "$PACK.part" "$PACK"
fi

step "3. Verifying"
got=$(sha_of "$PACK")
if [ "$got" != "$PACK_SHA" ]; then
  rm -f "$PACK"
  die "SHA-256 mismatch, nothing was unpacked.

  expected  $PACK_SHA
  got       $got

The file was deleted. Either the pin is stale or the download is not
what it claims to be. Do not work around this."
fi
note "sha256 ok"
note "size $(wc -c < "$PACK") bytes (expected $PACK_BYTES)"

step "4. Unpacking"
rm -rf "$INTO/cstrike"
tar --use-compress-program=unzstd -xf "$PACK" -C "$INTO" \
  || die "unpack failed. Is zstd installed?"
note "into $INTO/cstrike"

echo
echo "content ready"
