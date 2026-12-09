# Console architecture

How text becomes action in this client: where commands come from, how the
engine queues them, the exact order its config files execute at boot, how binds
and aliases persist, and what the shipped scripting files can do.

Engine: Xash3D FWGS 0.21 build 4267 (apple-arm64), CS16Client 4054,
ReGameDLL 5.30.0.1-dev. All log excerpts below reproduce with
`./scripts/gen-console-dump.sh`, which keeps its capture in
`mac/client/tmp/gen-console-dump.clean.log`.

## Command buffer and dispatch

The engine has one text queue, the command buffer (`Cbuf`). Everything that
can run a console command adds text to it: startup `+commands`, typed lines,
key binds, `exec` files, aliases, and the server's `stufftext` messages.
`Cbuf_Execute` pops one line per frame, splits it on `;`, and for each token
asks the cvar table first, then the command table.

```mermaid
flowchart TD
  A["startup +command args"] -->|stuffcmds in valve.rc| C
  B["console typing"] -->|Cbuf_AddText| C
  K["bind key press"] -->|bound string| C
  X["exec file lines"] -->|Cbuf_InsertText| C
  S["server svc_stufftext"] -->|cl_filterstuffcmd=1 filter| C
  C["Cbuf: queued text"] --> E["Cbuf_Execute, once per frame"]
  E --> D{"token in cvar table?"}
  D -->|yes| V["Cvar_Set / archive flag"]
  D -->|no| F{"token in command table?"}
  F -->|yes| G["command callback"]
  F -->|no| H["Unknown command warning"]
```

| Source | Evidence |
|---|---|
| Startup `+cmdline` via `stuffcmds` | [VERIFIED] the generator boots with `+cmdlist +cvarlist +quit` and both lists print before shutdown (`mac/client/tmp/gen-console-dump.clean.log`). `stuffcmds` is documented in the dump as "execute commandline parameters (must be present in .rc script)". |
| Typed console line | [VERIFIED] every probe in `mac/client/tmp/spotcheck.log` ran this way; `toggleconsole` opens the console, `ui_allowconsole` unlocks it where UI hides it. |
| Key bind | [VERIFIED] `bind "F9" "echo wiki_bind_probe"` then `bindlist` on relaunch prints `F9 "echo wiki_bind_probe"` (`mac/client/tmp/bind2.log` equivalent recipe below). |
| `exec` file | [VERIFIED] boot log execs 15 files in a fixed order; a missing file logs `execing X` and continues with no error (`mac/client/tmp/missing.log`). |
| Server `stufftext` | [INFERRED] from engine family behavior and the dump cvars `cl_filterstuffcmd` ("filter commands coming from server", value 1) and `cl_trace_stufftext` ("enable stufftext tracing"). Not exercised against a hostile server; the filter path is the thing to test next. |

The `wait` command yields one frame inside a script. Multi-command binds use
`;` instead, which the buffer splits immediately. Both appear in the shipped
files:

```cfg
// cstrike/autoexec.cfg, shipped in this repo [PACK]
bind "1"        "slot1; menuselect 1"
```

`menuselect` after `slot1` is what answers server-side numeric menus (the
join/register prompt). Outside a menu it does nothing. [VERIFIED] this bind set
is what made team selection and chat work on the live server,
`mac/client/INSTALLED.md` input section.

## The verified exec chain

Boot order, every hop observed in one of two real captures. The order is
fixed: filesystem init, game DLL, renderer, then the mod's `valve.rc`, then the
user's files.

```mermaid
sequenceDiagram
  autonumber
  participant FS as Engine FS
  participant DLL as cs_arm64.dylib
  participant REF as libref_gl.dylib
  participant RC as valve/valve.rc
  participant HOME as cstrike/ user files
  participant UI as client/menu dylib

  FS->>FS: exec cstrike/vfs.cfg
  Note right of FS: [22:54:00] execing cstrike/vfs.cfg
  FS->>FS: FS_AddGameHierarchy(valve), then cstrike
  Note right of FS: [22:54:00] FS_AddGameHierarchy( cstrike )
  FS->>DLL: load game DLL
  Note right of DLL: [22:54:00] Dll loaded for game "Counter-Strike"
  DLL->>DLL: exec game_init.cfg
  Note right of DLL: [22:54:00] execing game_init.cfg
  FS->>REF: load renderer
  Note right of REF: [22:54:00] Loading renderer: gl -> libref_gl.dylib
  REF->>REF: exec video.cfg
  Note right of REF: [22:54:00] execing video.cfg
  REF->>REF: exec opengl.cfg
  Note right of REF: [22:54:00] execing opengl.cfg
  FS->>RC: exec valve.rc
  Note right of RC: [22:54:00] execing valve.rc
  RC->>RC: exec language.cfg
  Note right of RC: [22:54:00] execing language.cfg
  RC->>RC: exec joystick.cfg
  Note right of RC: [22:54:00] execing joystick.cfg
  RC->>RC: exec controller.cfg
  Note right of RC: [22:54:00] execing controller.cfg
  RC->>HOME: exec autoexec.cfg
  Note right of HOME: [22:54:00] execing autoexec.cfg
  RC->>HOME: stuffcmds (+commands)
  Note right of HOME: silent, no log line
  HOME->>HOME: exec config.cfg
  Note right of HOME: [22:54:00] execing config.cfg
  HOME->>HOME: exec userconfig.cfg
  Note right of HOME: [22:54:00] execing userconfig.cfg
  HOME->>HOME: exec userconfig.d/*.cfg
  Note right of HOME: [22:54:00] execing userconfig.d/touch_defalias.cfg
  HOME->>HOME: exec userconfig.d/userconfig.cfg
  Note right of HOME: [22:54:00] execing userconfig.d/userconfig.cfg
  UI->>UI: exec mainui.cfg (menu, full boot only)
  Note right of UI: [21:50:46] execing mainui.cfg
```

| Hop | File | Executed by | Evidence |
|---|---|---|---|
| 1 | `cstrike/vfs.cfg` | engine filesystem init | [VERIFIED] log line above; `libxash.dylib` contains the format string `exec %s/vfs.cfg` [PACK] |
| 2 | game hierarchy | engine | [VERIFIED] `FS_AddGameHierarchy( valve )` then `( cstrike )`, directories `./`, `valve/`, `cstrike_downloads/`, `cstrike/`, `cstrike/custom/` |
| 3 | `game_init.cfg` | game DLL `cs_arm64.dylib` | [VERIFIED] log line; the DLL contains `exec game_init.cfg` [PACK] |
| 4 | `video.cfg` | engine/renderer init | [VERIFIED] log line before renderer load |
| 5 | `opengl.cfg` | renderer `libref_gl.dylib` | [VERIFIED] log line right after `Loading renderer: gl`; the exec source is [INFERRED] (string not found in the dylib) |
| 6 | `valve.rc` | engine, mod base config | [VERIFIED] log line; content [PACK] below |
| 7 | `language.cfg` | `valve.rc` | [VERIFIED] log line; `valve.rc` line `exec language.cfg` [PACK] |
| 8 | `joystick.cfg` | `valve.rc` | [VERIFIED] log line; `valve.rc` line `exec joystick.cfg` [PACK] |
| 9 | `controller.cfg` | `valve.rc` | [VERIFIED] log line; `valve.rc` line `exec controller.cfg` [PACK] |
| 10 | `autoexec.cfg` | `valve.rc` | [VERIFIED] log line; `valve.rc` line `exec autoexec.cfg` [PACK] |
| 11 | `stuffcmds` | `valve.rc` | [PACK] `stuffcmds` is the last line of `valve.rc`. The command prints nothing. Its effect is [VERIFIED] because `+cmdlist` and `+cvarlist` ran from the launch line. |
| 12 | `config.cfg` | engine | [VERIFIED] log line; `libxash.dylib` contains `exec config.cfg` [PACK] |
| 13 | `userconfig.cfg` | engine | [VERIFIED] log line; `libxash.dylib` contains `exec userconfig.cfg` [PACK] |
| 14 | `userconfig.d/*.cfg` | engine command `userconfigd` | [VERIFIED] two log lines; dump description "execute all scripts from userconfig.d" [PACK] |
| 15 | `mainui.cfg` | menu/client dylib | [VERIFIED] `mac/client/xash-last.log` line 84, a full connect boot; `client_arm64.dylib` and `libmenu_tui.dylib` contain `exec mainui.cfg` [PACK] |

Two caveats that keep this honest:

- The `userconfig.d` files do not exist in this tree (`ls cstrike/userconfig*`
  is empty). `exec` on a missing file logs the attempt and does nothing:
  [VERIFIED] `+exec does_not_exist.cfg` printed `execing does_not_exist.cfg`
  with no warning. So those hops are attempts, not proof the scripts exist.
- `mainui.cfg` did not execute in the generator's `+quit` boot. It needs a
  menu init, which happens on a normal connect boot.

## valve.rc, verbatim

From `mac/client/valve/valve.rc` [PACK]:

```cfg
// load the base configuration
//exec default.cfg

s_refgain 0.4
s_refdelay 4
s_occfactor 0.25
s_verbwet 0.25
s_distance 60


// load the language configuration
exec language.cfg

// Setup custom controller
exec joystick.cfg
exec controller.cfg

// run a user script file if present
exec autoexec.cfg

//
// stuff command line statements
//
stuffcmds
```

Three facts follow directly. `default.cfg` is deliberately disabled. The
sound cvars at the top are GoldSrc names this engine does not register, so
each prints `Unknown command "s_refgain"` and the rest at boot [VERIFIED, same
log]. And `stuffcmds` runs after `autoexec.cfg`, before the engine gets to
`config.cfg`.

## Binds, aliases, and the config.cfg ordering trap

`bind` stores a string in the client's bindmap. `unbind`/`unbindall` remove
entries. `alias` stores a named string that `Cbuf_Execute` expands inline.
`bindlist` prints the current map. All of it is in the dump with descriptions
("binds a command to the specified key in bindmap", "create a script
function", "removes all commands from all keys").

### Archived cvars and config rewrite

The engine archives cvars and the bindmap into `cstrike/config.cfg` when it
shuts down. [VERIFIED] `bind "F9" "echo wiki_bind_probe"` followed by a clean
`+quit` put this line into `config.cfg`:

```cfg
bind "F9" "echo wiki_bind_probe"
```

and a fresh boot's `bindlist` printed:

```
F9 "echo wiki_bind_probe"
```

The file is machine-written, not user-written. Its first line after the banner
is `unbindall`, then 71 archived binds [VERIFIED] current
`cstrike/config.cfg` (line 5 `unbindall`).

### The trap

`valve.rc` runs `autoexec.cfg` **before** `config.cfg`. `config.cfg` begins
with `unbindall` and then applies its archived binds. Any bind set only in
`autoexec.cfg` is erased on the next boot.

Verified in a throwaway gamedir (`tmp/crashlab`) with a copy of `autoexec.cfg`
carrying `bind "G" "echo autoexec_marker"` and no `G` in `config.cfg`:

```
$ ./xash3d -game cstrike -console +bindlist +quit
[22:56:21] execing autoexec.cfg
[22:56:21] execing config.cfg
```

`bindlist` showed 92 other binds and no `G`. Then appending `exec autoexec.cfg`
to the end of `config.cfg` and relaunching:

```
[22:56:28] execing autoexec.cfg
[22:56:28] execing autoexec.cfg
[22:56:28] G "echo autoexec_marker"
```

Two autoexec lines (one from `valve.rc`, one from the config tail) and the bind
survives. The fix is to make the user file run after `config.cfg`, either by
appending `exec autoexec.cfg` to `config.cfg` or by putting the bind into a
file under `userconfig.d/` that runs after it.

### The `w = quit` incident

This exact trap produced a bind that closed the game while walking. A debug
bind `w = quit` set from the console was archived into `config.cfg` on exit.
The next boot applied the archived bind after `autoexec.cfg`, so `W` quit
instead of moving forward. Documented in `mac/client/INSTALLED.md`, "Execution
order" [VERIFIED as an observed incident; the mechanism is the probe above].

Practical rule: edit binds in `autoexec.cfg`, and make sure something runs that
file after `config.cfg`. Never debug binds with `quit`, `exit`, or `disconnect`
on a movement key.

### userconfig.d pattern

`userconfigd` executes every `userconfig.d/*.cfg` in name order, which gives
you multi-file presets that run after `config.cfg`. A preset file needs no
header and can use any console command:

```cfg
// cstrike/userconfig.d/10-aim-preset.cfg
sensitivity 1.6
cl_crosshair_color 255 255 255 255
bind "F5" "say !rs"
echo loaded aim-preset
```

[INFERRED] placement wins because the log shows `userconfig.d/*` after
`config.cfg`, and the dump documents the command. The directory does not exist
in this tree, so create it and re-run the boot to confirm your file executes.

## Scripting surfaces from the pack

### valve.rc

Quoted in full above. It is the entry point for the mod's config tree. Edit it
only to add an `exec` before `stuffcmds`; binds belong in `autoexec.cfg`.

### commandmenu.txt

`mac/client/cstrike/commandmenu.txt` is a structured markup file, not a cfg.
Its header documents the grammar and hard limits [PACK]:

```
// Basic Format:
//		"<Bound Key>" "<Button Text>" "<Command sent to server>"
//
// Buttons can also open up submenus, as follows:
// {
// 	"Some More Options",
//	{
//		...
//	}
// }
//
// Buttons preceded with "CUSTOM" are handled in special ways. They can only be moved
// around or deleted.
//
//
// Limitations:
//		Maximum of 40 menus.
//		Maximum of 100 buttons per menu.
```

Worked shape, from the shipped top-level menu [PACK]:

```
"1" "#Cstrike_HELP"
{
	CUSTOM		"1" "#Cstrike_Map_Desc"	"!MAPBRIEFING"
	"2" "#Cstrike_Time_Left" 		"timeleft"
	"3" "#Cstrike_Adjust_Crosshair" 	"adjust_crosshair"
	"4" "#Cstrike_Use_Left_Hand" 		"cl_righthand 0"
	"5" "#Cstrike_Use_Right_Hand" 		"cl_righthand 1"
}
```

Rules that matter when writing one:

- A top-level entry is `"<number>" "<localized title>"` followed by a brace
  block, or `"<number>" "<title>" "<command>"` for a direct action.
- Inside a block, each button is `"<number or CUSTOM>" "<localized title>"
  "<command>"`. `MAP <mapname> "<title>"` wraps a block that only appears on
  that map.
- The title strings start with `#`, meaning a localization token. Without the
  resource string the menu shows the token.
- `CUSTOM` buttons are reserved for the UI and can be moved or deleted, not
  rebound.

Shipped file measured: 4 top-level menus, 128 button/menu lines, 19
`MAP`-conditional blocks [VERIFIED] by counting the committed file. Well under
the documented 40/100 limits.

A working added entry, appended inside the first block:

```
	"6" "#Cstrike_Net_Graph"		"toggle net_graph 0 1"
```

`toggle` is in the dump ("toggles a console variable's values"). Restart the
client for the menu to reload.

### autobuy.txt and rebuy.txt

`autobuy.txt` is a priority list consumed by the `autobuy` command. Its header
states the semantics [PACK]:

```
// This list of "buy aliases" is used by the AutoBuy system.
// The system begins with the first alias in the list, and attempts to purchase it.
// If a primary weapon is successfully purchased, all later primary weapon aliases are skipped.
// Similarly, secondary weapon buy alias are skipped once a seconary weapon has been purchased.
```

The file then lists buy aliases with their in-game names (`ak47` / `cv47` for
CV-47, `awp` / `magnum`, `vest`, `vesthelm`, `hegren`, ...). Order in the file
is preference order. `rebuy.txt` snapshots equipment at the last buy and
re-purchases it by category: `PrimaryWeapon`, `PrimaryAmmo`,
`SecondaryWeapon`, `SecondaryAmmo`, `Defuser`, `Armor`, `HEGrenade`,
`Flashbang`, `SmokeGrenade`, `NightVision` [PACK, header of `rebuy.txt`].

Both files are plain text lists, not scripts. Editing them changes what
`autobuy` and `rebuy` buy; they cannot execute arbitrary console lines.

## Command line

`+command` arguments become the command line string that `stuffcmds` executes
[VERIFIED] by the generator. `-flag` arguments are parsed by the engine at
startup. The shipped binary contains these option strings [VERIFIED] via
`strings libxash.dylib`:

```
-back        -borderless  -bugcomp     -changegame  -clientlib   -clientport
-clientport6 -clockwindow -console     -daemonize   -dedicated   -dev
-disablehelp -dll         -egl         -forward     -fullscreen  -game
-height      -help        -language    -log         -logtime     -loopback
-menulib     -noch        -noenginejoy -noenginemouse -nointro   -noip
-noip6       -nosound     -nosteaminput -nowriteconfig -oldfont   -port
-port6       -ref         -safegl      -sdl_renderer -str64alloc -sys_ticrate
-timedemo    -toconsole   -tos         -vguilib     -vguiloader  -voicerecord
-width       -windowed    -ymx
```

Behavior verified in logs: `-game cstrike` selects the mod and `-console` opens
the console, in every capture this repo made. `-noch` disables the crash
handler, which is how the controlled crash in `debugging.md` gets a macOS
`.ips` report. `-nowriteconfig` suppresses the config rewrite on exit:
[VERIFIED] a `-nowriteconfig` run with `+setinfo name wiki_probe` reported
`name "wiki_probe"` in-session while `config.cfg` still said `quittest3`.

The other flags are present in the binary strings but their individual
behavior is [INFERRED]: `-windowed`/`-fullscreen` and `-width`/`-height` map to
the video mode, `-ref gl` selects the renderer, `-language` picks a language
file. Do not treat the list as exercised.

`-help` and `--help` do not print usage here: both boot the game
[VERIFIED] `--help` ran until killed, `-help` ran until the alarm fired in
`tmp/crashlab/help.log`. Do not use them as a discovery tool.

## Worked examples

A bind chain that works and persists:

```cfg
// cstrike/autoexec.cfg
bind "F1"    "say !rank"
bind "F2"    "say !rs"
bind "MOUSE3" "+duck"
// ensure it runs after config.cfg
// append to config.cfg: exec autoexec.cfg
```

An exec-based preset file:

```cfg
// cstrike/presets/rifle.cfg
sensitivity 1.4
cl_righthand 0
bind "MWHEELUP"   "invprev"
bind "MWHEELDOWN" "invnext"
echo rifle preset loaded
```

Run it with `exec presets/rifle.cfg`. Put presets under `userconfig.d/` if
they should load before `mainui.cfg` on every boot.

A commandmenu entry, shown above. Restart after editing.

## Verification recipes

Run from the repo root. Recipes 1 and 2 boot the client.

```bash
# 1. Re-verify the exec chain order from a fresh capture.
./scripts/gen-console-dump.sh >/dev/null 2>&1
grep -n 'execing' mac/client/tmp/gen-console-dump.clean.log | head -20

# 2. Bind persistence: marker bind survives a clean exit and relaunch.
cd mac/client
./xash3d -game cstrike -console +bind "F9" "echo wiki_bind_probe" +quit >/dev/null 2>&1
grep 'bind "F9"' cstrike/config.cfg
./xash3d -game cstrike -console +bindlist +quit 2>&1 \
  | sed 's/\x1b\[[0-9;]*m//g' | grep 'F9 "echo wiki_bind_probe"'
cd -

# 3. The ordering trap, in a throwaway copy so the real config is untouched.
LAB=tmp/crashlab
mkdir -p "$LAB"
cp -R mac/client/{xash3d,libxash.dylib,filesystem_stdio.dylib,libref_gl.dylib,libmenu.dylib,libmenu_tui.dylib,SDL2.framework} "$LAB"/ 2>/dev/null
cp -R mac/client/valve "$LAB"/
cp -R mac/client/cstrike "$LAB"/cstrike
printf '\nbind "G" "echo autoexec_marker"\n' >> "$LAB/cstrike/autoexec.cfg"
(cd "$LAB" && ./xash3d -game cstrike -console +bindlist +quit 2>&1 \
  | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^\[[0-9:]*\] G ' ; echo "no G above means autoexec lost the bind")
printf '\nexec autoexec.cfg\n' >> "$LAB/cstrike/config.cfg"
(cd "$LAB" && ./xash3d -game cstrike -console +bindlist +quit 2>&1 \
  | sed 's/\x1b\[[0-9;]*m//g' | grep 'G "echo autoexec_marker"')

# 4. Missing exec is silent (explains userconfig.d log hops).
cd mac/client
./xash3d -game cstrike -console -nowriteconfig +exec does_not_exist.cfg +quit 2>&1 \
  | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'execing does_not_exist|Unknown command'
cd -

# 5. commandmenu limits and shipped counts.
grep -n 'Maximum of' mac/client/cstrike/commandmenu.txt
grep -cE '^\s*"(1|2|3|4|5|6|7|8|9)"\s+"#Cstrike_' mac/client/cstrike/commandmenu.txt   # buttons
grep -c '	MAP ' mac/client/cstrike/commandmenu.txt                                   # MAP blocks
```
