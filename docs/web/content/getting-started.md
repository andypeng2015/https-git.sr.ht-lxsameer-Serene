+++
title = "Getting started"
description = "Set up a Serene development environment and build the compiler and runtime."
template = "page.html"
+++

The only dependency you need is [Nix](https://nixos.org/download/). It provides a
reproducible environment with every tool the project needs.

## Development shell

We recommend [direnv](https://direnv.net/) with
[nix-direnv](https://github.com/nix-community/nix-direnv). Otherwise, drop into a
shell with all dependencies set up:

```bash
nix develop
```

## Build the compiler

The stage-0 compiler `lscz2` is written in Idris2. From inside `lscz2/`:

```bash
# Typecheck the library (fastest check)
idris2 --typecheck lscz.ipkg

# Build and run the test suite
idris2 --build tests.ipkg
./build/exec/lscz-tests
```

## Build the runtime

The runtime is a C/C++ project built with Meson:

```bash
nix build .#runtime
```

## Next steps

- Read the [language report](/serene-report.pdf) for the full specification.
- Browse the [runtime API](/runtime/) reference.
- Explore the [references](/references/) for background reading.
