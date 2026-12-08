#!/usr/bin/env bash
#
# Publishes the content pack to the project's own R2 bucket.
#
#   scripts/publish-content.sh <path-to-pack.tar.zst>
#
# Run this when the pack changes. It uploads, verifies what landed, and
# tells you the two things you then have to update by hand: the digest
# in CONTENT.md and the pin in fetch-content.sh. Those are deliberate.
# A script that silently repins is a script that can publish a pack
# nobody checked.
#
# Needs wrangler, authenticated against the project's Cloudflare
# account, with R2 enabled on it.
set -uo pipefail

BUCKET="${OPENSTRIKE_R2_BUCKET:-openstrike-cs-assets}"
ACCOUNT="${CLOUDFLARE_ACCOUNT_ID:-}"
KEY="cstrike-pack.tar.zst"

SRC="${1:-}"
[ -z "$SRC" ] && { echo "usage: $0 <path-to-pack.tar.zst>" >&2; exit 2; }
[ -f "$SRC" ] || { echo "no such file: $SRC" >&2; exit 2; }
[ -z "$ACCOUNT" ] && { echo "set CLOUDFLARE_ACCOUNT_ID" >&2; exit 2; }

wr() { CLOUDFLARE_ACCOUNT_ID="$ACCOUNT" npx --yes wrangler "$@"; }
sha_of() {
  if command -v shasum >/dev/null; then shasum -a 256 "$1" | cut -d' ' -f1
  else sha256sum "$1" | cut -d' ' -f1; fi
}

echo "pack:   $SRC"
echo "bytes:  $(wc -c < "$SRC")"
DIGEST=$(sha_of "$SRC")
echo "sha256: $DIGEST"

echo
echo "== bucket =="
if wr r2 bucket list 2>/dev/null | grep -q "$BUCKET"; then
  echo "  $BUCKET exists"
else
  wr r2 bucket create "$BUCKET" || exit 1
fi

echo
echo "== upload =="
# --remote is not optional. Without it wrangler writes to the local
# simulator, the verify step below reads that same local copy back, the
# digests match, and the script reports success while the real bucket
# stays empty. That happened. The guard after this catches it if a
# future wrangler changes the default again.
OUT=$(wr r2 object put "$BUCKET/$KEY" --remote --file "$SRC" \
  --content-type application/zstd \
  --cache-control "public, max-age=31536000, immutable" 2>&1) || { echo "$OUT"; exit 1; }
echo "$OUT"
if printf '%s' "$OUT" | grep -qi "Resource location: local"; then
  echo "
ABORT: that went to the local simulator, not to R2. Nothing was
published. The bucket is untouched." >&2
  exit 1
fi

echo
echo "== verify what actually landed =="
TMP=$(mktemp -d)
wr r2 object get "$BUCKET/$KEY" --remote --file "$TMP/$KEY" >/dev/null 2>&1 || {
  echo "could not read it back" >&2; rm -rf "$TMP"; exit 1; }
BACK=$(sha_of "$TMP/$KEY")
rm -rf "$TMP"
if [ "$BACK" != "$DIGEST" ]; then
  echo "MISMATCH: uploaded $DIGEST, read back $BACK" >&2
  exit 1
fi
echo "  round-trip digest matches"

cat <<EOF

Uploaded. Two things to change by hand, in one commit:

  CONTENT.md                  the manifest row
  scripts/fetch-content.sh    PACK_SHA=$DIGEST
                              PACK_BYTES=$(wc -c < "$SRC")

Then make the bucket readable. Either attach a custom domain in the
dashboard, or turn on the r2.dev subdomain, and set CONTENT_DEFAULT in
fetch-content.sh to that base URL.

Use a domain that is not tied to anything else you run. The hostname is
the only part of this that is public.
EOF
