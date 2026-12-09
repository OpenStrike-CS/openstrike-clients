# The Windows target

Route chosen: **mingw-w64 cross-compile from Linux** (not MSVC), so CI builds
it with the same container pattern as the Linux target and needs no Windows
runner. `targets/windows/Dockerfile` is the mingw toolchain image;
`targets/windows/build.sh` is the 8-step driver (engine via waf, client via
cmake, assemble, bundle SDL2 + mingw runtime DLLs, play.bat, PE gates).

Status: **written, not yet built.** This is the first Windows build in the
project, ported from the Linux/macOS drivers and the engine's documented mingw
cross path. The first lab run is expected to adjust:

- **SDL2 pin.** `Dockerfile` downloads `SDL2-devel-<ver>-mingw.tar.gz` but ships
  with `SDL2_SHA256` empty on purpose (a guessed hash would fail every build and
  hide the real one). First run: record the tarball's sha256 and build with
  `--build-arg SDL2_SHA256=<sha>`, then commit it into the Dockerfile and PINS.
- **Engine waf flags.** The driver hands waf the mingw toolchain through
  `CC/CXX/WINRC` + `-8`. If FWGS waf wants an explicit `--sdl2=<prefix>` or an
  `--enable-*` for the Windows target, that is the one line to add in step 2.
- **Output names.** The gates expect `xash.exe` and `cstrike/cl_dlls/client*.dll`;
  if FWGS names the Windows binary or places `menu.dll` differently, adjust the
  step-7 gates to match what step 2/3 actually produced.

Everything else (patches, content fetch, assemble, strip, checksum) is shared
with the other targets and should need no Windows-specific change.
