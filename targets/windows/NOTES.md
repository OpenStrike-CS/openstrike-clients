# The Windows target

Not written yet, and unlike macOS and Linux there is no working build
to port: this one is new.

Two plausible routes:

- **MSVC**, on Windows, which is what upstream cs16-client expects
  and the better-supported path.
- **mingw-w64**, cross-compiled from Linux, which would let CI build
  it without a Windows runner.

Deciding between them is the first task, not an implementation
detail: it determines whether the release workflow needs a Windows
runner at all.
