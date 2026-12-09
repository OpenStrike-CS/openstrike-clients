# Client console reference

A map of the OpenStrike client's console: its scripting system, its commands
and cvars, the boot-time config order, and the places where untrusted data
meets the engine. Claims carry evidence tags, and every page ends with the
commands that re-check them, so you can reproduce what it states.

It documents the native client (Xash3D FWGS + CS16Client) behaviour; it does
not patch binaries.

## Pages

| Page | What it answers |
|---|---|
| [console-architecture.md](console-architecture.md) | How a keystroke, a `+command`, or an `exec` file becomes an engine action. The verified config exec chain, bind/alias mechanics, the `config.cfg` ordering trap, and the scripting surfaces with quoted pack files. |
| [commands-reference.md](commands-reference.md) | Curated command reference by category, with risk flags. Secret and dev-only commands called out. Verified examples for everything this repo has exercised. |
| [security-surface.md](security-surface.md) | Trust boundaries, seven injection points (downloads, config-as-code, identity, demo/map parsing, log injection, rcon, upload), and an honestly bounded bypass section. |
| [debugging.md](debugging.md) | `developer 1`, log capture, macOS `.ips` crash reports, lldb attach, and a controlled loader crash with its captured backtrace. |
| [generated/commands-full.md](generated/commands-full.md) | All 375 commands, alphabetized, with a category column. Generated. |
| [generated/cvars-full.md](generated/cvars-full.md) | All 813 cvars, alphabetized, with value, category, and description. Generated. |

## Evidence levels

Every non-obvious statement carries one tag. The tag is a contract about how
the claim can be trusted.

| Tag | Means | What must accompany it |
|---|---|---|
| `[VERIFIED]` | Reproduced on this machine, in this repo | The log line, file path, command, or `.ips` field that proves it |
| `[PACK]` | Read from a shipped asset or binary | The file name and quoted content |
| `[INFERRED]` | Reasoned from engine family behavior or partial data | An explicit note on what test would settle it |
| `[TODO]` | Open question | The next probe that would answer it |

A `[VERIFIED]` claim names its evidence in the same paragraph. When the
evidence is a transient file (`mac/client/tmp/*.log`), the paragraph also
names the recipe that recreates it. Tags only move up with new evidence;
`docs/adversarial-review.md` M3 shows what happens when an inferred claim gets
published as verified.

## Agent-harness contract

A specialist agent consumes this wiki in four ways.

1. **Read order.** `README.md` first, then the page for the task. A scripting
   task reads `console-architecture.md`; a "why is this crashing" task reads
   `debugging.md`; anything touching downloads, identity, or rcon reads
   `security-surface.md` before acting.
2. **Cite, do not paraphrase into authority.** When the agent answers a user,
   keep the tag. A statement without a tag is a bug in the wiki and should be
   fixed with an edit, not repeated.
3. **Run the recipes.** Each page's `## Verification recipes` block is a
   runnable check, not decoration. Those blocks are the seeds of harness
   skills: a skill is a recipe plus the judgment about when to run it and what
   failure means.
4. **Extend by adding evidence.** New finding: add a dated learning in
   `docs/learnings/`, then update the page and its tag. New mechanism: add a
   page, register it in the table above, end it with recipes. Do not hand-edit
   `docs/wiki/generated/`: rerun `scripts/gen-console-dump.sh`.

```mermaid
flowchart LR
  A[task arrives] --> B{which page?}
  B -->|scripting, binds, exec| C[console-architecture]
  B -->|"what does X do"| D[commands-reference]
  B -->|untrusted input, identity| E[security-surface]
  B -->|crash, logging| F[debugging]
  C --> G[run page recipes]
  D --> G
  E --> G
  F --> G
  G --> H{green?}
  H -->|yes| I[act, keep tag]
  H -->|no| J[new learning + page fix]
  J --> A
```

## Regenerable artifacts

`scripts/gen-console-dump.sh` boots the client with `+cmdlist +cvarlist +quit`,
strips ANSI and timestamps, classifies each name with a keyword table, and
writes both tables alphabetically. It is deterministic for a fixed engine pin:
the header carries sha256 hashes of `xash3d` and `libxash.dylib`, never a date.
The one per-boot random value (`net_qport`) is normalized so reruns match.

Current pin, from the committed tables:

```
xash3d         ae26f23e47adb34e3772752c62e47301fbd6ca580567266fcf130d824f942cd7
libxash.dylib  6d818edf66d87a6da18fb86526f7bf6bad35011464d23bce100d58b3ce54d49b
```

[VERIFIED] counts in the committed output: 375 commands, 813 cvars, matching
the engine's own `375 commands` / `813 cvars` summary lines in
`mac/client/tmp/gen-console-dump.clean.log`. Two consecutive runs hashed
identical (`docs/learnings/008-console-wiki.md`).

Category labels come from a regex table in the generator. They are a reading
aid, not engine metadata: `misc` means "no rule matched", not "unimportant".

## The verification-recipe pattern

A recipe has four parts:

- a command that runs from the repo root,
- the expected output or exit condition,
- the claim it re-verifies (page + section),
- what a failure means.

Example shape:

```bash
./scripts/gen-console-dump.sh
grep -c '^| ' docs/wiki/generated/cvars-full.md   # header rows + 813 entries
```

Recipes that boot the GUI client take a few seconds and must run on the
operator's desktop session, not in CI. Recipes that only read files are cheap
and belong in the future harness's smoke suite.

## Verification recipes

Re-check this page from the repo root.

```bash
# 1. The index lists every page that exists.
for f in README console-architecture commands-reference security-surface debugging; do
  test -f "docs/wiki/$f.md" || echo "MISSING $f.md"
done
grep -c '^| \[' docs/wiki/README.md      # >= 4 page links

# 2. Generated tables are present and carry the pinned counts.
grep -n '^Entries:' docs/wiki/generated/*.md
# expect: 375 commands, 813 cvars

# 3. Regeneration is byte-identical (slow: boots the client twice).
./scripts/gen-console-dump.sh >/dev/null 2>&1
a=$(shasum -a 256 docs/wiki/generated/*.md)
./scripts/gen-console-dump.sh >/dev/null 2>&1
b=$(shasum -a 256 docs/wiki/generated/*.md)
[ "$a" = "$b" ] && echo generator-deterministic || echo GENERATOR-DRIFT

# 4. Every curated page ends with a recipes section.
for f in README console-architecture commands-reference security-surface debugging; do
  awk '/^## /{last=$0} END{print last}' "docs/wiki/$f.md" \
    | grep -q '^## Verification recipes' || echo "NO RECIPES: $f.md"
done

# 5. Tags are actually used (no untagged-only pages).
grep -c '\[VERIFIED\]' docs/wiki/*.md | grep -v ':0'
```
