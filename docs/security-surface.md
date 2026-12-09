# Security surface

Where untrusted data enters this client, what it can reach, and what the
server still controls. This page maps attack surface. It does not ship
exploits, and the bypass section states plainly which walls a client cvar
cannot cross.

```mermaid
flowchart TB
  subgraph LOCAL["Local machine (trusted by the user)"]
    CFG["cstrike/*.cfg, valve.rc<br/>console scripts"]
    ENG["Engine console + command buffer"]
    DISK["cstrike_downloads/, cstrike/logs/<br/>demos, screenshots"]
  end
  subgraph REMOTE["Remote peers"]
    SRV["Game server (untrusted, authoritative)"]
    FASTDL["HTTP fastdl (untrusted bytes)"]
    PLAYERS["Player names, chat, voice"]
    RCON["rcon endpoint (password auth)"]
  end
  CFG -->|"exec = console code"| ENG
  ENG -->|"download request"| FASTDL
  FASTDL -->|"arbitrary bytes"| DISK
  SRV -->|"svc_stufftext, userinfo fields"| ENG
  PLAYERS -->|"text, voice packets"| DISK
  ENG -->|"userinfo, cmd, rcon"| SRV
  SRV -->|"ban list, identity checks"| SRV
  ENG -->|"upload (policy gated)"| SRV
  ENG -->|"rcon_password cleartext"| RCON
```

| Boundary | Trust | Evidence |
|---|---|---|
| Local config files | Trusted, but they are executable code | [VERIFIED] `exec` runs each line as a console command; bind probe wrote config |
| Engine console | User-controlled | [VERIFIED] every probe in this repo |
| Game server | Untrusted input, authoritative verdicts | [INFERRED] protocol design; consistent with learnings/003 |
| FastDL HTTP | Untrusted bytes landing on disk | [VERIFIED] `cstrike_downloads/` is in the search path and `tempdecal.wad` downloads on join |
| Other players | Untrusted text and voice | [VERIFIED] chat and voice appear in logs |
| rcon | Password-gated, cleartext transport | [PACK] `rcon_password` cvar; transport is [INFERRED] from GoldSrc protocol family |

Short data flow for each injection point:

| # | Point | Data flow |
|---|---|---|
| 1 | Server-driven downloads | server file notice -> client request -> FastDL bytes -> `cstrike_downloads/` -> loader |
| 2 | Config-as-code | config file text -> `exec` -> command buffer -> engine action -> archived state |
| 3 | Identity forging | `name`/`setinfo` -> userinfo packet -> server -> `verifyhex`/plugin check -> ban list |
| 4 | Demo and map parsing | untrusted `.bsp`/`.dem` -> C loader -> process memory |
| 5 | Log injection | player name/chat -> console print -> `cstrike/logs/` |
| 6 | rcon | client `rcon` command -> plaintext UDP -> server console |
| 7 | upload | client file bytes -> server writable space, gated by `*_allowupload` |

## 1. Server-driven downloads

The client writes bytes the server points at into its own game directory. The
engine adds `cstrike_downloads/` to the filesystem search path at boot
[VERIFIED] `FS_AddGameHierarchy( cstrike )` followed by
`Adding directory: cstrike_downloads/` in
`mac/client/tmp/gen-console-dump.clean.log`. The gates are cvars:
`cl_allowdownload` (client), `sv_allowdownload` (server),
`cl_download_ingame`, and the `http_*` command family [PACK] all present in
`generated/cvars-full.md` and `generated/commands-full.md`.

```mermaid
sequenceDiagram
  participant S as Server
  participant C as Client engine
  participant H as FastDL HTTP
  participant D as cstrike_downloads/
  S->>C: resource list / missing file notice
  C->>S: request file (if cl_allowdownload 1)
  S-->>C: redirect or inline data
  C->>H: GET /path?version
  H-->>C: bytes
  C->>D: write file
  C->>C: add to search path, use on next map load
```

The `tempdecal.wad` loop is verified evidence of this path in production: the
client asks the server for the file on join [VERIFIED] `Requesting
tempdecal.wad from server` in `mac/client/tmp/snap.log`, and
`mac/client/INSTALLED.md` records that the request repeats until a local copy
exists [VERIFIED as a documented observation; the capture shows one request].
The browser client implements the same path through its FastDL socket
[INFERRED, cross-checked against
`docs/learnings/001-web-client-reverse-engineering.md`].

Why it matters: the downloaded file is parsed later by C-era loaders (WAD,
BSP, MDL, SPR) and lands in a directory the engine trusts. A server that can
choose those bytes controls an input to the loader, not just a texture.

Mitigation in this repo:

- Set `cl_allowdownload 0` when joining servers you do not trust. That blocks
  the client from fetching files.
- Treat `cstrike_downloads/` as untrusted. Do not `exec` anything from it.
- For any aggressive download test, use a local server. The repo does not run
  public-server experiments (AGENTS.md hard rule).

## 2. Config-as-code

Every `.cfg`, `.rc`, and `userconfig.d/*.cfg` is a console script. `exec` runs
the file line by line in the command buffer [VERIFIED] boot order and the
`exec` description. So a config file is code, with the same reach as the
console: binds, aliases, cvars, and any command.

The persistence angle is the dangerous one. Archived cvars and binds are
rewritten into `config.cfg` at shutdown [VERIFIED] the `F9` bind probe landed
in `config.cfg` and survived relaunch. A hostile config only has to run once
to leave state behind. The `w = quit` incident shows the mechanism in a benign
form: one debug bind, archived, then applied every boot
(`mac/client/INSTALLED.md`, "Execution order").

Surfaces:

| Surface | Runs when | Evidence |
|---|---|---|
| `cstrike/vfs.cfg` | before everything | [VERIFIED] log line 5 |
| `game_init.cfg` | game DLL init | [VERIFIED] log line |
| `video.cfg`, `opengl.cfg` | renderer init | [VERIFIED] log lines |
| `valve/valve.rc` | mod base config, execs language, joystick, controller, autoexec, stuffcmds | [PACK] full file quoted in console-architecture.md |
| `cstrike/autoexec.cfg` | from `valve.rc`, before `config.cfg` | [VERIFIED] ordering probe |
| `cstrike/config.cfg` | after autoexec, starts with `unbindall` | [VERIFIED] boot log and file head |
| `cstrike/userconfig.cfg`, `userconfig.d/*.cfg` | after config | [VERIFIED] log lines; files absent here, missing exec is silent |
| `cstrike/commandmenu.txt` | menu load | [PACK] grammar in its header |
| `cstrike/autobuy.txt`, `rebuy.txt` | on `autobuy`/`rebuy` | [PACK] headers describe semantics; they are lists, not scripts |

Mitigation: review config files like code, keep them in version control, never
`exec` a file that came from a server or an archive you did not inspect. The
`userconfig.d/` pattern is the clean way to add local presets without editing
the machine-generated `config.cfg`.

## 3. Identity forging and the ban surface

The client declares its identity. `name` and `setinfo` populate the userinfo
string the server receives. [VERIFIED] `+setinfo name wiki_probe` followed by
`+cvarlist name` printed `name "wiki_probe"`. `setinfo`/`userinfo` are aliases
per the dump [PACK].

`verifyhex` is the format check on an ID source. [VERIFIED] three-argument
probe printed `Bad`, `Bad`, `Good` for `test`, `123456`, `STEAM_0:1:1`. The
engine description is "check if id source seems to be fake" [PACK]. It is a
client-side check. Whether a server calls it, and whether it trusts the result,
is server policy [INFERRED].

```mermaid
flowchart LR
  U["name / setinfo / cl_*"] -->|userinfo packet| S["Server"]
  S --> V{"server-side verifyhex<br/>or plugin check"}
  V -->|pass| A["accept identity"]
  V -->|fail| B["kick / log / ignore"]
  S --> L["admin commands:<br/>status, banid, writeid, writeip"]
  L --> F["banned.cfg / listip.cfg"]
```

Ban surface: `writeid` writes `banned.cfg`, `writeip` writes `listip.cfg`,
`banid`/`addip`/`removeid`/`removeip` maintain the lists, `listid`/`listip`
print them, and `status` exposes player IDs [PACK] dump descriptions. These
are server commands. On a remote server they need rcon or admin rights.

No-Steam consequences are documented in learnings/003: no VAC, weaker identity
binding, bans by IP and by name/ID, detection that depends on plugins and
humans. That is the honest picture, and it is a reason not to rely on identity
as a security control.

Mitigation: treat a client-declared handle as advisory. Enable server-side
checks where the server software allows it, and never make a handle the only
ban key.

## 4. Demo and map parsing

`map`, `changelevel`, and `playdemo` hand attacker-chosen files to loaders
written in C. The loaders are a memory-safety surface. This session confirmed
it for maps.

- Truncated BSP: rejected before parsing. [VERIFIED] `+map` on a 5 KB
  truncation of `de_inferno.bsp` printed `Error: map crashlab is invalid or
  not supported`. The engine contains `Mod_TestBmodelLumps` and the strings
  `map %s lump past end of file` / `can't read %s lump of map %s` [PACK],
  which is the hardening that catches this case.
- Corrupted model lump: SIGBUS inside the loader. [VERIFIED] patching the
  first `dmodel` headnode to `0x7ffffff` and loading the map produced an
  `.ips` with `CountClipNodes16_r`, `Mod_LoadBmodelLumps`, `Mod_LoadModel`,
  and `Mod_LoadWorld` in the faulting thread. Full recipe and excerpt in
  `debugging.md`.

Demo parsing is still theory: no fuzzed `.dem` was run. `[INFERRED]` the demo
reader is the same C family and deserves the same suspicion. The
controlled-crash method transfers: truncate or patch a demo in `tmp/`, run
`playdemo`, capture the report.

Mitigation: only load maps and demos you produced or fetched from a source you
trust, and load suspicious ones in a throwaway gamedir under `tmp/`. Do not
put untrusted `.bsp` or `.dem` in `cstrike/` where the normal game will pick
them up.

## 5. Log injection

Player names, chat, and radio lines are printed into the console and into
`cstrike/logs/` when `log on` [VERIFIED] chat and the log directory both
appear in the captures; `log on` created `cstrike/logs/L1206000.log`. The
engine does not escape player-controlled text before printing. Whether a
crafted name can inject terminal control sequences or a fake log line is
`[INFERRED]`; the realistic impact is forged log entries or a messy terminal,
not code execution.

Mitigation: parse logs with a strict pattern. Do not render raw log text into a
terminal or HTML without stripping control characters.

## 6. rcon

`rcon` sends a command to the server console. Its own description says
`rcon_password` and `rcon_address` are required [PACK]. The password is a cvar,
so it lives in memory and can be archived into `config.cfg`. Transport in the
GoldSrc family is plaintext UDP [INFERRED]. A leaked config leaks the password
in the clear.

Mitigation: never store a real rcon password on a machine that might share or
commit its config, rotate after any exposure, and restrict rcon to a trusted
network. On any server this repo runs, treat rcon as off by default.

## 7. upload

`upload` pushes a file from the client to the server. `cl_allowupload` and
`sv_allowupload` gate it, both defaulting to 1 here [PACK] dump. The command's
real behavior has not been exercised: `[TODO]` run it against `cs_server/`
locally, capture the result, and document the wire behavior.

Policy for this repo: leave upload disabled on any server we run. A server that
accepts client uploads accepts arbitrary bytes into its own writable space.

## Bypasses, honestly bounded

Client-side unlocks exist and are small. `ui_allowconsole` unlocks the console
in UI paths that hide it, and `developer` turns on verbose engine output [PACK]
dump descriptions. Both change what the local client shows. Neither changes
what the server sends or accepts.

The line that client cvars cannot cross:

| Mechanic | Authority | Why a client cvar cannot bypass it |
|---|---|---|
| Visibility (PVS) | Server | The server does not send entity updates for entities outside your PVS. Data for players behind walls never reaches the client. |
| Hit registration | Server | The server evaluates traces with `sv_clienttrace`. An aimbot still needs the server to accept the shot. |
| Movement | Server | `sv_maxspeed`, `sv_accelerate`, `sv_airaccelerate` are server values. A faster client gets corrected or kicked. |
| `sv_cheats` | Server | The cvar exists client-side because the binary is shared, but on a remote server its value is the server's. |

Sources: `docs/learnings/003-client-cvars.md`, server-authority section
[VERIFIED there against the same client build]. This wiki contains no aimbot,
wallhack, packet manipulation, or client-DLL patch, by design. The wall is
documented from the server side so a future agent can tell a real finding from
a wish.

One adjacent operational issue belongs here because it blocked the client
once: a `.app` bundle stored under `~/Desktop` cannot read its own dylibs,
because macOS TCC blocks Desktop access for LaunchServices apps. The engine
dies with `file system sandbox blocked open()` on `libxash.dylib`. The fix is
the flat layout launched from a terminal, which inherits the terminal's
Desktop access [VERIFIED] `mac/client/INSTALLED.md`. No permission grant is
needed.

## Verification recipes

```bash
# 1. Download gates and search paths exist.
grep -E '^\| (cl_allowdownload|cl_allowupload|cl_download_ingame|sv_allowdownload|sv_allowupload|rcon_password|sv_cheats) ' \
  docs/wiki/generated/cvars-full.md

# 2. The download directory is in the boot search path.
./scripts/gen-console-dump.sh >/dev/null 2>&1
grep -E 'Adding directory: (cstrike_downloads|cstrike)/' \
  mac/client/tmp/gen-console-dump.clean.log

# 3. tempdecal download evidence.
grep -a 'Requesting tempdecal.wad' mac/client/tmp/snap.log \
  || echo 'no live capture; see INSTALLED.md known warnings'

# 4. Identity probes (writes only to the throwaway lab if you use it).
cd mac/client
./xash3d -game cstrike -console -nowriteconfig \
  +setinfo name wiki_probe +cvarlist name \
  +verifyhex test +verifyhex 123456 "+verifyhex STEAM_0:1:1" \
  +quit 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'name |(Bad|Good)$'
cd -

# 5. Map loader crash is reproducible; recipe lives in debugging.md.
grep -n 'Mod_LoadBmodelLumps\|Mod_LoadWorld' docs/wiki/debugging.md

# 6. Cheat-related words appear only in the prose that bans them.
grep -rinE 'aimbot|wallhack|triggerbot' docs/wiki/*.md
# expected: security-surface.md sentences saying the wiki contains none,
# no command lines or recipes.
```
