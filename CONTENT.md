# Game content

The bytes are not in this repository and never will be. This file is
the pointer and the recipe: what the content is, how to know you have
the right thing, and how to rebuild it from scratch if every copy you
have is gone.

Counter-Strike assets belong to Valve. A player who owns the game
already has them. That is why the first source is always the player's
own installation, not a download.

## Resolution order

1. **The player's own installation.** Detected on their machine. No
   download, no network, nothing redistributed.
2. **Storage the operator controls**, by configured URL, for players
   and servers that need it.
3. **Nothing else.** No third-party default, ever.

Every fetch verifies the SHA-256 below before anything is written. A
mismatch stops the build and prints both digests.

## Manifest

| object | bytes | SHA-256 |
|---|---|---|
| `cstrike-pack.tar.zst` | 164522575 | `247aa1ef854c2df8855e71fb7870b91ade30bce3bea831273c32747783906208` |
| `maps-pack.tar.zst` (45 maps) | 60463979 | `3c7c3f6b7f2a40566771af026a50a4783f808db582f72953950960c54d55e824` |
| browser pack (derived) | 296048352 | `751712ada66a0dad5fe65c8bc4110baae56c8dd508806690a634a53c053e9cb2` |

**Maps are a separate object, and both are required.** The asset pack
does not carry a single `.bsp`. A checkout that fetched only it gets a
client that starts and cannot load a level. They are split because the
assets almost never change and the map pool does.

Unpacked together: 293 MB, 1049 files, 45 maps, 25 wads, 179 models.
That is everything needed to play. Server plugins live in
`openstrike-server`, and the font cache and `video.cfg` kind of file
are generated on first run.

The browser pack is derived, not a source. It is the `cstrike` tree
repacked for the WebAssembly client's virtual filesystem. If it is
lost, rebuild it; do not hunt for a copy.

## Rebuilding from a player's installation

This is the step that makes the operator's storage replaceable. If the
bucket is gone, the project is not.

```sh
# from a Steam install of Counter-Strike 1.6
scripts/content-pack.sh --from "<steam>/steamapps/common/Half-Life/cstrike"
```

Publishing a rebuilt pack goes through `scripts/publish-content.sh`,
which uploads, reads the object back from the bucket and compares
digests before reporting success.

That read-back is not ceremony. The first upload of this pack went to
wrangler's local simulator instead of R2, the verify step read the same
local copy back, the digests matched, and the script said it had
published while the bucket stayed empty. The script now passes
`--remote` and aborts if wrangler reports a local write.

It copies the asset tree, drops anything the client does not need,
packs it, and prints the digest. A pack built this way will not match
the digest above byte for byte, because the source install differs by
version and by what the player has added. That is expected. Pin the new
digest and record it here in the same commit.

## Where the copies are

Serving copy: R2, on the project's own account, reachable over its
public URL. That URL is `CONTENT_DEFAULT` in `scripts/fetch-content.sh`.

The r2.dev hostname works and is what the default points at today. It
is rate limited and Cloudflare does not intend it for production, so a
custom domain replaces it before this carries real traffic. Use a
domain that is not tied to anything else the operator runs: the
hostname is the only public part of this.

Keep at least two more, on infrastructure with no shared failure.
Record where, not what is in them.

Two warnings worth more than they look.

**Do not put a copy on an account that is the recovery path for
something else.** Google scans Drive for copyrighted material, and a
164 MB archive of game assets is the shape of thing that gets flagged.
A takedown there costs the backup. A suspension costs the account, and
with it anything that account recovers.

**Do not put it on an employer's cloud account.** It ties the project
to a job, and the project outlives the job.

## What is never committed

`.bsp`, `.wad`, `.mdl`, `.spr`, `.pak`, and the packs. The identity
gate in the `.github` repository fails any commit carrying them, so
this is enforced rather than remembered.
