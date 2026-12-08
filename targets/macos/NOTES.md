# The macOS target

Not written yet. What it has to do, from the working build in the
monorepo this repo was split out of:

1. Build the engine from `src/engine-native` with waf, for arm64.
2. Build the client from `src/client` with cmake, Release.
3. Assemble a runnable tree: the engine binary, the side dylibs, and
   a `cstrike/` populated by `scripts/fetch-content.sh`.
4. Codesign ad-hoc, or Gatekeeper refuses the dylibs on first run.

The assemble step is the fiddly one: the engine looks for its modules
by a path that differs from where cmake leaves them, so they are
copied rather than linked.
