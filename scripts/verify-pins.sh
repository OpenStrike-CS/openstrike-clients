#!/usr/bin/env bash
#
# Every pin is in our own fork, and we can prove it.
#
# This is the check that makes "we forked everything" a fact rather
# than a claim. A fork that exists but does not carry the commit we
# build from is worth nothing the day upstream disappears.
set -uo pipefail
cd "$(dirname "$0")/.."

ORG="${OPENSTRIKE_ORG_API:-OpenStrike-CS}"
fail=0

command -v gh >/dev/null || { echo "gh is required" >&2; exit 1; }

printf '%-16s %-42s %s\n' "fork" "commit" "state"
printf -- '-%.0s' {1..74}; echo

while IFS='|' read -r name repo commit _upstream; do
  [ -z "$name" ] && continue
  case "$name" in \#*) continue ;; esac
  if [ "${#commit}" -ne 40 ]; then
    printf '%-16s %-42s %s\n' "$repo" "$commit" "NOT A FULL SHA"
    fail=1
    continue
  fi
  if gh api "repos/$ORG/$repo/commits/$commit" --jq '.sha' >/dev/null 2>&1; then
    printf '%-16s %-42s %s\n' "$repo" "$commit" "ok"
  else
    printf '%-16s %-42s %s\n' "$repo" "$commit" "MISSING FROM OUR FORK"
    fail=1
  fi
done < <(sed -n '/^PINS=\$(cat <<.EOF./,/^EOF$/p' scripts/fetch.sh | grep '|')

echo
[ "$fail" -eq 0 ] && echo "every pin is in our own fork" || echo "pins and forks disagree"
exit "$fail"
