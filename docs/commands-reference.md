# Commands reference

Curated layer over the generated inventory. The full tables live in
`generated/commands-full.md` (375 commands) and `generated/cvars-full.md` (813
cvars) and are never hand-edited. This page groups the commands by what they
touch, flags the risky ones, and records the ones this repo has actually run.

## How to run a command

| Context | Syntax | Where it runs |
|---|---|---|
| Typed in console | `bind` then Enter | client, immediately |
| At launch | `./xash3d ... +command arg` | client, through `stuffcmds` |
| From a bind | `bind "F5" "command arg"` | on keypress |
| From a file | `exec path/to/file.cfg` | each line, in order |
| From a script alias | `alias name "cmd1; cmd2"` | on `name` |

Console: `~` opens it, `toggleconsole` does the same from a bind. On this build
`ui_allowconsole` unlocks the console in UI paths that hide it.

## Risk flags

The flag describes what the command touches, not whether it is a cheat. A
command can carry several.

| Flag | Meaning |
|---|---|
| `SAFE` | Local effect only: prints, reads, or changes game state without a config, network, identity, or dev-surface write |
| `PERSIST` | Changes state that survives a restart: config, bindmap, files, demos |
| `NET` | Sends bytes to a remote host or starts a network transfer |
| `PRIV` | Touches identity, userinfo, or ban data |
| `DEV` | Unlocks developer or debug behavior |

`NET` does not mean malicious. It means the effect leaves the machine, so it
belongs behind an explicit decision. `PRIV` means a mistake there can forge or
leak a player handle.

## Categories

Rows in the category tables quote the engine's own help text from
`generated/commands-full.md`, which makes each description [VERIFIED] as engine
output. The risk flag and the "Why" column are this page's editorial judgment,
[INFERRED] from the description and the trust-boundary map in
`security-surface.md`. Where a behavior was actually exercised, the entry also
appears in "Verified examples from this repo".

### Console core and scripting (34)

Printing, listing, the command buffer primitives, config execution.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `apropos` | lists all console variables/commands/aliases containing the specified string in the name or description | SAFE | local effect; no config, network, identity, or dev write |
| `basecmd_stats` | print info about basecmd usage | DEV | unlocks debug surface |
| `basecmd_test` | test basecmd | DEV | unlocks debug surface |
| `clear` | clear console history | SAFE | local effect; no config, network, identity, or dev write |
| `cmd` | send a console commandline to the server | NET | traffic to a server; the server decides what to run |
| `cmdlist` | display all console commands beginning with the specified prefix | SAFE | local effect; no config, network, identity, or dev write |
| `contimes` | change number of console overlay lines (4-64) | SAFE | local effect; no config, network, identity, or dev write |
| `cvarlist` | display all console variables beginning with the specified prefix | SAFE | local effect; no config, network, identity, or dev write |
| `echo` | print a message to the console (useful in scripts) | SAFE | local effect; no config, network, identity, or dev write |
| `else` | invert condition bit | SAFE | local effect; no config, network, identity, or dev write |
| `escape` | escape from game to menu | SAFE | local effect; no config, network, identity, or dev write |
| `exec` | execute a script file | PERSIST | state can survive restart |
| `exit` | quit from game | SAFE | local effect; no config, network, identity, or dev write |
| `fullserverinfo` | sent by server when serverinfo changes | PRIV | identity, player, or ban data |
| `host_writeconfig` | save current configuration | PERSIST | state can survive restart |
| `if` | compare and set condition bits | SAFE | local effect; no config, network, identity, or dev write |
| `localinfo` | examine or change the localinfo string | PRIV | identity, player, or ban data |
| `log` | enables logging to file | PERSIST | state can survive restart |
| `logaddress` | sets address and port for remote logging host | NET | traffic to a server |
| `makehelp` | write help.txt that contains all console cvars and cmds | PERSIST | state can survive restart |
| `memlist` | prints memory pool information | DEV | unlocks debug surface |
| `minimize` | minimize main window to tray | SAFE | local effect; no config, network, identity, or dev write |
| `pause` | pause the game (if the server allows pausing) | SAFE | local effect; no config, network, identity, or dev write |
| `quit` | quit from game | SAFE | local effect; no config, network, identity, or dev write |
| `reset` | reset any type variable to initial value | PERSIST | state can survive restart |
| `serverinfo` | examine or change the serverinfo string | PRIV | identity, player, or ban data |
| `set` | create or change the value of a console variable | PERSIST | state can survive restart |
| `setinfo` | examine or change the userinfo string (alias of userinfo) | PRIV+PERSIST | identity, player, or ban data; state can survive restart |
| `str64stats` | print engine pool string statistics | DEV | unlocks debug surface |
| `stuffcmds` | execute commandline parameters (must be present in .rc script) | SAFE | local effect; no config, network, identity, or dev write |
| `toggle` | toggles a console variable's values (use for more info) | PERSIST | state can survive restart |
| `toggleconsole` | opens or closes the console | SAFE | local effect; no config, network, identity, or dev write |
| `userconfigd` | execute all scripts from userconfig.d | PERSIST | state can survive restart |
| `userinfo` | examine or change the userinfo string (alias of setinfo) | PRIV+PERSIST | identity, player, or ban data; state can survive restart |

### Binds and aliases (11)

Key map and script function machinery.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `alias` | create a script function. Without arguments show the list of all alias | PERSIST | state can survive restart |
| `bind` | binds a command to the specified key in bindmap | PERSIST | state can survive restart |
| `bindlist` | display current key bindings | SAFE | local effect; no config, network, identity, or dev write |
| `joy_calibrate_gyro` | calibrate gamepad gyroscope. You must to put gamepad on stationary surface | SAFE | local effect; no config, network, identity, or dev write |
| `joy_loadpreset` | apply gamepad preset from gamepad_presets folder | SAFE | local effect; no config, network, identity, or dev write |
| `joy_unbindall` | removes all commands from all gamepad keys | PERSIST | state can survive restart |
| `resetkeys` | reset all keys to their default values | PERSIST | state can survive restart |
| `unalias` | remove a script function | PERSIST | state can survive restart |
| `unbind` | removes a command on the specified key in bindmap | PERSIST | state can survive restart |
| `unbindall` | removes all commands from all keys in bindmap | PERSIST | state can survive restart |
| `wait` | make script execution wait for some rendered frames | SAFE | local effect; no config, network, identity, or dev write |

### Input actions (72)

The `+`/`-` command pairs every key bind targets. They only do something while held and while a game is running.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `+alt1` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+attack` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+attack2` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+back` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+break` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+camdistance` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+camin` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+cammousemove` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+camout` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+campitchdown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+campitchup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+camyawleft` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+camyawright` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+duck` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+forward` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+graph` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+jlook` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+jump` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+klook` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+left` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+lookdown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+lookup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+mlook` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+movedown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+moveleft` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+moveright` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+moveup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+nvgadjust` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+reload` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+right` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+score` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+showscores` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+speed` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+strafe` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+use` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `+voicerecord` | start voice recording | SAFE | local effect; no config, network, identity, or dev write |
| `-alt1` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-attack` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-attack2` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-back` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-break` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-camdistance` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-camin` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-cammousemove` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-camout` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-campitchdown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-campitchup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-camyawleft` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-camyawright` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-duck` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-forward` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-graph` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-jlook` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-jump` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-klook` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-left` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-lookdown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-lookup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-mlook` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-movedown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-moveleft` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-moveright` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-moveup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-nvgadjust` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-reload` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-right` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-score` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-showscores` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-speed` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-strafe` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-use` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `-voicerecord` | stop voice recording | SAFE | local effect; no config, network, identity, or dev write |

### Game client (27)

Buy menu, chat, weapon slots, bots, crosshair.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `adjust_crosshair` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `autobuy` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `drawradar` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `drop` | drop current/specified item or weapon | SAFE | local effect; no config, network, identity, or dev write |
| `firstperson` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `hideradar` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `hud_saytext` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `impulse` | client command | DEV | unlocks debug surface |
| `invnext` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `invprev` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `kill` | die instantly | DEV | unlocks debug surface |
| `messagemode` | enable message mode "say" | SAFE | local effect; no config, network, identity, or dev write |
| `messagemode2` | enable message mode "say_team" | SAFE | local effect; no config, network, identity, or dev write |
| `nvgadjustdown` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `nvgadjustup` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `rebuy` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot1` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot10` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot2` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot3` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot4` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot5` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot6` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot7` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot8` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `slot9` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `thirdperson` | client command | SAFE | local effect; no config, network, identity, or dev write |

### Client cvars (1)

The one command in this bucket; the rest of `cl_*` and `hud_*` are cvars.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `cl_list_messages` | list registered user messages | SAFE | local effect; no config, network, identity, or dev write |

### Menu and game UI (49)

VGUI menu entry points. Most only work with the menu loaded.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `cancelselect` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `gametitle` | show game logo | SAFE | local effect; no config, network, identity, or dev write |
| `hidescoreboard2` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_advcontrols` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_audio` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_connectionprogress` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_connectionwarning` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_controls` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_creategame` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_credits` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_crosshair` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_customgame` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_filedialog` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_gameoptions` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_gamepad` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_gyro` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_inputdevices` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_internetgames` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_langame` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_loadgame` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_main` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_multiplayer` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_newgame` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_options` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_playerintroducedialog` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_playersetup` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_quit` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_resetping` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_savegame` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_saveload` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_serverinfo` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_serveroptions` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_showmessagebox` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_touch` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_touchbuttons` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_touchedit` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_touchoptions` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_updatedialog` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_useroptions` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_video` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_vidmodes` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_vidoptions` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_worldmap` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `menu_zoo` | gameui command | SAFE | local effect; no config, network, identity, or dev write |
| `showscoreboard2` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `showvguimenu` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `togglemenu` | toggle between game and menu | SAFE | local effect; no config, network, identity, or dev write |
| `ui_allowconsole` | unlocks developer console | SAFE | local effect; no config, network, identity, or dev write |
| `ui_queryserver` | query server info from console | NET | traffic to a server |

### Video and renderer (4)

Screenshot-adjacent and mode commands.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `fov` | set client field of view | SAFE | local effect; no config, network, identity, or dev write |
| `sizedown` | screen size down to 10 points | SAFE | local effect; no config, network, identity, or dev write |
| `sizeup` | screen size up to 10 points | SAFE | local effect; no config, network, identity, or dev write |
| `vid_setmode` | display video mode | SAFE | local effect; no config, network, identity, or dev write |

### Audio and voice (12)

Sound playback and voice setup.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `cd` | Play cd-track (not real cd-player of course) | SAFE | local effect; no config, network, identity, or dev write |
| `mp3` | Play mp3-track (based on virtual cd-player) | SAFE | local effect; no config, network, identity, or dev write |
| `music` | starting a background track | SAFE | local effect; no config, network, identity, or dev write |
| `play` | playing a specified sound file | SAFE | local effect; no config, network, identity, or dev write |
| `play2` | playing a group of specified sound files | SAFE | local effect; no config, network, identity, or dev write |
| `playvol` | playing a specified sound file with specified volume | SAFE | local effect; no config, network, identity, or dev write |
| `s_fade` | fade all sounds then stop all | SAFE | local effect; no config, network, identity, or dev write |
| `soundfade` | fade all sounds then stop all (goldsrc compatible) | SAFE | local effect; no config, network, identity, or dev write |
| `speak` | playing a specified sententce | SAFE | local effect; no config, network, identity, or dev write |
| `spk` | reliable play a specified sententce | SAFE | local effect; no config, network, identity, or dev write |
| `stopsound` | stop all sounds | SAFE | local effect; no config, network, identity, or dev write |
| `voice_showbanned` | client command | PRIV | identity, player, or ban data |

### Network (24)

Servers, master servers, downloads, rcon.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `addmaster` | add address to masterserver list | NET | traffic to a server |
| `addmasterstatic` | add static HTTP masterserver base URL | NET | traffic to a server |
| `clearmasters` | clear masterserver list | NET | traffic to a server |
| `connect` | connect to a server by hostname | NET | traffic to a server |
| `disconnect` | disconnect from server | NET | traffic to a server |
| `heartbeat` | send a heartbeat to the master server | NET | traffic to a server |
| `http_addcustomserver` | add custom fastdl server | NET | traffic to a server |
| `http_cancel` | cancel current download | NET | traffic to a server |
| `http_clear` | cancel all downloads | NET | traffic to a server |
| `http_download` | add file to download queue | NET | traffic to a server |
| `http_list` | list all queued downloads | NET | traffic to a server |
| `http_skip` | skip current download server | NET | traffic to a server |
| `info` | collect info about local servers with specified protocol | NET | traffic to a server |
| `internetservers` | collect info about internet servers | NET | traffic to a server |
| `listmasters` | list masterservers | NET | traffic to a server |
| `localservers` | collect info about local servers | NET | traffic to a server |
| `rcon` | sends a command to the server console (rcon_password and rcon_address required) | NET+PRIV | traffic to a server; carries rcon_password |
| `reconnect` | reconnect to current level | NET | traffic to a server |
| `redirect` | force enable rcon redirection | NET | traffic to a server |
| `retry` | retry connection to last server | NET | traffic to a server |
| `stat` | print server status information, tab-separated | PRIV | identity, player, or ban data |
| `stats` | print server statistics | PRIV | identity, player, or ban data |
| `status` | print server status information | PRIV | identity, player, or ban data |
| `status2` | print verbose server status information | PRIV | identity, player, or ban data |

### Server-side (28)

Meaningful on a listen server or through rcon. On a remote server the value is theirs.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `changelevel` | change level | SAFE | local effect; no config, network, identity, or dev write |
| `changelevel2` | smooth change level | SAFE | local effect; no config, network, identity, or dev write |
| `edict_usage` | show info about edicts usage | DEV | unlocks debug surface |
| `endround` | server command | SAFE | local effect; no config, network, identity, or dev write |
| `ent_create` | create entity with specified values (be careful) | DEV | unlocks debug surface |
| `ent_fire` | fire entity command (be careful) | DEV | unlocks debug surface |
| `ent_getvars` | put parameters of specified entities to client's' ent_last_* cvars | DEV | unlocks debug surface |
| `ent_info` | dump entity information | DEV | unlocks debug surface |
| `ent_list` | list entities on server | DEV | unlocks debug surface |
| `entity_info` | show more info about edicts | DEV | unlocks debug surface |
| `give` | give specified item or weapon | DEV | unlocks debug surface |
| `god` | enable godmode | DEV | unlocks debug surface |
| `host_soundlist_print` | print current sound list | DEV | unlocks debug surface |
| `host_soundlist_reload` | reload sound list | DEV | unlocks debug surface |
| `map` | start new level | SAFE | local effect; no config, network, identity, or dev write |
| `map_background` | set background map | SAFE | local effect; no config, network, identity, or dev write |
| `maps` | list maps | SAFE | local effect; no config, network, identity, or dev write |
| `mapstats` | show stats for currently loaded map | DEV | unlocks debug surface |
| `newgame` | begin new game | SAFE | local effect; no config, network, identity, or dev write |
| `nextmap` | load next level | SAFE | local effect; no config, network, identity, or dev write |
| `noclip` | enable or disable no clipping mode | DEV | unlocks debug surface |
| `notarget` | notarget mode (monsters do not see you) | DEV | unlocks debug surface |
| `physinfo` | print current client physinfo | DEV | unlocks debug surface |
| `playersonly` | freezes time, except for players | DEV | unlocks debug surface |
| `restart` | restarting current level | SAFE | local effect; no config, network, identity, or dev write |
| `shutdownserver` | shutdown current server | SAFE | local effect; no config, network, identity, or dev write |
| `sv_list_messages` | list registered user messages | SAFE | local effect; no config, network, identity, or dev write |
| `swapteams` | server command | SAFE | local effect; no config, network, identity, or dev write |

### Identity and bans (10)

Userinfo, ID format checks, ban files.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `addip` | add entry to IP filter | PRIV | identity, player, or ban data |
| `banid` | ban player by ID | PRIV | identity, player, or ban data |
| `kick` | kick a player off the server by number or name | PRIV | identity, player, or ban data |
| `listid` | list banned players | PRIV | identity, player, or ban data |
| `listip` | list current IP filter | PRIV | identity, player, or ban data |
| `removeid` | remove player from banned list | PRIV | identity, player, or ban data |
| `removeip` | remove IP filter | PRIV | identity, player, or ban data |
| `verifyhex` | check if id source seems to be fake | PRIV | identity, player, or ban data |
| `writeid` | write banned.cfg | PRIV+PERSIST | identity, player, or ban data; state can survive restart |
| `writeip` | write listip.cfg | PRIV+PERSIST | identity, player, or ban data; state can survive restart |

### Demos (10)

Record, replay, benchmark.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `demos` | restart looping demos defined by the last startdemos command | SAFE | local effect; no config, network, identity, or dev write |
| `fullupdate` | re-init HUD on start demo recording | SAFE | local effect; no config, network, identity, or dev write |
| `killdemo` | delete a specified demo file | SAFE | local effect; no config, network, identity, or dev write |
| `listdemo` | list demo entries | SAFE | local effect; no config, network, identity, or dev write |
| `playdemo` | play a demo | SAFE | local effect; no config, network, identity, or dev write |
| `record` | record a demo | PERSIST | state can survive restart |
| `replaybufferdat` | development and debugging tool | DEV | unlocks debug surface |
| `startdemos` | start playing back the selected demos sequentially | SAFE | local effect; no config, network, identity, or dev write |
| `stop` | stop playing or recording a demo | SAFE | local effect; no config, network, identity, or dev write |
| `timedemo` | demo benchmark | SAFE | local effect; no config, network, identity, or dev write |

### Files and assets (19)

Filesystem search, HPK archives, screenshots, movies.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `envshot` | takes a six-sides cubemap shot with specified name | PERSIST | state can survive restart |
| `fs_clearpaths` | clear filesystem search pathes | SAFE | local effect; no config, network, identity, or dev write |
| `fs_find` | find file across search pathes and show all occurences | SAFE | local effect; no config, network, identity, or dev write |
| `fs_make_gameinfo` | create gameinfo.txt for current running game | SAFE | local effect; no config, network, identity, or dev write |
| `fs_path` | show filesystem search pathes | SAFE | local effect; no config, network, identity, or dev write |
| `fs_rescan` | rescan filesystem search pathes | SAFE | local effect; no config, network, identity, or dev write |
| `hpk_maxsize` | deprecation notice for hpk_maxsize | SAFE | local effect; no config, network, identity, or dev write |
| `hpkextract` | extract all lumps from specified HPK-file | PERSIST | state can survive restart |
| `hpklist` | list all files in specified HPK-file | SAFE | local effect; no config, network, identity, or dev write |
| `hpkremove` | remove specified file from HPK-file | PERSIST | state can survive restart |
| `hpkval` | validate specified HPK-file | SAFE | local effect; no config, network, identity, or dev write |
| `levelshot` | same as "screenshot", used for create plaque images | PERSIST | state can survive restart |
| `loadsky` | set new skybox by basename | SAFE | local effect; no config, network, identity, or dev write |
| `movie` | play a movie | PERSIST | state can survive restart |
| `screenshot` | takes a screenshot of the next rendered frame | PERSIST | state can survive restart |
| `skyname` | set new skybox by basename | SAFE | local effect; no config, network, identity, or dev write |
| `skyshot` | takes a six-sides envmap (skybox) shot with specified name | PERSIST | state can survive restart |
| `snapshot` | takes a snapshot of the next rendered frame | PERSIST | state can survive restart |
| `upload` | uploading file to the server | NET | traffic to a server |

### Debug and developer (12)

Engine internals, entity dumps, timing.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `bloomfilter` | print bloomfilter raw value of arguments set | DEV | unlocks debug surface |
| `dsp_profile` | dsp stress-test, first argument is room_type | DEV | unlocks debug surface |
| `entpatch` | write entity patch to allow external editing | PERSIST+DEV | state can survive restart; unlocks debug surface |
| `modellist` | display loaded models list | DEV | unlocks debug surface |
| `r_info` | display renderer info | DEV | unlocks debug surface |
| `s_info` | print sound system information | DEV | unlocks debug surface |
| `soundlist` | display loaded sounds | DEV | unlocks debug surface |
| `texturelist` | display loaded textures list | DEV | unlocks debug surface |
| `timerefresh` | turn quickly and print rendering statistcs | DEV | unlocks debug surface |
| `vid_info` | show vid component info | DEV | unlocks debug surface |
| `viewpos` | prints current player origin | DEV | unlocks debug surface |
| `waveplaylen` | Get approximate length of wave file | SAFE | local effect; no config, network, identity, or dev write |

### Touch UI (24)

The mobile touch-button API: 24 commands here plus 24 cvars.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `touch_addbutton` | add native touch button | DEV | unlocks debug surface |
| `touch_aspectratio` | set current aspect ratio | DEV | unlocks debug surface |
| `touch_deleteprofile` | delete profile by name | PERSIST+DEV | state can survive restart; unlocks debug surface |
| `touch_disableedit` | disable button editing mode | DEV | unlocks debug surface |
| `touch_enableedit` | enable button editing mode | DEV | unlocks debug surface |
| `touch_exportconfig` | export config keeping aspect ratio | PERSIST+DEV | state can survive restart; unlocks debug surface |
| `touch_fade` | start fade animation for selected buttons | DEV | unlocks debug surface |
| `touch_generate_code` | create code sample for mobility API | PERSIST+DEV | state can survive restart; unlocks debug surface |
| `touch_hide` | hide button | DEV | unlocks debug surface |
| `touch_list` | list buttons | DEV | unlocks debug surface |
| `touch_loaddefaults` | generate config from defaults | PERSIST+DEV | state can survive restart; unlocks debug surface |
| `touch_reloadconfig` | load config, not saving changes | PERSIST+DEV | state can survive restart; unlocks debug surface |
| `touch_removeall` | remove all buttons | DEV | unlocks debug surface |
| `touch_removebutton` | remove native touch button | DEV | unlocks debug surface |
| `touch_roundall` | round all buttons coordinates to grid | DEV | unlocks debug surface |
| `touch_set_stroke` | set global stroke width and color | DEV | unlocks debug surface |
| `touch_setclientonly` | when 1, only client buttons are shown | DEV | unlocks debug surface |
| `touch_setcolor` | change button color | DEV | unlocks debug surface |
| `touch_setcommand` | change button command | DEV | unlocks debug surface |
| `touch_setflags` | change button flags (be careful) | DEV | unlocks debug surface |
| `touch_settexture` | change button texture | DEV | unlocks debug surface |
| `touch_show` | show button | DEV | unlocks debug surface |
| `touch_toggleselection` | toggle vidibility on selected button in editor | DEV | unlocks debug surface |
| `touch_writeconfig` | save current config | PERSIST+DEV | state can survive restart; unlocks debug surface |

### Spectator (15)

Camera and spec menu commands.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `_spec_find_next_player` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `_spec_find_next_player_reverse` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `_spec_toggle_menu` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `_spec_toggle_menu_options` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `_spec_toggle_menu_options_settings` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `_spec_toggle_menu_spectate_options` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_autodirector` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_decal` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_drawcone` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_drawnames` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_drawstatus` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_help` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_menu` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_mode` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `spec_pip` | client command | SAFE | local effect; no config, network, identity, or dev write |

### Uncategorized (23)

No keyword rule matched. Read the description before use.

| Name | What it does | Risk | Why |
|---|---|---|---|
| `autosave` | save the game to 'autosave' file | PERSIST | state can survive restart |
| `client_buy_close` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `client_buy_open` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `clientinfo` | print user infostring (player num required) | PRIV | identity, player, or ban data |
| `clientuseragent` | print user agent (player num required) | PRIV | identity, player, or ban data |
| `game` | change game | SAFE | local effect; no config, network, identity, or dev write |
| `gunsmoke` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `hazardcourse` | starting a Hazard Course | SAFE | local effect; no config, network, identity, or dev write |
| `killsave` | delete a saved game file and saveshot | PERSIST | state can survive restart |
| `linefile` | show leaks on a map (if present of course) | SAFE | local effect; no config, network, identity, or dev write |
| `load` | load a saved game file | PERSIST | state can survive restart |
| `loadquick` | load a quick-saved game file | PERSIST | state can survive restart |
| `make_privileged` | makes command or variable privileged (protected from access attempts from server) | DEV | unlocks debug surface |
| `pointfile` | show leaks on a map (if present of course) | SAFE | local effect; no config, network, identity, or dev write |
| `reload` | continue from latest save or restart level | SAFE | local effect; no config, network, identity, or dev write |
| `richpresence_gamemode` | compatibility command, does nothing | SAFE | local effect; no config, network, identity, or dev write |
| `richpresence_update` | compatibility command, does nothing | SAFE | local effect; no config, network, identity, or dev write |
| `save` | save the game to a file | PERSIST | state can survive restart |
| `savequick` | save the game to the quicksave | PERSIST | state can survive restart |
| `saveshot` | used for create save previews with LoadGame menu | PERSIST | state can survive restart |
| `snapto` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `special` | client command | SAFE | local effect; no config, network, identity, or dev write |
| `vibrate` | Vibrate for specified time | SAFE | local effect; no config, network, identity, or dev write |


## Notable commands

Short notes and run examples for the entries an agent will reach for first.
Every example here was executed at least once during this session unless
tagged otherwise.

### Console core

```bash
cmdlist            # all commands
cmdlist bind       # prefix filter, prints "2 commands"
cvarlist           # all cvars
apropos voice      # search names and descriptions
echo hello         # print a line, useful inside scripts
clear              # clear console history
```

`cmdlist`/`cvarlist` are the source of the generated tables. [VERIFIED] in
`mac/client/tmp/spotcheck.log`: `+cmdlist bind` printed `bind` and `bindlist`
then `2 commands`.

### Config and scripting

```bash
exec presets/rifle.cfg
host_writeconfig                 # force an immediate config.cfg rewrite
alias rush "say_team rush B; +forward"
wait                             # yield one frame inside a script
toggle net_graph 0 1
setinfo name probe_nick
```

`exec` on a missing file prints `execing <name>` and continues without an
error [VERIFIED] (`mac/client/tmp/missing.log`). That is why missing
`userconfig.d` files do not break boot.

`host_writeconfig` is the manual version of what the engine does at shutdown.
[VERIFIED] a plain `+quit` also rewrites `config.cfg`: the `F9` probe bind
landed in the file.

### Binds and aliases

```bash
bind "F9" "echo probe"      # then bindlist to confirm
unbind "F9"
unbindall                   # wipes the bindmap; config.cfg rebuilds it next boot
alias "quick" "slot1; menuselect 1"
```

The shipped `autoexec.cfg` uses compound binds for weapon slots:
`bind "1" "slot1; menuselect 1"` [PACK]. The second half answers numeric
server menus. Outside a menu it is a no-op.

### Network

```bash
connect 127.0.0.1:27015
disconnect
status                  # players, IDs; needs a connection
rcon_password secret
rcon status             # sends the password to the server in cleartext
http_list               # queued downloads
upload somefile         # client to server push, server policy decides
```

`connect` takes `host:port`; the boot probe connected to
`game.example.com:27037` in `mac/client/xash-last.log` [VERIFIED]. `rcon` needs
`rcon_password` and `rcon_address`, as its own description says.

### Demo and screenshots

```bash
record mydemo          # writes cstrike/mydemo.dem
stop
playdemo mydemo
timedemo mydemo
screenshot             # next rendered frame to disk
```

The browser client cannot do any of this. [VERIFIED] by absence of the
commands in the web build, `docs/learnings/001-web-client-reverse-engineering.md`.

### Local server

```bash
map de_inferno          # listen server, offline
sv_cheats 1             # only meaningful on a server you own
changelevel de_dust2
restart
```

`sv_cheats` is a server cvar. On a remote server its value is theirs.
[VERIFIED] the dump registers it with value 0 and the description "allow
cheats on server". The authority discussion is in
`docs/learnings/003-client-cvars.md`.

### Identity

```bash
setinfo name probe_nick
verifyhex STEAM_0:1:1
status
writeid                # server-side, dumps banned.cfg
writeip                # server-side, dumps listip.cfg
```

`verifyhex` prints `Good` for a well formed SteamID-shaped string and `Bad`
otherwise. [VERIFIED] probe output, three arguments:

```
$ ./xash3d -game cstrike -console +verifyhex test +verifyhex 123456 \
    +verifyhex "STEAM_0:1:1" +quit
Bad
Bad
Good
```

The command exists in `libxash.dylib` ("check if id source seems to be fake")
[PACK]. It is the client-side format check; enforcement still belongs to the
server. See `security-surface.md` point 3.

### Debug

```bash
developer 1
viewpos
r_speeds 1
con_notifytime 3
```

`developer 1` turns on the engine's development mode, which adds warnings and
prints the startup file list seen throughout this wiki [VERIFIED] all captures
were taken with the console open. `viewpos` prints the player origin, `r_speeds`
prints renderer timings. Both are debug surface, flag `DEV`.

## Secret and undocumented surface

Things the web client does not expose and stock CS documentation skips. These
are not vulnerabilities by themselves. They are the surface a specialist agent
must know about.

| Name | Kind | What it does | Risk | Evidence |
|---|---|---|---|---|
| `ui_allowconsole` | command | unlocks the developer console in UI paths that hide it | DEV | [PACK] dump description "unlocks developer console" |
| `developer` | cvar | engine development mode, verbose output | DEV | [PACK] dump, default 0 |
| `stuffcmds` | command | executes the launch `+commands`; only useful inside a `.rc` | SAFE | [PACK] dump description, and `valve.rc` uses it |
| `verifyhex` | command | format check on an ID source | PRIV | [VERIFIED] `Good`/`Bad` probe above |
| `upload` | command | client to server file push | NET | [PACK] dump description; behavior [TODO] |
| `writeid` / `writeip` | command | dump `banned.cfg` / `listip.cfg` | PERSIST+PRIV | [PACK] dump descriptions |
| `touch_*` | 24 commands + 24 cvars | mobile touch button API; edits, exports, and deletes touch profiles | DEV | [PACK] dump; the earlier "48 commands" count in learnings/003 was the symbol total, not commands |
| `vibrate` | command | vibrate for a specified time (mobile feedback) | DEV | [PACK] dump description |
| `viewpos` | command | print current player origin | DEV | [PACK] dump description |
| `r_speeds` | cvar | renderer timing overlay | DEV | [PACK] dump, default 0 |
| `ent_*`, `make_privileged` | commands | entity inspection/creation and server command protection | DEV | [PACK] dump; several say "be careful" |
| `makehelp` | command | writes `help.txt` with every cvar and command | PERSIST | [PACK] dump description |
| `log on` | command | start a console log under `cstrike/logs/` | PERSIST | [VERIFIED] created `cstrike/logs/L1206000.log` |

Not present in this build: there is no `con_logfile` cvar. The dump has
`logsdir` (default `logs`) and the `log` command instead [VERIFIED] by grep on
`generated/cvars-full.md`.

## Curated cvars

The generated table has all 813. These are the ones whose behavior is
documented elsewhere in this repo or needed for the wiki's own probes.

| CVar | Default here | Why it matters |
|---|---|---|
| `developer` | 0 | verbose engine output; prerequisite for useful logs |
| `con_notifytime` | 3 | console overlay line lifetime |
| `con_fontscale` / `con_fontsize` | 1.2 / 1 | console legibility at native resolution |
| `hud_scale` / `hud_fontscale` | 1 / 1.0 | HUD legibility, documented in INSTALLED.md |
| `cl_filterstuffcmd` | 1 | filters server `stufftext` commands; security boundary |
| `cl_trace_stufftext` | 0 | logs server `stufftext`, the audit switch for the above |
| `cl_allowdownload` / `cl_allowupload` | 1 / 1 | client-side gates for transfer directions |
| `sv_allowdownload` / `sv_allowupload` | 1 / 1 | server-side gates, authoritative on a remote server |
| `rcon_password` | empty | cleartext rcon credential, lives in config |
| `rate`, `cl_cmdrate`, `cl_updaterate` | 25000 / 60 / 30 | network tuning set in autoexec |
| `net_graph` | 1 | packet graph, set in autoexec |
| `sv_cheats` | 0 | server authority marker |
| `name` | machine state | identity string, archived in config |
| `ui_language` | english | set by `cstrike/vfs.cfg` |
| `logsdir` | logs | `log` output directory |

## Verified examples from this repo

| Probe | Command | Observed |
|---|---|---|
| Bind persistence | `+bind "F9" "echo wiki_bind_probe" +quit`, then `+bindlist` | line in `config.cfg`, then `F9 "echo wiki_bind_probe"` |
| Ordering trap | autoexec-only bind `G`, relaunch, `bindlist` | `G` absent; after `exec autoexec.cfg` in config tail, `G` present |
| Identity string | `+setinfo name wiki_probe +cvarlist name` | `name "wiki_probe"` |
| verifyhex | `+verifyhex test`, `+verifyhex 123456`, `+verifyhex STEAM_0:1:1` | `Bad`, `Bad`, `Good` |
| Missing exec | `+exec does_not_exist.cfg` | `execing does_not_exist.cfg`, no error |
| Console list | `+cmdlist bind +cmdlist exec +cvarlist developer` | `2 commands`, `1 commands`, `developer "0"` |
| Logging | `+log on +echo wiki_log_probe` | `cstrike/logs/L1206000.log` created |
| Offline map | `+map de_inferno` (in throwaway lab) | `Dll loaded for game`, map loads, `listenserver.cfg` execs |

Ten-entry spot check against the generated tables: `bind`, `exec`, `record`,
`verifyhex`, `ui_allowconsole`, `upload`, `developer`, `r_speeds`, `net_graph`,
`gl_vsync`. All ten matched their generated row and risk flag [VERIFIED]
`mac/client/tmp/spotcheck.log`.

## Verification recipes

```bash
# 1. Regenerate and confirm counts.
./scripts/gen-console-dump.sh >/dev/null 2>&1
grep -n '^Entries:' docs/wiki/generated/*.md

# 2. Spot-check ten entries against the live console.
cd mac/client
./xash3d -game cstrike -console -nowriteconfig \
  +cmdlist bind +cmdlist exec +cmdlist record +cmdlist verifyhex \
  +cmdlist ui_allowconsole +cmdlist upload \
  +cvarlist developer +cvarlist r_speeds +cvarlist net_graph +cvarlist gl_vsync \
  +quit 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E '^\[[0-9:]*\]  [a-z_]+'
cd -

# 3. Identity probes.
cd mac/client
./xash3d -game cstrike -console -nowriteconfig \
  +setinfo name wiki_probe +cvarlist name \
  +verifyhex test +verifyhex 123456 "+verifyhex STEAM_0:1:1" \
  +quit 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'name|^(Bad|Good)'
cd -

# 4. Risk flags are present for every curated row.
grep -c '| SAFE\|| PERSIST\|| NET\|| PRIV\|| DEV' docs/wiki/commands-reference.md

# 5. Known secret commands exist in the generated table.
grep -E '^\| (ui_allowconsole|stuffcmds|verifyhex|upload|writeid|writeip|vibrate|viewpos|makehelp) ' \
  docs/wiki/generated/commands-full.md
```
