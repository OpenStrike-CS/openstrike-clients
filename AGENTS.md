# Working in this repo

## The loop

```sh
scripts/fetch.sh          # pinned sources into src/
scripts/verify-pins.sh    # every pin is in our own fork
scripts/build.sh web      # one target over the one patch set
```

## One patch set, four targets

`targets/*/build.sh` differ. The sources they build do not. Every
target applies the same `patches/` to the same `src/`.

This is the rule that matters most here, and it exists because of
something that already happened: the web client and the native client
drifted to different commits of cs16-client, eleven weeks apart, with
no reason recorded anywhere. Nobody noticed until the pins were
audited. A per-target fork of the tree is how that happens.

So a fix for one platform is a patch in `patches/`, conditional on the
platform inside the patch if it has to be. Not a second checkout.

## Pins

Full 40-character SHAs, always. A short SHA cannot be verified: the
GitHub API 404s on one against a fork and `git fetch origin <short>`
is refused. `scripts/verify-pins.sh` exists to make the claim
checkable, and it only works with full SHAs.

Bumping a pin is its own change, with the reason written down. "Update
to latest" is not a reason.

## Game content

Never committed. Never. `scripts/fetch-content.sh` resolves it: the
player's own installation first, our own host second, nothing third.
`CONTENT.md` has the manifest and how to rebuild the pack from any
Counter-Strike installation, which is what keeps our host from being a
single point of failure.

The digest is verified before anything is unpacked. A mismatch deletes
the file and stops. Do not add a flag to skip that.

## Rules

- English everywhere.
- Nothing from `src/` or `out/` is committed. They are gitignored;
  that is the first defence, not the only one.
- A target that is not implemented exits 1 and says so. It does not
  print "ok" and produce nothing: the release workflow would then
  publish an empty artifact and report success.
