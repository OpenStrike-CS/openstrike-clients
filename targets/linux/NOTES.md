# The Linux target

Not written yet. Two ways in, and both should work:

- **Native**, on a Linux machine: waf for the engine, cmake for the
  client, same as macOS.
- **In a container**, from any machine. On Apple Silicon this means
  `linux/arm64`, and on an x86 host `linux/amd64`. The container path
  is the one CI uses, because it is the one that is reproducible.

Pin the base image by digest, not by tag. A tag is a moving target
and defeats the point of pinning everything else.
