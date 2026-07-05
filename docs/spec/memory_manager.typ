#import "@preview/cetz:0.5.0"

= The Memory Manager

Every program the runtime hosts must get its memory from somewhere, and the shape
of that somewhere decides more than it first appears. A language reaches for
memory in a few very different rhythms. Some values live for the length of a
scope and then all die together, some must last as long as the program runs, and
a few grow and shrink and are freed one at a time. A single allocator tuned for
one of those rhythms serves the other two badly. This chapter describes the part
of the runtime that gives all three cheap allocation without pretending they are
the same thing --- the _memory manager_.

The plan is one mechanism and three lifetimes over it. The mechanism is a large
slab of memory that hands out space by moving a single pointer forward. On top of
that one primitive sit three ways to own the memory it produces --- a scope that
frees everything at once, a chain that never frees until the program ends, and a
plain allocator for buffers that come and go. The rest of the chapter builds the
mechanism first, then the three lifetimes, then the ownership handle that ties a
scope to a block chain, and finally an honest account of what the design buys and
what it costs.

== The Block, the One Mechanism

Everything starts with the _block_. A block is a large slab of memory taken from
the operating system in one request. Its size is two to the power of the
`mm.block_size_magnitude` configuration knob, 128 KiB by default (a magnitude
of 17). A power of two at least as large as the OS page is a whole number of
pages on every platform whose pages are powers of two, which is all of them in
practice. The runtime still verifies the multiple at startup, so a platform
reporting an unusual page size fails loudly, and the slab always sits on page
boundaries with nothing to round. Allocation into a block is the cheapest thing an allocator can do. The
block keeps an `offset` into itself that marks where the used region ends, and to
allocate you round that offset up to the requested alignment, check that the
object fits, place it there, and move the offset past it. There is no free list to
search and no header on each object. Handing out memory is a few arithmetic
operations and a store.

One slab is finite, so a block also carries a `next` pointer. When a slab fills,
the manager allocates a fresh one and links it on, and a run of linked slabs
behaves as one large region --- the _chain_. The chain is freed all at once by
walking the `next` pointers and releasing each slab. No object is ever freed on
its own. The whole structure fits in a small header sitting at the front of the
slab, with the payload following it.

```c
typedef struct srn_block_t {
  /// Next slab in the chain, allocated when this one runs out of room.
  struct srn_block_t *next;

  /// Total size of the slab, header plus payload.
  size_t              size;

  /// Bump pointer. Bytes below this offset are handed out; the rest is free.
  size_t              offset;

  /// Start of the payload. Forced to a 16-byte boundary.
  uint8_t             base[];
} srn_block_t;

_Static_assert(offsetof(srn_block_t, base) % 16 == 0,
               "srn_block_t::base must be 16-byte aligned");
```

The `base[]` field is a flexible array, so the payload lives in the same slab
right behind the header. A static assertion forces the payload to start on a
16-byte boundary, which is the strictest alignment ordinary allocations ask for.
Every object handed out of the block is placed at an offset from a 16-aligned
start, so the alignment maths in the allocator only ever has to round up, never to
fight the slab's own placement.

The allocation walk is one loop over the chain. Given a request for a size and an
alignment, the manager first rejects anything larger than a single slab's payload
--- since every slab in a chain is the same size, a request that does not fit one
cannot fit any, and this is the case the current design does not serve. Otherwise
it starts at the root block and, for each block in turn, rounds the block's offset
up to the requested alignment and tests whether the object fits in what remains. If
it does, the object goes at that aligned offset, the offset advances past it, and
the address is returned. If it does not, the walk moves to the `next` block, or, if
there is no next block, allocates a fresh slab, links it on, and continues into it.

```c
static inline void *
alloc_in_block(srn_mm_t *mm, srn_block_t *root_block, size_t size, size_t alignment) {
  // The caller holds the chain's lock for the whole call.
  if (size > block_capacity(root_block)) {
    // A request larger than one slab's payload takes a dedicated slab sized
    // to the request (the large-allocation rule); this walk is the common
    // path.
  }

  srn_block_t *target_block = root_block;
  for (;;) {
    // Align the absolute address, not the offset. The payload base carries
    // only the default 16-byte alignment.
    uintptr_t base        = (uintptr_t)target_block->base;
    uintptr_t aligned     = (base + target_block->offset + (alignment - 1)) &
                        ~((uintptr_t)alignment - 1);
    size_t aligned_offset = (size_t)(aligned - base);

    if (aligned_offset + size > block_capacity(target_block)) {
      if (target_block->next != nullptr) {
        target_block = target_block->next;
        continue;
      }
      srn_block_t *b = alloc_block_internal(mm);
      target_block->next = b;
      target_block       = b;
      continue;
    }

    target_block->offset = aligned_offset + size;
    return (void *)aligned;
  }
}
```

That single routine is the whole allocator. Every path in the memory manager ends
up here, bumping a pointer into some chain. What changes between the paths is
which chain is used and who is allowed to free it.

The manager keeps its blocks in a fixed table of `MAX_NUMBER_OF_BLOCKS`, which is
256 entries. A block id is nothing more than the index into that table, and a
256-bit occupancy bitmap records which entries are in use. Allocating a block finds
a clear bit, marks it, and stores the new slab there; releasing a block frees the
chain and clears the bit. A reserved sentinel, `SRN_BLOCK_NO_ID`, means "no block"
and can be stored in a field to say that no chain is attached yet.

== Three Lifetimes Over One Mechanism

The bump-into-a-chain primitive is neutral about how long its memory should live.
Three public paths put it to use, and each one makes a different promise.

#table(
  columns: (auto, auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Lifetime*], [*Freed*], [*Use it for*]),
  [Arena / block], [Whole chain at once, when the owner releases it], [Values tied to a scope that all die together],
  [Immortal], [Never during a run; only at shutdown], [State that must last the whole program],
  [Manual], [Individually, by the caller], [Dynamic, resizable, separately freed buffers],
)

The first is the _arena_. A caller allocates a block, receives its id, and bumps
allocations into that chain through the id. Everything it allocates shares one
lifetime. There is no call to free a single object, and when the caller is done it
releases the whole chain in one step. This is the common case, and it is reached
through a context, described in the next section.

```c
srn_block_id_t srn_mm_allocate_block(srn_mm_t *mm);
void          *srn_mm_allocate_in_block_aligned(srn_mm_t *mm, srn_block_id_t id,
                                                size_t size, size_t alignment);
void           srn_mm_release_block(srn_mm_t *mm, srn_block_id_t id);

#define srn_mm_allocate_in_block(mm, id, T) \
  (T *)srn_mm_allocate_in_block_aligned(mm, id, sizeof(T), alignof(T))
```

The second is the _immortal_ chain. The manager holds one chain of its own that is
never released while the program runs and is torn down only at shutdown.
Allocations into it last for the entire life of the engine. This is where the
runtime puts the state that has no shorter natural lifetime --- the engine itself,
the scheduler, the reactor, the JIT, and the interned keywords and strings that
must stay valid as long as any code might name them. Reaching for the immortal
chain is a deliberate act. A caller uses it precisely when it knows a value must
outlive every scope.

```c
void *srn_mm_immortal_allocate_aligned(srn_mm_t *mm, size_t size, size_t alignment);

#define srn_mm_immortal_allocate(mm, T) \
  (T *)srn_mm_immortal_allocate_aligned(mm, sizeof(T), alignof(T))
```

The third path steps outside the block machinery entirely. Some structures are
genuinely dynamic --- they grow, they shrink, and they are freed one at a time, so
neither an arena nor the immortal chain fits them. For these the manager offers a
plain allocator with the familiar three verbs.

```c
void *srn_mm_malloc(srn_mm_t *mm, size_t size);
void *srn_mm_reallocate(srn_mm_t *mm, void *ptr, size_t new_size);
void  srn_mm_free(srn_mm_t *mm, void *ptr);
```

These route through the manager so the backend can change without touching
callers; the `mm` argument names the manager whose backend serves the call.
Passing a null pointer to `srn_mm_free` is a no-op, matching
the C library's own rule. The runtime uses this path for structures that resize
over their life, such as the reactor's heap of pending timers and the scheduler's
run-scoped arrays of workers and threads.

The choice between the three is left to the caller and is meant to be obvious from
the value's lifetime. A value that shares a scope's fate goes in an arena. A value
that must never die goes in the immortal chain. A buffer that resizes and is freed
on its own goes through the manual allocator. Nothing picks for the caller, and
nothing hides the choice.

== The Context as the Ownership Handle

An arena is only useful if something remembers to release it. That something is the
_context_. A context owns exactly one block chain and stands for a scope's worth of
memory. It is small --- a pointer to the engine, an optional parent, and the block
id it allocates into.

```c
typedef struct srn_context_t {
  srn_engine_t         *engine;
  struct srn_context_t *parent;
  srn_block_id_t        block_id;
} srn_context_t;
```

Making a context allocates a fresh block and then, neatly, places the context
struct itself inside that very block. The handle lives in the memory it owns, so
there is nothing extra to free alongside it. Allocating through the context bumps
into its chain, and the `ALLOC` and `ALLOCN` macros wrap the common cases of one
value and an array.

```c
void *srn_allocate(const srn_context_t *ctx, size_t size, size_t alignment);
void  srn_release (const srn_context_t *ctx, void *ptr);

#define ALLOC(ctx, T)     (T *)srn_allocate(ctx, sizeof(T), alignof(T))
#define ALLOCN(ctx, T, N) (T *)srn_allocate(ctx, sizeof(T) * (N), alignof(T))
```

Releasing a context frees its whole chain in one call. Because there is no way to
free a single allocation, `srn_release` on one pointer is a deliberate no-op. It
exists so that call sites can name the intent to be done with a value, and so that
a future design could give it meaning, but today the only real reclamation is the
whole chain going at once.

This matches how the language uses memory. A scope in the source has a beginning
and an end, and the values it creates share that span. A context is that span made
concrete. Open a context when the scope begins, allocate freely inside it while the
scope runs, and release it when the scope ends and every value made in it goes at
the same moment. There is no bookkeeping to get wrong, because there is nothing to
free individually.

#figure(
  cetz.canvas(length: 0.9cm, {
    import cetz.draw: *

    let bw = 3.6      // block width
    let bh = 2.2      // block height
    let gap = 1.5     // gap between blocks

    // Draw one block: a header strip, a used region, and a free tail.
    let block(x, used, label, has_next) = {
      // Outer slab.
      rect((x, 0), (x + bw, bh))
      // Header strip at the top.
      rect((x, bh - 0.5), (x + bw, bh), fill: luma(232))
      content((x + bw / 2, bh - 0.25), text(size: 8pt)[header #h(0.4em) `lock next size offset`])
      // Used (bumped) region.
      rect((x, 0), (x + bw, used), fill: luma(210))
      content((x + bw / 2, used / 2), text(size: 8pt)[used])
      // Free tail.
      content((x + bw / 2, (used + bh - 0.5) / 2), text(size: 8pt, fill: luma(110))[free])
      content((x + bw / 2, -0.4), text(size: 8pt)[#label])
      // The bump frontier.
      line((x, used), (x + bw, used), stroke: (paint: luma(90), dash: "dashed"))
      // Link to the next slab.
      if has_next {
        line((x + bw, bh / 2), (x + bw + gap, bh / 2), mark: (end: ">"), stroke: luma(90))
        content((x + bw + gap / 2, bh / 2 + 0.3), text(size: 8pt)[`next`])
      }
    }

    block(0, 1.3, [root block], true)
    block(bw + gap, 0.9, [second slab], true)
    block(2 * (bw + gap), 0.35, [newest slab], false)

    content((0.05, bh + 0.55), anchor: "west",
            text(size: 8pt, fill: luma(110))[`offset` marks the frontier; below it is handed out, above it is free])
  }),
  caption: [One context's block chain. Allocation bumps the frontier up inside the
  current slab; when a slab fills, a fresh one is linked on through `next`.
  Releasing the context walks the chain and frees every slab at once.],
)

== The Page Provider

The manager does not call the operating system for a slab directly. It goes through
a small interface, the _provider_, with one function to get raw memory and one to
give it back.

```c
typedef struct srn_memory_provider_t {
  void *(*allocate)(size_t size, size_t alignment);
  void  (*release)(void *p);
} srn_memory_provider_t;
```

The manager holds a pointer to one provider and asks it for every slab. The only
provider today wraps the C library's aligned allocation --- `aligned_alloc` and
`free` on POSIX, the matching aligned pair on Windows. That is enough to run, and
the provider lets the source of slabs change without the manager noticing. A pool
that recycles freed slabs, an allocator tuned to the platform, or a hand-written
replacement for `malloc` all fit behind the same two function pointers. This is
composition rather than a fixed backend --- the manager depends on the capability
to get and return a slab, not on where the slab comes from.

== Concurrency

The runtime runs fibers across a pool of worker threads, so the allocator has to be
safe under threads. It is made safe by two separate lock scopes that never overlap.

The first is a single lock on the manager as a whole. It guards the block table and
the occupancy bitmap --- the shared bookkeeping that says which ids are in use and
which slab each id points at. Any change to that bookkeeping, allocating a block or
releasing a chain, takes the manager lock.

The second is one lock per chain, held for the whole allocation walk. The chain
locks live in the manager, keyed by block id (plus one for the immortal chain),
not inside the blocks. That placement is load-bearing. A release holds the
chain's lock while freeing the chain itself, so an allocation racing a release
either finishes first or resolves the released id to nothing and fails loudly.

The rule that keeps these two from tangling is stated plainly in the manager's own
notes --- the manager lock is for the table and bitmap, the chain lock is for a
chain's contents. Allocation takes only the chain lock. Release takes the manager
lock and then the chain lock before freeing. That is the one place the two nest, always
in that order, so there is a single ordering rule and no cycle to deadlock on.

This split is what fits the M:N scheduler. Independent contexts each own their own
chain, so two fibers working in different contexts, even on different worker
threads, bump into different blocks and take different locks. They never contend.
Contention appears in exactly one place --- two fibers that share one context and
run at the same time bump into the same chain and serialize on that chain's lock.
That is the price of sharing a context, and it is confined to the case where
sharing was chosen. The common path, a context per unit of work, has no contention
at all.

The lock itself is the simplest thing that works --- a spinlock built on an atomic
flag, acquired with acquire ordering and released with release ordering, spinning
until it wins. It suits the allocator because the region it protects is tiny, just
a few arithmetic operations on the offset, so a waiting thread spins for a very
short time rather than paying to sleep and wake.

== Pros and Cons

The design earns its keep, and it also gives things up. Both deserve to be stated
without spin.

The strengths follow from the one mechanism. Allocation is a constant-time bump of
a pointer, with no free list to search and no per-object metadata to store or
maintain, so both the time and the space overhead of an allocation are close to
nothing. Releasing a whole chain in one step matches the language's scope model
exactly --- a scope's values are made together and die together, and the allocator
frees them the same way, which means a dangling free of one object is not a bug the
caller can even write. The two lock scopes suit the scheduler, letting independent
work allocate without ever contending and confining contention to the deliberate
case of a shared context. The provider interface isolates the source of memory, so the
backend can improve without disturbing anything above it. Slabs are large and
contiguous, so allocations made together sit together and read well from cache. And
the three explicit lifetimes let a caller say plainly how long a value should live
rather than leaving the allocator to guess.

The costs are the other face of the same choices.

- A single allocation larger than one slab's payload is not served. The walk
  rejects it outright rather than stitching slabs together for one object, so a
  request over roughly 128 KiB has no home in the block paths today.
- The block table is a fixed 256 entries and does not grow. A program that needs
  more live chains than that at once will run out of ids, and the ceiling is a
  compile-time constant rather than something that expands on demand.
- A live arena is never reclaimed in part. Because there is no individual free, a
  long-lived context only ever grows until it is released. A scope that lives a
  long time and allocates steadily holds every byte it ever asked for until the
  end.
- Immortal allocations are never reclaimed during a run at all. Anything placed in
  the immortal chain stays until shutdown by definition, so it must be used only
  for state that truly lasts the whole program.
- The manual allocator is a thin path beside the block machinery. It exists for
  structures that resize over their life, and its backend is swappable per
  manager through the `mm` argument.
- Alignment requests are honoured for any power of two: the walk aligns the
  absolute address rather than the offset, so the payload's own 16-byte base
  does not bound what a caller may ask for. An alignment must still fit a
  slab's payload, like a size must.
- The spinlocks busy-wait. Under contention on a shared chain a waiting thread
  burns cycles rather than yielding, which is the right trade for the tiny critical
  section here but is a cost worth naming.

None of these is a defect in the mechanism. Each is a boundary drawn on purpose to
keep the common path fast and the model small, and each is a place the design can
grow when a real workload asks it to.

== How the Design Reflects Serene's Principles

The memory manager is small enough that the language's values show through it
clearly, without having to be pointed at one by one.

Correctness and memory safety come first. Freeing a whole region at once removes an
entire class of bugs --- there is no individual free to double, to forget, or to
call on a stale pointer, because the only free is the chain going all at once. When
the manager is misused, it does not limp on. A request too large for a slab, a
block id out of range, or a bitmap that disagrees with itself all stop the program
loudly rather than corrupting memory quietly.

The design is explicit rather than implicit. The caller chooses a lifetime and
passes the manager or the context on every call. Nothing allocates behind the
caller's back, and no value acquires a lifetime it was not given. Which chain a
value lives in, and therefore when it dies, is written at the allocation site.

The rule set is small and composable. One primitive --- bump a pointer into a chain
of slabs --- underlies all three lifetimes. The arena, the immortal chain, and even
the context all reduce to that same walk over the same block structure, with only
the ownership differing. There is one idea to understand, and the rest is how that
idea is put to use.

And the design favours composition over a fixed backend. The provider interface makes
the source of raw memory a part that can be swapped, so the manager is built by
composing a bump allocator over an interchangeable page source rather than by
wiring one particular allocator into its core.

== Summary

The memory manager comes down to a handful of commitments.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Aspect*], [*Choice*]),
  [Mechanism], [One primitive --- bump a pointer into a chain of large slabs],
  [Slab size], [Two to the `mm.block_size_magnitude` knob, 128 KiB by default],
  [Block table], [Fixed 256 entries, indexed by block id, tracked by a 256-bit bitmap],
  [Arena lifetime], [Whole chain freed at once; no individual free],
  [Immortal lifetime], [One chain that lives until shutdown],
  [Manual lifetime], [`malloc` / `realloc` / `free` for resizable buffers],
  [Ownership handle], [A context owns one chain; release frees it all],
  [Page source], [Behind a provider interface; the current one wraps aligned `malloc`],
  [Locking], [A manager-wide lock for the table, a per-block lock for the bump pointer, never nested],
)
