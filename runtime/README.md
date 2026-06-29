# Serene Runtime
The Serene runtime is a static library linked into code produced by a Serene
compiler. It provides the runtime facilities that a program needs, such as the in-memory object model
(values, symbols, namespaces), the persistent data structures, the cooperative fiber scheduler,
a memory manager, the FFI subsystem, and a JIT engine among other things.

While the runtime is meant to be used with Serene, nothing stops you from using it with other
compilers or even generic programs (for example, I used the runtime with my wayland compositor).


## How to build the runtime

The runtime builds with [Meson](https://mesonbuild.com) and a C23 compiler
(Clang or GCC). A Nix flake pins every dependency, so the easiest path is:

```sh
# Run these from the repository root.
nix build '.#runtime'          # build the standalone runtime as a Nix package
# or, to hack on it:
nix develop                    # a shell with the toolchain + deps
meson setup build runtime      # build dir 'build', source dir 'runtime'
meson compile -C build
```

Without Nix you need, a C23 toolchain with the following dependencies:

- pthreads (on Posix)
- LLVM 22 (if you DO NOT want the standalone build)


### Serene build vs Standalone build

The `with-serene` feature (enabled by default) controls the Serene language
layer: the value model, ABI, namespaces and keywords, and the JIT (and with it
the LLVM dependency).

```sh
# full runtime (default): generic layer + Serene layer + LLVM
meson setup build runtime

# substrate only: memory manager, fibers, data structures. No value model, no LLVM.
meson setup build runtime -Dwith-serene=disabled
```

### Install

```sh
meson setup build runtime --prefix=/usr/local   # add -Dwith-serene=disabled for generic layer only
meson install -C build                          # sudo for a system prefix
```

This installs the static library, the public headers under
`$prefix/include/serene/`, and a `serene.runtime.pc` pkg-config file.


## Using the runtime in your project

Find the runtime through **pkg-config**. The `serene.runtime.pc` file carries the
include path, the transitive libraries, and the right `-DSRN_WITH_SERENE` define
so your code sees the same struct layout the library was built with. The public
headers use C23 attributes, so compile your code as C23.

A minimal program that runs one fiber (works against a substrate-only build):

```c
#include <stdio.h>

#include <serene/runtime.h>

static int ok;  // a fiber result must be non-null

static srn_fiber_result_t say_hello(srn_context_t *ctx, void *arg) {
  (void)ctx;
  (void)arg;
  printf("hello from a fiber\n");
  return &ok;
}

int main(void) {
  srn_mm_t *mm           = srn_mm_init();
  srn_engine_t *engine   = srn_engine_make(mm);
  srn_context_t *ctx     = srn_context_make(engine);
  srn_scheduler_t *sched = engine->scheduler;

  (void)srn_fiber_make(ctx, sched, say_hello, NULL, 0);
  srn_sched_run(sched, 1);

  srn_engine_shutdown(engine);  // tears down the scheduler before the context
  srn_context_release(ctx);
  srn_mm_shutdown(mm);
}
```

Build it with whatever compiler you use:

```sh
cc -std=c23 $(pkg-config --cflags serene.runtime) hello.c \
   $(pkg-config --libs serene.runtime) -o hello
```

Ready-to-copy templates for **Make**, **Meson**, and **CMake** live in
[`examples/usage/`](examples/usage/), and runnable fiber demos in
[`examples/fibers/`](examples/fibers/) (configure the runtime with
`-Dwith-examples=enabled` to build them).

## License

The runtime **library** — the sources compiled into `libserene.runtime` and the
public headers under `serene/` — is licensed under the [GNU LGPL v3](https://www.gnu.org/licenses/lgpl-3.0.html), so you
can link it into programs under other licenses. The runtime's tests, examples,
and build tooling, and the rest of the Serene project, are under the **GNU GPL
v3**. Each file states its license in its header; the full texts are in
[`LICENSE`](LICENSE).

## Browse the API

- <a href="globals_func.html"><b>Functions</b></a> — a flat, alphabetical index of every runtime function. Most of the API is free functions (`srn_*`), so this is usually the fastest way in.
- <a href="annotated.html"><b>Data Structures</b></a> — every `struct`, `union`, `enum`, and `typedef`.
- <a href="files.html"><b>Files</b></a> — browse by header. Public headers live under `serene/rt/`; the `serene`, `rt`, and `jit` folders expand to the full tree.

## Core object model

- `engine.h` — `srn_engine_t`, the long-lived compiler state: object-id counter,
  memory manager, scheduler, namespaces, and interned keywords.
- `context.h` — `srn_context_t`, an allocation and lookup scope
  (`srn_context_make`, `srn_allocate`).
- `core.h` — `srn_value_t` and the metadata, syntax, and error variants that
  describe every Serene value.
- `namespaces.h` — `srn_namespace_t`, the unit of code organisation.
- `symbols.h`, `keywords.h` — interned symbols and keywords.
- `strings.h` — `srn_string_t`, length-prefixed strings.
- `protocols.h` — value-level equality and hashing (`srn_value_eq`,
  `srn_value_hash`).

## Persistent data structures

- `lists.h`, `core/lists.h` — cons lists and pairs.
- `seqs.h` (backed by `impl/seq.h`) — the vector-trie sequence.
- `maps.h` (backed by `impl/hashmap.h`) — the hash-array-mapped-trie map.

## Concurrency: fibers

- `fiber.h` — stackful, cooperative fibers that `yield`, `suspend`, or finish
  (`srn_fiber_make`, `srn_fiber_yield`, `srn_fiber_suspend`).
- The M:N, work-stealing scheduler lives in `rt/fiber/scheduler.c`, with the
  per-OS-thread worker in `fiber/thread.h` and the context switch under
  `rt/fiber/arch/`.

## Asynchronous IO: the reactor

- `reactor.h` — the IO reactor: one completion-based engine (an io_uring-style
  submit/complete contract) running on its own dedicated OS thread. Each worker
  talks to it over a channel -- a submission/completion SPSC ring pair -- and the
  reactor owns the rings. Platform backends realise the contract: **epoll** on
  Linux today, with io_uring/kqueue/IOCP planned.
- `fiber/io.h` — the fiber-facing IO calls (`srn_fiber_read`, `srn_fiber_write`).
  They read like blocking calls but suspend only the calling fiber; its worker
  keeps running other fibers, and the fiber resumes with the result once the
  reactor finishes the operation. The `fd` must be non-blocking and pollable
  (sockets, pipes, eventfd, ...).
- Internals: the backend vtable in `rt/reactor/backend.h` and the epoll backend
  in `rt/reactor/backend/epoll.c`; the reactor core (channels, the reactor
  thread, the dispatch loop) in `rt/reactor/reactor.c`; and the fiber-to-reactor
  bridge (submit-on-park, completion -> wake) in `rt/fiber/io.c`.
- In progress: a timer subsystem (`srn_fiber_sleep`) and a thread-pool offload
  for regular-file IO, which epoll cannot poll.

## Memory, FFI, and JIT

- `mm/interface.h` — the block-based memory-manager interface; the default
  provider is in `rt/mm/default.c`.
- `abi.h` — calling into C (`srn_apply_c`, `srn_call_cprimitive`).
- `jit/jit.h` — JIT entry points (`srn_jit_init`).


# TODOs
- Fix the comments to be in markdown
- Make the compiler warn/errors more strict
