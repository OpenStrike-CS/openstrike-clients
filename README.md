# openstrike-clients

The Counter-Strike 1.6 clients: native on macOS, Linux and Windows,
and WebAssembly for the browser.

```sh
git clone https://github.com/OpenStrike-CS/openstrike-clients
cd openstrike-clients
./setup
```

One command from a clean clone. It fetches the pinned sources,
resolves the game content and builds for your platform.

## What is here

```
PINS.md       every upstream, pinned to a full SHA in our own fork
CONTENT.md    the game content manifest, and how to rebuild it
patches/      the one patch set, applied to every target
targets/      one build driver per platform
scripts/      fetch, build, content, pin verification
```

No sources, no build output, no game content. All three are fetched.

## Documentation

`docs/` is the client console reference: how text becomes action, the
commands and cvars, the boot-time config order, and where untrusted data
meets the engine.

```
docs/console-architecture.md   how the console and config boot order work
docs/commands-reference.md     commands and cvars, grouped, risky ones flagged
docs/security-surface.md       where untrusted data enters, and the mitigations
docs/debugging.md              capturing logs and stack traces on macOS
docs/generated/                full command and cvar inventories (never hand-edited)
```

## We own our inputs

Every upstream is forked into this organization and pinned to a full
commit SHA there. Upstream stays as a second git remote, so pulling
from it is a deliberate act and never a build-time dependency.

```sh
scripts/verify-pins.sh
```

That checks every pin is actually present in our fork. A fork that
exists but does not carry the commit we build from is worth nothing
on the day upstream disappears, and "we forked it" should be a fact
rather than a claim.

Two of these upstreams were renamed while this project depended on
them. That is the whole argument.

## Target status

| target | state |
|---|---|
| web | builds |
| macos | not written. `targets/macos/NOTES.md` has what it needs to do |
| linux | not written. `targets/linux/NOTES.md` |
| windows | not written, and nothing to port from. `targets/windows/NOTES.md` |

The three unwritten drivers exit 1 and say so rather than printing
success and producing nothing.

## Licence

GPL-3.0-or-later for this repository. See `LICENSE`.

The upstreams carry their own, and one of them constrains everyone
downstream: cs16-client links against Valve's Half-Life 1 SDK, whose
licence permits distribution **only for free**. That is inherited, not
chosen. Nothing built from this tree may be sold.

Game content belongs to Valve, is not in this repository, and is not
redistributed by it.
