# Debugging

How to see what this client is doing, how to capture a log, and how to get a
stack trace when it dies on macOS. Ends with a controlled loader crash that
was captured in this session.

```mermaid
flowchart LR
  A["-console boot"] --> B{"where does stdout go?"}
  B -->|"play.sh with CS_CONSOLE=1"| C["mac/client/tmp/xash.log"]
  B -->|"log on"| D["cstrike/logs/L*.log"]
  E["fatal fault"] --> F{"crash handler on?"}
  F -->|"yes (default)"| G["Crash: signal N ... addresses only, no .ips"]
  F -->|"-noch"| H["SIGBUS or SIGSEGV reaches macOS"]
  H --> I["~/Library/Logs/DiagnosticReports/xash3d-*.ips"]
  I --> J["python or lldb reads loader frames"]
```

## Developer mode and the console

```bash
./xash3d -game cstrike -console        # console open from boot
```

```cfg
developer 1          // verbose engine output
con_notifytime 3     // console overlay line lifetime, seconds
con_fontscale 1.2    // legibility at native resolution
```

`developer 1` is what produces the startup file list and the `Warning: Unknown
command` lines quoted across this wiki [VERIFIED] all captures in
`mac/client/tmp/` were taken with the console open. `toggleconsole` toggles the
overlay from a bind; `ui_allowconsole` unlocks it where the UI hides it.

## Log capture

Two paths exist on this build.

1. **Terminal capture.** `play.sh` redirects stdout to `mac/client/tmp/xash.log`
   and only writes useful lines when the console is open. Run it with
   `CS_CONSOLE=1`:

   ```bash
   cd mac/client
   CS_CONSOLE=1 ./play.sh mynick
   tail -f tmp/xash.log
   ```

   The script itself documents the reason: the engine writes to stdout only
   when the developer console is enabled [VERIFIED] header of
   `mac/client/play.sh`.

2. **Engine log file.** `log on` starts a log under `cstrike/logs/`. The file
   name is `L<MMDD><seq>.log`. [VERIFIED] probe:

   ```bash
   ./xash3d -game cstrike -console +log on +echo wiki_log_probe +quit
   ls cstrike/logs/          # L1206000.log was created
   ```

   `logsdir` (default `logs`) sets the directory [PACK] dump. There is no
   `con_logfile` cvar in this build.

For a capture that must be clean, use a throwaway gamedir under `tmp/` (see the
crash recipe below) so your test writes its own `config.cfg` and logs.

## The engine abort path

The engine prints an `Error:` line and continues, or aborts the host for a
fatal condition. Observed fatal and near-fatal lines in this repo:

```
Error: map crashlab is invalid or not supported
Crash: signal 10 errno 0 with code 1 at 0x78fb588024
Ver: Xash3D FWGS 0.21 (build 4267-12203a9-master, apple-arm64)
```

The first aborts a map load cleanly. The second is the crash handler
(`Sys_Crash`) printing a backtrace of addresses. Its symbol lookup fails on
this build because the binaries ship without debug info: the handler emitted
`error: no debug info in Mach-O executable` for every frame [VERIFIED]
`mac/client/tmp/corrupt.log`. The design doc mentions an `Xash Error:` prefix;
no such literal appears in our captures [TODO] find the exact abort string, if
any, for later builds.

Disable the handler with `-noch` when you need the OS crash report instead:

```
-noch    disable crashhandler    (string in libxash.dylib) [PACK]
```

With the handler enabled, the process catches SIGBUS and macOS writes no
`.ips`. With `-noch`, the process dies from the signal and CrashReporter
writes a real report [VERIFIED] both runs in this session, one produced no
`.ips`, the other produced `xash3d-2026-12-06-225220.ips`.

## macOS crash reports

Reports land in `~/Library/Logs/DiagnosticReports/` as
`xash3d-YYYY-MM-DD-HHMMSS.ips`. The file has one JSON header line followed by a
JSON body with `exception`, `faultingThread`, `threads`, and `usedImages`.
CrashReporter can take several seconds to flush the file. Wait, then sort by
time:

```bash
sleep 5
ls -t ~/Library/Logs/DiagnosticReports/xash3d-*.ips | head -1
```

Read the faulting thread without opening Xcode:

```bash
IPS=$(ls -t ~/Library/Logs/DiagnosticReports/xash3d-*.ips | head -1)
python3 - "$IPS" <<'PY'
import json,sys
hdr,body=open(sys.argv[1]).read().split('\n',1)
d=json.loads(body)
print(d['exception'])
for f in d['threads'][d['faultingThread']]['frames'][:12]:
    print(f.get('imageIndex'), f.get('imageOffset'), f.get('symbol'), f.get('symbolLocation'))
PY
```

This build ships a symbol table even though it has no dSYM, so CrashReporter
resolves local symbols like `Mod_LoadModel` inside `libxash.dylib` [VERIFIED]
the excerpt below has names, not addresses.

## lldb attach recipe

Attach to a running client from another terminal:

```bash
PID=$(pgrep -n xash3d)
lldb -b -o 'bt 8' -o 'detach' -p "$PID"
```

[VERIFIED] on a client running a local map, the backtrace resolved frames in
`libxash.dylib` and `libsystem_kernel.dylib` and detached cleanly. Attach
stops all threads; expect the client to freeze while lldb is attached.

Launch under lldb instead, interactively:

```bash
cd mac/client
lldb -- ./xash3d -game cstrike -console -noch +map corrupt
(lldb) run
(lldb) bt
(lldb) image list | grep xash
```

lldb stops on `EXC_BAD_ACCESS` before the engine's handler when the handler is
disabled, and `bt` resolves the loader frames. Use `-noch` for this. `-o bt`
in batch mode did not print frames in this session, while interactive `bt` and
the attach path did [VERIFIED] `tmp/crashlab/lldb-crash*.log`.

## Controlled crash: corrupted BSP model lump

Goal: produce a crash whose backtrace contains a map loader frame, without
touching the real game directory. The map goes into a lab under `tmp/`.

Background: truncation alone does not crash. The engine validates lump bounds
first. [VERIFIED] a 5 KB truncation of `de_inferno.bsp` loaded with `+map`
produced:

```
Error: map crashlab is invalid or not supported
```

and the process shut down normally. The engine strings `Mod_TestBmodelLumps`,
`map %s lump past end of file`, and `can't read %s lump of map %s` name the
guard that catches it [PACK]. So the recipe corrupts data inside a valid lump
instead, which passes the bounds test and reaches the loader.

Run from the repo root. Needs `mac/client/maps/de_inferno.bsp`
(`./scripts/fetch-maps.sh de_inferno` if missing).

```bash
LAB=tmp/crashlab
CLI=mac/client
rm -rf "$LAB"
mkdir -p "$LAB/cstrike/maps"

# Engine binaries and assets: symlink everything read-only.
for f in xash3d libxash.dylib filesystem_stdio.dylib libmenu.dylib \
         libmenu_tui.dylib libref_gl.dylib SDL2.framework; do
  ln -s "$PWD/$CLI/$f" "$LAB/$f"
done
ln -s "$PWD/$CLI/valve" "$LAB/valve"
for e in "$CLI"/cstrike/*; do
  b=$(basename "$e")
  case "$b" in
    maps|config.cfg|config.cfg.bak|video.cfg|video.cfg.bak|opengl.cfg|opengl.cfg.bak|demoheader.*|voice_ban.dt|custom.hpk) continue ;;
  esac
  ln -s "$PWD/$e" "$LAB/cstrike/$b"
done
cp "$CLI/cstrike/config.cfg" "$LAB/cstrike/config.cfg"

# Corrupt dmodel 0 headnodes inside the valid models lump.
python3 - "$CLI/maps/de_inferno.bsp" "$LAB/cstrike/maps/corrupt.bsp" <<'PY'
import struct, sys
data = bytearray(open(sys.argv[1], 'rb').read())
# header: int version; 15 lumps of {int fileofs; int filelen}
models_ofs, models_len = struct.unpack_from('<ii', data, 4 + 14 * 8)
assert models_len // 64 > 0, "no models in this BSP"
# dmodel: mins[3] maxs[3] origin[3] floats, then headnode[4] ints at +36
struct.pack_into('<4i', data, models_ofs + 36,
                 0x7ffffff, 0x7ffffff, 0x7ffffff, 0x7ffffff)
open(sys.argv[2], 'wb').write(data)
PY

# Run with the crash handler off, bounded by an alarm.
cd "$LAB"
perl -e 'alarm 30; exec @ARGV' ./xash3d -game cstrike -console -noch +map corrupt > corrupt.log 2>&1
echo "exit=$?   # 138 = SIGBUS"
cd -
```

Then read the report:

```bash
sleep 5
IPS=$(ls -t ~/Library/Logs/DiagnosticReports/xash3d-*.ips | head -1)
echo "$IPS"
python3 - "$IPS" <<'PY'
import json,sys
hdr,body=open(sys.argv[1]).read().split('\n',1)
d=json.loads(body)
print(d['exception'])
for f in d['threads'][d['faultingThread']]['frames'][:9]:
    print(f.get('imageIndex'), f.get('imageOffset'), f.get('symbol'), f.get('symbolLocation'))
PY
```

Captured result, `xash3d-2026-12-06-225220.ips`:

```
exception: EXC_BAD_ACCESS, signal SIGBUS
subtype: KERN_PROTECTION_FAILURE at 0x0000007591588024

faulting thread 0 (queue com.apple.main-thread):
  1  261388  CountClipNodes16_r   +60
  1  252744  Mod_LoadBmodelLumps  +21484
  1  274688  Mod_LoadModel        +544
  1  275896  Mod_LoadWorld        +416
  1  541520  SV_SpawnServer       +2052
  1  122500  COM_Frame            +712
  1  109608  Host_Main            +32676
  0  1676    main                 +236
```

`CountClipNodes16_r` walked a corrupted clipnode tree produced by the patched
model headnode. `Mod_LoadBmodelLumps` is the brush-model loader, so the loader
frame is present and the claim "map parsing is a memory-safety surface" moves
from `[INFERRED]` to `[VERIFIED]` for this build.

What this does not prove: that a *remote* server can deliver such a map to a
normal client without local file placement, and that the browser client shares
the flaw. Both are `[TODO]`. The lab reproduces the parser behavior, which is
the part that matters for the surface map.

## Verification recipes

```bash
# 1. Crash recipe above, then assert the loader frame is in the report.
IPS=$(ls -t ~/Library/Logs/DiagnosticReports/xash3d-*.ips | head -1)
grep -q 'Mod_LoadBmodelLumps' "$IPS" && echo loader-frame-present

# 2. Truncation is rejected, not crashing (uses the lab from the recipe).
head -c 5120 mac/client/maps/de_inferno.bsp > tmp/crashlab/cstrike/maps/truncated.bsp
(cd tmp/crashlab && perl -e 'alarm 30; exec @ARGV' ./xash3d -game cstrike -console \
   +map truncated +quit 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep 'invalid or not supported')

# 3. lldb attach works.
cd mac/client
./xash3d -game cstrike -console -nowriteconfig +map de_inferno >/dev/null 2>&1 &
PID=$!
sleep 6
lldb -b -o 'bt 4' -o detach -p "$PID" 2>&1 | grep -E 'frame #0|Detached'
kill "$PID"
cd -

# 4. Engine log file path.
cd mac/client
./xash3d -game cstrike -console -nowriteconfig +log on +echo probe +quit >/dev/null 2>&1
ls -t cstrike/logs/L*.log | head -1
cd -

# 5. Terminal log path exists.
grep -n 'CS_CONSOLE\|tmp/xash.log' mac/client/play.sh
```
