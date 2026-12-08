#!/usr/bin/env bash
# Point an agent harness at this repo's conventions.
set -uo pipefail
cd "$(dirname "$0")/.."
for dest in ".claude/CLAUDE.md" ".opencode/AGENTS.md"; do
  mkdir -p "$(dirname "$dest")"
  printf '# openstrike-clients\n\nSee [AGENTS.md](../AGENTS.md) and [CONTENT.md](../CONTENT.md).\n\nOne patch set, four targets. Pins are full SHAs. Game content is\nnever committed.\n' > "$dest"
  echo "  wrote $dest"
done
