# How to set this up

## 1. This repo alone

```sh
git clone https://github.com/OpenStrike-CS/openstrike-clients
cd openstrike-clients
./setup
```

That is the whole thing. `setup` pulls the pinned sources, resolves the
game content, and builds the target for the machine you are on.

**Where the game content comes from.** Clone gives you the script; the
script gets the content. It looks in this order:

1. **Your own Counter-Strike installation**, if you have one. Nothing
   is downloaded and nothing leaves your machine. This is the fast path
   and the one we want you on.
2. **The project's own host.** Verified against the SHA-256 in
   `CONTENT.md` before a single byte is unpacked.

There is no third step. No other host is ever contacted.

If you want to point at your own mirror:

```sh
OPENSTRIKE_CONTENT_BASE=https://your-host/path ./setup
```

**Why the content is not in the repo.** Two reasons, and the first one
is not an opinion: GitHub rejects any file over 100 MB on push, and the
pack is 164 MB. It cannot go in. The second is that the assets are
Valve's, and a clone that is 500 MB of binaries is a clone nobody makes
to fix a button.

What matters for bringing the environment up is that the URL is ours
and the digest is pinned. Both are true, and `setup` is one command.

## 2. Together with the other repos

| you want to | clone |
|---|---|
| work on the site or the browser UI | `openstrike-web` on its own. It runs against a mock API and needs none of this |
| run a server | `openstrike-server`, plus the content from here |
| change the engine or the game code | this repo |

The web client's WebAssembly modules are built here and published as
release artifacts. `openstrike-web` consumes them by release tag, which
is also its cache key. You do not need to build them to work on the
site.

## 3. The whole stack, locally

```sh
./setup --target web          # builds the wasm client
cd ../openstrike-server && ./scripts/up.sh
```

The server brings up the game server and the API. Point
`openstrike-web` at the local API and you have the whole thing on one
machine.

## 4. On your own server

You need: a host, a domain, and somewhere to put the game content.

```sh
# content, served to your players
./scripts/content-pack.sh --from /path/to/your/cstrike
# upload the pack to your own storage, then
OPENSTRIKE_CONTENT_BASE=https://your-storage/...
```

Then deploy `openstrike-server` for the game servers and API, and
`openstrike-web` as a static site pointed at them. Each has its own
section 4.

Serve the content from storage you control. Do not point your players
at somebody else's host: it is not yours to depend on, and they did not
agree to carry your traffic.

## Prerequisites

| target | needs |
|---|---|
| all | `git`, `cmake`, `curl`, `zstd` |
| web | nothing extra. `setup` fetches the pinned toolchain |
| macOS | Xcode command line tools |
| Linux | a C/C++ toolchain, or Docker |
| Windows | Visual Studio build tools |

## When something fails

A SHA-256 mismatch stops the build and deletes the file. That is
correct behaviour, not a bug to work around. Either the pin is stale or
what you downloaded is not what it says it is. `CONTENT.md` explains
how to rebuild the pack from an installation if our host is gone.
