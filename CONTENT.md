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

| item | bytes | SHA-256 |
|---|---|---|
| `cstrike` pack | 164522575 | `247aa1ef854c2df8855e71fb7870b91ade30bce3bea831273c32747783906208` |
| browser pack | 296048352 | `751712ada66a0dad5fe65c8bc4110baae56c8dd508806690a634a53c053e9cb2` |
| maps | 465 `.bsp` | per file, see `maps.sha256` |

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

It copies the asset tree, drops anything the client does not need,
packs it, and prints the digest. A pack built this way will not match
the digest above byte for byte, because the source install differs by
version and by what the player has added. That is expected. Pin the new
digest and record it here in the same commit.

## Where the copies are

Keep at least two, on infrastructure with no shared failure. Record
where, not what is in them.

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
