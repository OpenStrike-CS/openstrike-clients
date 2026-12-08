# Pinned sources

Every pin points at our own fork, never at the original. Upstream is a
remote we pull from on purpose, on a schedule we choose. The original
cannot force-push over a commit we build from, and a rename cannot
break a URL we depend on.

Both of those have already happened to projects in this list:

- `dreamstalker/rehlds` now resolves to `rehlds/ReHLDS`
- `Velaron/cs16-client` now resolves to `FWGS/cs16-client`

GitHub redirects covered us both times. A redirect is a courtesy, not a
guarantee: it breaks the moment the old owner creates a new repository
under the freed name.

## Current pins

Commits are full 40-character SHAs, not short ones. A short SHA
cannot be verified: GitHub's API returns 404 for one against a fork,
and `git fetch origin <short>` is refused outright. Pins that cannot
be checked by a script are pins nobody checks.

| component | fork | commit | upstream |
|---|---|---|---|
| Engine, web | `OpenStrike-CS/xash3d-fwgs` | `1414fc281b6dc986378ea7ae35086c62d782a865` | `FWGS/xash3d-fwgs` |
| Engine, native | `OpenStrike-CS/xash3d-fwgs` | `12203a90b8e913bc354cb4785c4c87af8f4b5f8f` | `FWGS/xash3d-fwgs` |
| Client, all targets | `OpenStrike-CS/cs16-client` | `1f261dc26bcb87d2bd7b5a952fe717b9b918621c` | `FWGS/cs16-client` |
| └ `3rdparty/mainui_cpp` | submodule | `6d1691e` | |
| Server engine | `OpenStrike-CS/ReHLDS` | see `server/` | `rehlds/ReHLDS` |
| Server game | `OpenStrike-CS/ReGameDLL_CS` | see `server/` | `rehlds/ReGameDLL_CS` |
| Toolchain | `OpenStrike-CS/emsdk` | `a533d4afb7acd6989c49416ebae43c06bb10c87e` | `emscripten-core/emsdk` |
| SDL | `OpenStrike-CS/SDL` | `7a44b1ab002cee6efa56d3b4c0e146b7fbaed80b` | `libsdl-org/SDL` |

## Why the client pin is one row and not two

It used to be two. The web client sat at `e30e27c` from 19 September
and the native client at `1f261dc26bcb87d2bd7b5a952fe717b9b918621c` from 5 December, eleven weeks apart,
with nothing written down to say why.

That is not a configuration, it is a thing nobody noticed. Two targets
of the same product were running different code, which is exactly how a
bug that reproduces on one platform and not the other gets blamed on
the platform.

The web pin now matches. The 35 commits it picked up are HUD and
platform work: the scoreboard showing when the HUD is hidden or no
`ScoreInfo` arrived, money and timer hidden in every spectator mode,
chat getting its own console line, money clamped above 99999, menu text
clipping. None of them touch studio lighting, so none of them bear on
the dark models investigation.

If the two ever need to differ again, the reason goes in this table on
the same commit that splits them.

## Keeping the forks honest

A fork that stops syncing stops receiving security fixes, and says
nothing about it. `upstream-drift.sh` in the `.github` repo runs weekly
and opens an issue when a fork has been behind for more than 30 days.

Falling behind on purpose is fine. Falling behind without knowing is
not. If a pin is deliberately held back, write the reason here.

## Local patches

In `patches/`, applied on top of the pinned commit. They exist because
upstream has no Emscripten target, not because we disagree with
upstream. Anything worth upstreaming should go upstream instead of
living here.

| patch | applies to | what it does |
|---|---|---|
| `client/0001-emscripten-posix-headers.patch` | `common/interface.cpp` | include `dlfcn.h` and `unistd.h` under `__EMSCRIPTEN__` |
| `client/0002-mainui-emscripten-platform.patch` | `3rdparty/mainui_cpp` | define `XASH_EMSCRIPTEN` and `PLATFORM_EMSCRIPTEN` |

Both were found living as uncommitted edits in a scratch build tree,
where a `git stash` or a clean checkout would have destroyed them and
nobody would have known what the build was missing. That is the reason
this directory exists.
