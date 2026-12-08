#!/usr/bin/env bash
# The linux target. Not written yet.
#
# Everything it needs is in place: scripts/fetch.sh brings the pinned
# sources, scripts/build.sh applies the patch set and calls this. What
# is missing is this file's contents.
#
# Writing a stub that prints "ok" would be worse than this message,
# because then the release workflow would publish nothing and say it
# succeeded.
set -uo pipefail
echo "the linux target is not implemented yet" >&2
echo "see targets/linux/NOTES.md" >&2
exit 1
