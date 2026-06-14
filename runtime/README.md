# Serene Runtime
The Serene runtime is a static library linked into code produced by a Serene
compiler. It provides the runtime facilities that a program needs, such as the in-memory object model
(values, symbols, namespaces), the persistent data structures, the cooperative fiber scheduler,
a memory manager, the FFI subsystem, and a JIT engine among other things.

While the runtime is meant to be used with Serene, nothing stops you from using it with other
compilers or even generic programs (for example, I used the runtime with my wayland compositor).

## How to build the runtime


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

## Memory, FFI, and JIT

- `mm/interface.h` — the block-based memory-manager interface; the default
  provider is in `rt/mm/default.c`.
- `abi.h` — calling into C (`srn_apply_c`, `srn_call_cprimitive`).
- `jit/jit.h` — JIT entry points (`srn_jit_init`).


# TODOs
- Fix the comments to be in markdown
- Make the compiler warn/errors more strict
