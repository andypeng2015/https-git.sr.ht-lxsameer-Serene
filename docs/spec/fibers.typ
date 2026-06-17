#import "@preview/cetz:0.5.0"

= Fibers
#quote(attribution: [Edsger W. Dijkstra])[
  The art of programming is the art of organising complexity, of mastering
  multitude and avoiding its bastard chaos as effectively as possible.
]

A language that intends to talk to the world must, sooner or later, learn to
wait. A program reads from a socket that has nothing to say yet; it asks a disk
for bytes that have not arrived; it sleeps until a timer fires. The honest
question is what the rest of the program does in the meantime. The answer that
runs through this part of the report is that it does other work --- that waiting
is not a wall the whole process slams into, but a single thread of computation
stepping aside so its neighbours can run. This chapter describes the substrate
that makes stepping aside possible: _fibers_.

A fiber is a unit of execution that the runtime, rather than the operating
system, schedules. It can be paused in the middle of a deep call chain and
resumed later exactly where it stopped, with every local variable and every
pending return intact. Many fibers live inside a single operating-system thread
and take turns cooperatively. Nothing here is novel in the abstract --- green
threads, coroutines, and goroutines are cousins of the same idea --- but the
shape this idea takes in Serene is forced by Serene's own commitments, and that
is what makes the design worth writing down carefully. We have no garbage
collector, no stack maps, and a runtime that must host code the compiler never
saw: hand-written C, foreign libraries, and machine code the JIT emits at run
time. Every decision in this chapter falls out of taking those constraints
seriously, and where one of Serene's guiding principles does the deciding, I
will name it as we go.

This is a chapter about the C-level machinery. How fibers eventually surface in
the Serene language --- the `IO` type, `Future`, `async-race`, and friends --- is
the subject of the _Effects and I/O_ chapter, and we will only point at it here.
What follows is the engine room: how a stack is conjured, how the processor is
handed from one fiber to another, and how all of this stays safe when the ground
beneath it is raw memory and bare registers.

== Why a Fiber Needs Its Own Stack

To pause a computation and resume it later, you must preserve everything it was
in the middle of doing. On a conventional machine, "everything it was in the
middle of doing" lives on the stack: the chain of call frames, each holding the
caller's saved registers, its locals, and the address to return to. A fiber that
suspends three calls deep into a parser, which is itself ten calls deep into the
evaluator, must keep that entire tower of frames standing. When it resumes, the
processor has to find the tower exactly as it was left --- same frame pointers,
same locals, same return addresses --- and simply carry on.

So a fiber _is_, in a precise sense, a call chain frozen in place. And a frozen
call chain cannot share its memory with anyone. Fiber A's suspended frames
occupy a definite span of addresses, say `[base_A .. sp_A]`; if a second fiber
started laying down its own frames in the same span, it would write straight over
A's saved state, and A could never wake correctly. The conclusion is
unavoidable: each fiber must own a _distinct_ region of memory to use as its
stack. This is the single fact from which most of the chapter follows. It is also
the fact that names the model.

We call this the _stackful_ model, because each fiber carries a real machine
stack. Its alternative is the _stackless_ model, in which the compiler rewrites
every function that might suspend into a heap-allocated state machine, so that
suspension means returning from the function with its progress recorded in an
object rather than freezing a live stack. Stackless coroutines are elegant and
cheap when they apply, but they apply only to code the compiler rewrote. They
"colour" every function in the call chain: a function that may suspend can only be
called by another that may suspend, and the property propagates outward until it
reaches a boundary the compiler does not control. Serene's runtime is built
entirely of such boundaries. The evaluator will hand control to JIT-produced
machine code; that code will call into hand-written C in the runtime; that C will
call out through the FFI into a foreign library; and any of those frames might be
on the stack when a fiber decides to wait. A stackful fiber suspends all of them
identically, because suspending is a property of the _stack_, not of the
_functions_ that built it. It asks for zero cooperation from the compiler, and so
it works for code the compiler never compiled. This is _composition over
inheritance_ at its most literal: the fiber composes with foreign code as it
finds it, rather than demanding that foreign code be rebuilt in the fiber's image.
That universality is exactly what a language with a JIT and an FFI needs, and it
is why Serene is stackful.

The price of carrying a real stack is that switching between fibers means
switching stacks, which we pay for in the next section but one. First we have to
confront a harder question: how big should that stack be, and what happens when it
is not big enough?

== Why the Stack Cannot Grow

The operating system gives a thread a stack that appears to grow on demand; one
might hope a fiber's stack could do the same. It cannot, and understanding why is
worth the detour, because the impossibility is what drives the rest of the design.

There are only two ways to grow a stack, and Serene can use neither.

The first is to _grow by moving_: when the stack fills, allocate a larger region,
copy the old contents across, and continue there. The fatal difficulty is that a
stack is saturated with pointers _into itself_. Frame-base pointers chain one
frame to the next; the address of a local is taken and passed to a callee; an
`alloca` buffer lives at a computed offset; return addresses point back into the
caller's frame. Move the stack and every one of those pointers is now wrong. To
fix them you must know, at the moment of the move, precisely which words on the
stack are pointers-into-the-stack and which are merely integers that happen to
look like addresses. That knowledge is a _precise pointer map_, produced by the
compiler and consumed by a precise garbage collector. Serene has no garbage
collector and emits no stack maps, and in any case it runs JIT and FFI code for
which no such maps could exist. We cannot find the pointers, so we cannot rewrite
them, so we cannot move the stack. The door is closed.

The second is to _grow by chaining_, the segmented-stack approach: when a frame
would overflow the current chunk, allocate a fresh chunk, link it to the old one,
and run there, with a small check planted in every function's prologue to detect
the boundary. This is the road Go walked and then deliberately abandoned, undone
by the _hot split_ problem. Imagine a tight loop whose calls happen to straddle a
segment boundary: every iteration crosses into a new chunk and then unwinds back,
so the runtime allocates and frees a segment on every trip through the loop --- a
storm of churn precisely where performance matters most. Worse for us, the scheme
demands that _every_ function prologue cooperate, including the FFI and JIT code
that, as we have just established, cooperates with nothing. The door is closed
here too.

What remains, once both growth strategies are ruled out, is a stack of a _fixed_
size, chosen when the fiber is created and never changed. This is not a reluctant
compromise; it is the only option consistent with the universality that made us
choose stackful fibers in the first place. A fixed stack asks nothing of the
compiler and works for any code. Its cost is stark and specific: a fiber that
genuinely outgrows its stack must _fault_ rather than expand. Left untreated,
that cost would be intolerable --- a silent overflow into a neighbour's frames is
exactly the class of memory corruption Serene exists to abolish. The next section
shows how a single mechanism turns that intolerable cost into an acceptable one.

== The Guard Page, and the Role of `mmap`

The hinge that makes a fixed stack acceptable is the _guard page_, and the guard
page is the first of four reasons the runtime maps fiber stacks with `mmap`
rather than carving them out of `malloc` or the block arena. The arena is the
wrong tool for an independent reason: it is a bump allocator that frees whole
chains of allocations at once, whereas fiber stacks are born and reclaimed one at
a time. `mmap` gives us four properties the arena structurally cannot.

The layout of a fiber stack is worth picturing. Addresses run from high at the
top to low at the bottom; the stack grows _downward_ as calls nest; and the guard
page sits at the very bottom, at the low end the stack grows toward.


#figure(
  cetz.canvas(length: 0.9cm, {
    import cetz.draw: *

    let w = 5.4

    // Usable stack region; high addresses at the top.
    rect((0, 0.9), (w, 5.1))
    content((w / 2, 3.7), [usable stack])
    content((w / 2, 3.15), text(size: 9pt, fill: luma(90))[committed lazily])

    // Frontier between committed and untouched pages.
    line((0, 2.1), (w, 2.1), stroke: (paint: luma(130), dash: "dashed"))

    // The stack grows toward lower addresses.
    line((0.5, 4.6), (0.5, 1.25), mark: (end: ">"), stroke: luma(110))
    content((0.82, 3.0), angle: -90deg, text(size: 8pt, fill: luma(110))[grows down])

    // Guard page at the low end the stack grows toward.
    rect((0, 0), (w, 0.9), fill: luma(232))
    content((w / 2, 0.45), text(size: 9pt)[*GUARD PAGE* #h(0.7em) `PROT_NONE`])

    // Address markers.
    content((-0.25, 5.1), anchor: "east", text(size: 9pt)[high addr])
    content((-0.25, 0.9), anchor: "east", text(size: 9pt)[low addr])

    // Annotations on the right.
    let callout(y, body) = {
      line((w + 0.75, y), (w + 0.28, y), mark: (end: ">"), stroke: luma(110))
      content((w + 0.85, y), anchor: "west", text(size: 9pt, body))
    }
    callout(5.1, [stack base, where SP starts])
    callout(2.1, [only touched pages cost RAM])
    callout(0.45, [overflow faults here #sym.arrow.r SIGSEGV])
  }),
caption: [The layout of a fiber stack. Low addresses are at the bottom; the
stack grows downward, toward the guard page that terminates it.],
)

*Guard page: overflow becomes a deterministic fault.* The lowest page is mapped
with no access permission at all (`PROT_NONE`). The instant the stack grows far
enough to touch it --- which is to say, the instant before it would have started
clobbering whatever lies below --- the memory-management unit faults, and the
process stops at the exact instruction that overran. The failure is local,
immediate, and debuggable: a crash with a clear culprit, not a silent corruption
that surfaces a thousand instructions later as a baffling wrong answer somewhere
unrelated. This is the most important reason we use `mmap`, and it is _correctness
over performance_ stated almost verbatim: we accept a hard fault, which is a
recoverable engineering problem, in exchange for ruling out silent memory
corruption, which is not. It converts the one genuine danger of a fixed stack ---
overflow --- from undefined behaviour into a clean, deterministic fault.

*Lazy commit: "fixed but roomy" is nearly free.* An anonymous `mmap` mapping hands
out address space, not physical memory. Pages are demand-zero: the kernel commits
real RAM only when a page is first touched. A fiber may therefore reserve a
generous stack and, if it only ever nests a few frames deep, pay for just one or
two pages of actual memory. This dissolves the obvious objection to fixed stacks
--- that reserving room for the worst case wastes memory on the common case. It
does not; reservation is cheap and only use is dear.

*Page-aligned, page-granular regions.* Setting a per-page protection is only
possible on page boundaries, so the guard page presupposes a page-aligned mapping.
The same granularity yields a clean half-open span `[base, base + size)` that we
can hand verbatim to the sanitiser, a convenience we will lean on shortly.

*Independent lifetime.* Each stack is its own mapping, reserved when a fiber is
born and unmapped or returned to a pool when it dies, on its own schedule, with no
entanglement in any other allocation's lifetime.

The trade is made deliberately and with eyes open: overflow is rendered _visible
and safe_ rather than _automatically absorbed_. It is mitigated by choosing a
sensible default size, by letting a caller that knows it will recurse deeply ask
for a larger stack, and in time by the evaluator's tail-call handling, which keeps
many computations shallow that would otherwise grow without bound.

== The Stack Provider Seam

`mmap` is a POSIX idiom, but the runtime is not a POSIX program; it must also run
on Windows and, eventually, inside WebAssembly. So the act of obtaining a stack is
hidden behind a narrow internal interface, and the platform detail never reaches
`fiber.c`. This seam earns its keep twice over: it keeps the fiber core portable,
and it leaves room for the _source_ of stacks to change later --- per-thread
caches for a multi-threaded scheduler, a stack pool in the memory manager, a
WebAssembly backend --- without disturbing anything above it. It is the small,
composable rule set applied to platform variation: the capability is universal,
and only its expression differs from one platform to the next.

A stack is described by where it begins, how much of it is usable, and where its
guard lies. Two functions allocate and free it:

```c
typedef struct srn_fiber_stack_t {
  void  *base;   // start of the usable region (high end; SP starts here)
  size_t size;   // usable bytes, excluding the guard page
  void  *guard;  // address of the guard page
} srn_fiber_stack_t;

[[nodiscard]] srn_fiber_stack_t srn_fiber_stack_alloc(size_t size);
void                            srn_fiber_stack_free(srn_fiber_stack_t stack);
```

Reserving address space with lazy commit and arming a guard page at the low end
are the two primitives every backend must provide.

#table(
  columns: (auto, auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Platform*], [*Reserve + lazy commit*], [*Guard page*]),
  [Linux / macOS / BSD], [`mmap` anonymous (`MAP_ANON` / `MAP_ANONYMOUS`)], [`mprotect(PROT_NONE)`],
  [Windows], [`VirtualAlloc(MEM_RESERVE)` then `MEM_COMMIT`], [`VirtualProtect(PAGE_NOACCESS)`],
  [WASM], [a slice of linear memory], [an explicit check, or none],
)

The POSIX corner hides a few platform subtleties worth recording, because they are
the kind of detail that costs an afternoon if discovered the hard way. Anonymous
mappings on POSIX are demand-zero, so lazy commit comes for free without any
special flag; `MAP_NORESERVE` is essentially a Linux knob for swap accounting,
since macOS overcommits regardless and FreeBSD treats the flag as a no-op.
`MAP_STACK` is the flag that genuinely matters, and it matters unevenly across the
BSDs: OpenBSD _enforces_ that the stack pointer always reside in memory mapped with
`MAP_STACK`, so fiber stacks there must request it or the kernel will fault the
first time the switch lands on the new stack; FreeBSD treats it as an advisory
grows-down hint; Linux currently ignores it; and macOS does not define it at all.
Windows, for its part, offers native OS fibers through `CreateFiber` and
`SwitchToFiber`; they are a legitimate option on that platform, but we keep the
hand-rolled switch everywhere for uniformity, so that one mechanism is debugged
rather than several. The first implementation builds the POSIX provider ---
`mmap` plus `mprotect`, with `MAP_STACK` where the platform honours it --- and
stubs the Windows and WebAssembly providers behind the same two-function seam.

That leaves the size itself. A stack is fixed at creation, guarded, and faults on
overflow; the size is a per-fiber parameter, so a caller that knows it needs depth
can ask for it in plain sight at the creation site. This is _explicit over
implicit_ applied to memory: a fiber that will recurse deeply requests the room it
needs, rather than relying on an invisible mechanism to rescue it. What the default
should be, when the caller expresses no preference, is a question we have left
open. Lazy commit argues for erring on the roomy side --- unused space is nearly
free --- but the right figure wants to be chosen against real workloads rather than
guessed, so we name it here as a knob to be set later rather than a number to be
enshrined now.

== Handing Over the Processor: the Context Switch

With each fiber owning a stack, switching from one to another reduces to a
surprisingly small act. The processor's state that must persist across the switch
is not the whole machine --- it is only the registers the calling convention
obliges a function to preserve, plus the stack pointer itself. Save those from the
running fiber into its control block, load them from the fiber being resumed, and
the processor is, without any further ceremony, running on the other fiber's stack,
in the middle of whatever it was doing when it last paused. One routine does this:

```c
// Save the current context into `from`, restore `to`, and resume on `to`'s
// stack. Returns --- on `from`'s stack --- when some fiber later switches
// back into `from`.
void srn_fiber_swap(srn_fiber_ctx_t *from, srn_fiber_ctx_t *to);
```

The signature repays a careful reading. A call to `srn_fiber_swap` does not return
in the ordinary sense; control departs onto `to`'s stack and may not come back for
a long time, or ever. When it _does_ return --- on `from`'s stack, to the
instruction after the call --- it is because some other fiber has chosen to switch
back into `from`. From `from`'s point of view the world simply resumes, perhaps
much later, perhaps on a different theme entirely. This single routine is the pivot
on which the whole library turns.

Because what must be saved is defined by the architecture's calling convention,
`srn_fiber_swap` is written in assembly for the architectures we care most about,
and falls back to the portable `ucontext` facility elsewhere.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Target*], [*Mechanism and saved state*]),
  [x86-64], [Hand-written switch saving `rbx`, `rbp`, `r12`--`r15`, `rsp`, the x87 control word and `MXCSR`.],
  [aarch64], [Hand-written switch saving `x19`--`x30`, `sp`, `d8`--`d15` and the floating-point control register.],
  [other native], [`ucontext` (`swapcontext`) fallback.],
  [WASM], [Asyncify or the stack-switching proposal, behind the same signature (later).],
)

Two details in the saved set are easy to forget and expensive to omit: the
floating-point control registers --- `MXCSR` and the x87 control word on x86-64,
the FP control register on aarch64 --- carry rounding modes and exception masks
that belong to the fiber as much as any general-purpose register, and a switch that
neglected them would let one fiber silently alter another's arithmetic. The
general-purpose sets are precisely the callee-saved registers of the respective C
ABIs --- including the frame pointer and, on aarch64, the return-address register
`x30` --- because the switch is, formally, a function call that the C compiler must
see as preserving them. This routine is the _only_ assembly in the entire library;
every other line is plain C, which is how we like it, and keeping the
machine-dependent surface this small is the small-composable-core principle paying
off where it is hardest to honour.

=== The Bootstrap Fiber

A switch needs two parties: a fiber to switch _to_ and a fiber to switch _from_.
But the very first switch has a problem --- the thread that calls it is not running
inside any fiber we created; it is running on the operating system's own thread
stack. We solve this by adopting that thread as _fiber #0_, the bootstrap fiber. It
is a fiber object like any other, except that its stack is the thread's original
stack: no region is mapped for it, and its stack is never freed, because the library
did not create it. Its only purpose is to be a legitimate `from` for the first
switch, so that the asymmetry of "start" has the same shape as every switch
thereafter --- one rule, no special case for "the very first time".

=== Entry and Exit Trampolines

A freshly created fiber poses the mirror-image problem. It has never run, so its
saved context cannot point at "the instruction after some earlier switch" --- there
is no earlier switch. Its first resume therefore cannot simply restore registers and
return into frames, because no frames exist yet. The arrangement is to set the new
fiber's saved stack pointer so that the first switch lands not in the middle of some
function but at the top of a small C trampoline. The trampoline runs on the fresh
stack and calls the fiber's entry function, building the first real frame with its
own hands.

```c
// Runs on the new fiber's stack the first time it is resumed.
[[noreturn]] static void srn_fiber_trampoline(void) {
  srn_fiber_t *self = srn_fiber_current();
  self->result = self->entry(self->arg);  // generic until codegen emits fibers
  self->state  = SRN_FIBER_DONE;
  srn_fiber_return_to_scheduler();         // switches away; never comes back
}
```

The exit is the trampoline's responsibility too, and it is delicate for a symmetric
reason. When the entry function returns, it returns _into the trampoline_ --- but the
trampoline must not, in turn, return, because there is nothing beneath it to return
to; the stack below the trampoline is empty. So instead of returning, the trampoline
marks the fiber `DONE`, records its result, and switches away to the scheduler,
never to come back. A fiber's life thus begins and ends inside the trampoline, and
control never falls off the bottom of a fresh stack into frames that were never
there.

The entry function's shape is kept generic for the moment --- it takes an opaque
argument --- so the fiber library can be built and tested long before there is an
evaluator to run inside it. Once code generation begins producing fibers, the entry
adopts the Serene ABI, the uniform signature every compiled Serene function presents:

```c
srn_value_t *(srn_context_t *ctx, srn_value_t *argv, uint32_t argc);
```

so that a fiber is, in the end, nothing more exotic than a Serene function running
on a stack of its own. The trampoline is the only code that calls the entry
function, so switching from the generic shape to the ABI shape later costs nothing
above it.

#figure(
  cetz.canvas(length: 0.82cm, {
    import cetz.draw: *

    let xt  = 0
    let xw  = 8.4
    let top = 0
    let bot = -7.7

    // Two lifelines with header boxes: the thread (fiber #0) and a worker fiber.
    let header(x, body) = {
      rect((x - 1.5, top + 0.5), (x + 1.5, top - 0.5), fill: luma(238))
      content((x, top), text(size: 9pt, body))
    }
    header(xt, [*Thread* (fiber \#0)])
    header(xw, [*Worker* fiber])
    line((xt, top - 0.5), (xt, bot), stroke: (paint: luma(150), dash: "dashed"))
    line((xw, top - 0.5), (xw, bot), stroke: (paint: luma(150), dash: "dashed"))

    // Crossing points (each one srn_fiber_swap) and the bars marking who runs.
    let c1 = -1.4
    let c2 = -3.2
    let c3 = -5.0
    let c4 = -6.8
    let act(x, y0, y1) = rect((x - 0.13, y0), (x + 0.13, y1), fill: luma(222))
    act(xt, top - 0.5, c1)
    act(xw, c1, c2)
    act(xt, c2, c3)
    act(xw, c3, c4)
    act(xt, c4, bot)

    // A labelled swap arrow from one lane to the other.
    let cross(y, from, to, label) = {
      line((from, y), (to, y), mark: (end: ">"), stroke: luma(70))
      content(((from + to) / 2, y + 0.33), text(size: 8pt, raw(label)))
    }
    cross(c1, xt, xw, "srn_fiber_swap")
    cross(c2, xw, xt, "srn_fiber_swap")
    cross(c3, xt, xw, "srn_fiber_swap")
    cross(c4, xw, xt, "srn_fiber_swap")

    // Annotations on the worker side, anchored so they extend back toward centre.
    let note(y, body) = content((xw - 0.3, y), anchor: "east",
                                text(size: 8pt, fill: luma(110), body))
    note(c1 - 0.42, [first entry #sym.arrow.r `trampoline` #sym.arrow.r `fn(arg)`])
    note(c3 - 0.42, [resume #sym.dash.en no trampoline])
    note(c4 - 0.42, [`switch_final`: finished, sp discarded])
  }),
  caption: [The life of a worker fiber. Every arrow is one `srn_fiber_swap`, which
  saves the leaving context's stack pointer and loads the target's; the shaded bar
  shows which side is running. The trampoline is reached only on the first entry ---
  every later resume returns to the point just after the worker's own swap.],
)

=== Telling the Sanitiser About the Switch

There is a subtle hazard in hand-rolling a stack switch, and Serene runs straight
into it because the build enables `-fsanitize=address,undefined` by default.
AddressSanitizer maintains its own shadow picture of where the stack is and what is
live on it. When we swap stacks behind its back, that picture goes stale, and the
sanitiser begins to hallucinate: false stack-overflow reports, spurious
use-after-return complaints as a fiber resumes on a stack the sanitiser thinks was
abandoned. The cure is to narrate the switch to the sanitiser explicitly, bracketing
the swap with two calls:

```c
// On the outgoing fiber, immediately before swapping to `to`:
__sanitizer_start_switch_fiber(&from->fake_stack, to->stack.base, to->stack.size);
srn_fiber_swap(&from->ctx, &to->ctx);
// Back on `from` after it is later resumed:
__sanitizer_finish_switch_fiber(from->fake_stack, NULL, NULL);
```

The `start` call warns the sanitiser that execution is about to move to `to`'s
stack, handing it the clean `[base, size)` span the provider seam took care to
preserve, and stashing the outgoing fiber's shadow bookkeeping in `from->fake_stack`
for when it resumes. The matching `finish` call, executed once `from` is scheduled
again, restores that bookkeeping. The two calls must straddle the swap precisely ---
`start` the last thing before it, `finish` the first thing after. There is one
special case: a fiber that is finishing and will never resume passes a null
`fake_stack_save` to `start`, which tells the sanitiser to discard rather than save
the dying fiber's shadow stack. This is the case the exit trampoline hits when it
switches away from a `DONE` fiber. ThreadSanitizer exposes an analogous family of
calls --- `__tsan_create_fiber`, `__tsan_switch_to_fiber`, `__tsan_destroy_fiber`
--- which will matter once real threads enter the picture under a multi-threaded
scheduler. That the switch must announce itself to the tooling is not an afterthought
bolted on; it is the same correctness-over-performance commitment followed through
to the build configuration, where the cheap thing would be to silence the sanitiser
and the correct thing is to teach it.

== The Fiber Object and Its Life

Everything above converges on one structure. A fiber is born, runs, perhaps yields
or parks and resumes any number of times, and eventually finishes; that history is a
small state machine of five states.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*State*], [*Meaning*]),
  [`NEW`], [Created, stack mapped, never resumed.],
  [`READY`], [On the run queue, eligible to run.],
  [`RUNNING`], [Currently executing on its OS thread.],
  [`SUSPENDED`], [Parked off the run queue; awaits an external `ready`.],
  [`DONE`], [Entry function returned; result and error are final.],
)

The transitions are few and each says something plain about the fiber's fortunes.

#table(
  columns: (auto, auto, auto),
  inset: 8pt,
  align: left,
  table.header([*From*], [*To*], [*Trigger*]),
  [`NEW`], [`RUNNING`], [first resume],
  [`RUNNING`], [`READY`], [`yield`],
  [`RUNNING`], [`SUSPENDED`], [`suspend`],
  [`SUSPENDED`], [`READY`], [`ready`],
  [`READY`], [`RUNNING`], [scheduled],
  [`RUNNING`], [`DONE`], [entry returns],
)

Every legal thing a fiber can do is one of these six arrows; `DONE` is terminal,
nothing re-enters `NEW`, and anything not on the list simply cannot happen --- a
fiber cannot be readied while it runs, cannot run while it is parked, cannot leave
`DONE`. The distinction between `READY` and `SUSPENDED` is the hinge of the whole
design: a `READY` fiber will run again of its own accord, whereas a `SUSPENDED`
fiber will run again only when some outside party calls `ready` on it. That
difference is what keeps the scheduler ignorant of _why_ a fiber waits, a point we
return to below.

The structure that carries this is mostly an assembly of parts the preceding sections
have already justified, which is a good sign that the design hangs together.

```c
typedef struct srn_fiber_t {
  srn_fiber_ctx_t     ctx;        // saved SP + callee-saved registers
  srn_fiber_stack_t   stack;      // mapped stack + guard page
  srn_fiber_state_t   state;
  srn_context_t      *mem;        // GIVEN, not owned (see below)
  srn_fiber_entry_t   entry;      // entry function
  void               *arg;        // argument handed to the entry function
  srn_value_t        *result;     // set on DONE
  srn_error_t        *error;      // set on DONE if the fiber errored
  void               *fake_stack; // AddressSanitizer bookkeeping
  struct srn_fiber_t *link;       // intrusive run-queue / wait-queue link
  const char         *name;       // optional, for debugging
} srn_fiber_t;
```

The `ctx` is the register and stack-pointer snapshot the context switch saves and
restores; `stack` is the mapping with its guard page; `fake_stack` is the
sanitiser's bookkeeping; `result` and `error` are the two ways an entry can end. The
`link` field deserves a word: a fiber is threaded directly onto whatever queue it
belongs to --- the run queue, a wait queue --- through this single embedded pointer,
so enqueueing and dequeueing allocate nothing, and a fiber is on at most one such
queue at a time, exactly as the state machine guarantees. One field, `mem`, carries a
contract important enough to set apart.

=== The Memory Contract

A fiber does not create or own a memory context. It is _given_ one --- typically the
`srn_context_t` already in play at the site that spawned it --- and everything it
allocates goes into whatever block that context points at. Borrowing rather than
owning is _explicit over implicit_ applied to a fiber's memory, and the decision has
consequences worth spelling out, because they are what keeps fibers cheap and their
results easy to hand back.

- The fiber never releases the context. Its lifetime belongs to whoever created it,
  not to the fiber.
- Several fibers may share one context. Their allocations interleave in the same
  block and all live until the owner releases it, which is exactly the behaviour you
  want for a cluster of fibers cooperating on one task.
- A fiber's `result` is allocated in that shared context, so it survives as naturally
  and for as long as the context does. There is no separate copy-to-escape step when
  a result outlives its producer; it was never anywhere it needed to escape from.

The contract this imposes on the caller is simple to state and the caller's
responsibility to honour: the context handed to a fiber must outlive the fiber and
every consumer of its results. Lend a fiber a context that you free too early and you
have a use-after-free; the design buys its simplicity by making that the caller's
explicit responsibility. There is one wrinkle that does not bite today but will
later. When a multi-threaded scheduler arrives and two fibers that share a context run
on two operating-system threads at once, they will bump-allocate into the same block
concurrently. The block already carries a spinlock --- the same kind of lock the
engine uses to guard its shared tables --- so this is _safe_; but it is a point of
contention, and it is the single place where the convenience of a shared context will
have to be weighed against the cost of fibers fighting over one allocator. We note it
now and revisit it then.

== The Scheduler

A scheduler is what gives fibers their turns, and Serene's is deliberately spare. An
`srn_scheduler_t` owns the ready work and the registry of live fibers, and that is
nearly the whole of it. There is _no event loop_ inside it. The verb `srn_sched_run`
drains the ready work across its worker threads --- resuming each ready fiber in turn,
letting it run until it yields, parks, or finishes --- and returns once the pool goes
quiescent. What happens when the work runs out is not the scheduler's concern; the
embedder, or the reactor, decides when more arrives. This restraint is the point. The
scheduler arbitrates turns; it does not own the program's outer loop and does not
presume to know what the program is for. A scheduler that does exactly one thing is a
scheduler that can be reasoned about completely.

=== Suspend, Wake, and Staying Out of the I/O Business

The central discipline of the scheduler is that it never knows _why_ a fiber waits. It
knows only three verbs.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Primitive*], [*Behaviour*]),
  [`srn_fiber_yield`], [Cooperative. Re-enqueue self at the tail and pick the next ready fiber; the yielding fiber runs again soon, of its own accord.],
  [`srn_fiber_suspend`], [Park self off the run queue. The fiber stays parked until an external `ready` wakes it.],
  [`srn_fiber_ready(f)`], [Move a suspended fiber back to `READY`. This is what "wake me when X happens" actually calls.],
)

The useful idiom --- _suspend, and wake me when X happens_ --- is a composition of
these, and the composition is where the design's restraint pays off. Before it parks,
a fiber hands its own handle to whatever party is in a position to detect X: a timer
that will fire, an I/O reactor watching a descriptor, another fiber that will finish a
piece of work. Then it suspends. When X finally happens, that party calls
`srn_fiber_ready` on the handle, and the fiber rejoins the run queue. The fiber library
supplies the mechanism of waiting and waking and nothing more; it has no opinion about
what is being waited _on_. This is the cleanest expression in the whole design of a
small, composable rule set: rather than enumerate the reasons a fiber might wait and
bake each into the scheduler, we provide one reason-agnostic pair, suspend and ready,
and let every concrete reason be built on top of it without the scheduler ever
learning the reason's name. It is also why there is no built-in event loop and no I/O
in the scheduler itself; the scheduler is, by intent, agnostic to the reason any fiber
waits.

The whole surface is small enough to read in one breath.

```c
srn_scheduler_t   *srn_sched_init(srn_engine_t *engine);
void               srn_sched_run(srn_scheduler_t *sched, int nworkers);

srn_fiber_t       *srn_fiber_make(srn_context_t *ctx, srn_scheduler_t *sched,
                                  srn_fiber_entry_t entry, void *arg,
                                  size_t stack_size);
void               srn_fiber_yield(void);
void               srn_fiber_suspend(srn_fiber_park_fn commit, void *arg);
void               srn_fiber_ready(srn_fiber_t *fiber);
srn_fiber_result_t srn_fiber_wait_for(srn_fiber_t *target);
srn_fiber_t       *srn_fiber_current(void);
```

`srn_fiber_make` carries the two contracts of the chapter in its signature: it takes
the borrowed `ctx` the new fiber will allocate into, and the explicit `stack_size` the
caller chooses. `srn_fiber_wait_for` is the one verb not yet met, and it is no new
mechanism but a composition of the two above: the waiting fiber suspends itself until
the target reaches `DONE`, and the target, as the last thing it does before finishing,
calls `ready` on its waiter and hands back the `result`. `srn_fiber_current` reports
the fiber executing on the calling worker --- a thread-local read.

== The Work-Stealing Deque

Fibers are spread across worker threads without a central bottleneck by the classic
remedy: each worker owns its own run queue, and an idle worker _steals_ from a busy
one. The queue is a #emph[Chase--Lev work-stealing deque] --- a fixed ring of ready
fibers with two ends, where the owning worker works one end and thieves take from the
other. Besides the per-worker deques the scheduler keeps a single shared global queue,
which is both the overflow and the place fibers enter from outside any worker.

This rests on a small abstinence: a fiber stores no pointer to the operating-system
thread running it. It does not belong to a worker; which worker runs it is decided
afresh each time it is scheduled, never baked into the fiber. That omission is what
lets a fiber created on one worker be stolen and run on another. The shared-context
contention noted in the memory contract is the single place this reaches back and
touches another choice --- the block's spinlock keeps concurrent allocation through a
shared context correct.

Two signed, monotonically increasing counters index a worker's ring: `bottom`, the
owner's end, and `top`, the thieves' end. The live slot for an index is
`index & (cap - 1)`, so the capacity is a power of two.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Operation*], [*What it does*]),
  [`push` (owner, `bottom`)], [Add a fiber at the bottom. Reports "full" so the caller can overflow it to the global queue.],
  [`pop` (owner, `bottom`)], [Take the newest fiber from the bottom. Lock-free and uncontended, save for the last element.],
  [`steal` (thief, `top`)], [Take the oldest fiber from the top with a compare-and-swap. Several thieves may race; one wins.],
)

Because the owner alone touches `bottom`, the common path --- a busy worker pushing and
popping its own work --- is lock-free and contends with no one. A thief reaches across to
`top`, the opposite end, so owner and thief collide only over the one remaining element
when the deque is nearly empty. That single race is settled by a sequentially-consistent
fence and a compare-and-swap on `top`: `pop` and `steal` both attempt the CAS, and exactly
one succeeds. The counters are signed on purpose --- the owner's `pop` momentarily computes
`bottom - 1`, which on an empty deque must read as _empty_ rather than wrap to a huge
value.

Getting that race right on a weakly-ordered processor (ARM, and not only x86, whose strong
model would mask the bug) is the whole subtlety, and it is not ours to reinvent. The
implementation follows the published, machine-checked formulation:

- David Chase and Yossi Lev, #emph[Dynamic Circular Work-Stealing Deque], SPAA 2005 --- the
  original algorithm. #link("https://doi.org/10.1145/1073970.1073974")[doi.org/10.1145/1073970.1073974]
- Nhat Minh Lê, Antoniu Pop, Albert Cohen and Francesco Zappa Nardelli, #emph[Correct and
  Efficient Work-Stealing for Weak Memory Models], PPoPP 2013 --- the C11-atomics version
  with the exact fences, which is what the code implements.
  #link("https://doi.org/10.1145/2442516.2442524")[doi.org/10.1145/2442516.2442524]

A worker looks for work in a fixed order: its own deque first, then the global queue, then
a steal from each peer in turn. Work produced while a fiber runs --- a yield, a spawn, a
wake --- is pushed onto the running worker's own deque, keeping it close to the data it
just touched; work entering from outside a worker, or spilling from a deque that is full,
goes to the global queue. The single shared lock the scheduler still holds guards only
that global queue and the parking of idle workers, never the hot path, where each worker
runs from its own deque untouched by the others.

== The Reactor

The scheduler stays out of the I/O business on purpose, but a program that never
waits on the outside world is a rare one. Something has to watch descriptors and
clocks and turn their events into the `ready` calls the scheduler understands. That
something is the _reactor_, and the discipline that shaped the scheduler shapes it
too: the reactor is a wake source and nothing more. It bridges the operating system
to the fibers by calling `srn_fiber_ready` when an awaited event arrives, and it does
so without the scheduler ever learning what was awaited. The scheduler leaves the
pumping of its queue to an outside agent; the reactor is that agent --- a separate
organ, not stitched into the scheduler's core.

=== Completion, Not Readiness

There are two ways for an I/O facility to speak. A _readiness_ interface --- the shape
of `epoll` and `kqueue` --- tells you _when_ a descriptor could be read or written and
leaves the syscall to you; a _completion_ interface --- the shape of `io_uring` and
IOCP --- takes the whole request, _read these bytes into this buffer_, and tells you
when it is _done_. Serene's reactor presents a completion interface, because
completion is the model that composes with fibers: a fiber says "read this," suspends,
and is handed back a finished result, with no second act in which it must remember to
perform the read itself.

The model is not the mechanism. Underneath the completion-shaped surface sits a
_backend_, chosen for the platform, and the surface is the same whether that backend
is genuinely completion-based or only readiness-based. A readiness backend merely does
the translation the caller would otherwise do --- it arms the descriptor, and when the
kernel signals readiness it performs the transfer itself and posts the finished
result. The contract is therefore the common subset every platform can honour;
anything one backend offers and another cannot stays private to that backend and never
surfaces. Which kernel facility noticed an event is hidden from the fibers exactly as
the reason a fiber waits is hidden from the scheduler --- the same restraint, one level
down.

=== A Thread of Its Own

The reactor runs on its own operating-system thread, outside the pool of workers that
run fibers, and the analogy is `io_uring`'s own: the reactor plays the part the kernel
plays there. Workers hand it requests and collect finished results; the reactor does
the waiting and the syscalls and produces the results, and --- crucially --- it never
runs a fiber. This costs one thread, but that thread spends nearly all its life blocked
in a single wait, so the cost is a _parked_ thread, which is to say almost nothing.

The reactor is autonomous between nudges. It sleeps in its wait until one of three
things rouses it: an event it was watching for, a timer it was counting down, or a
_nudge_ from a worker that has just handed it new work. A worker submits by placing a
request on its channel and then poking the reactor's own wake descriptor; the reactor
cannot see a freshly placed request while asleep, so the poke is what brings it back ---
to drain the new work, arm the new descriptor or insert the new timer, and return to
waiting. It does not spin watching for work, which would trade the parked thread for a
busy one and buy nothing.

=== Channels

A worker and the reactor talk through a _channel_: a pair of queues, one carrying
requests toward the reactor and one carrying finished results back. There is one
channel per worker, and a channel's identity is simply the worker's --- the
`channel_id` and the worker number are the same number. The reactor owns every
channel's queues and is solely responsible for their correctness; a worker holds only
the small integer that names its channel and never touches a raw queue. This is the
encapsulation the deque got, one organ further out: the hard concurrency lives in one
place, behind a handle.

Each request carries an opaque datum --- the _fiber data_ --- that the reactor
round-trips untouched: it rides in on the submission and comes back out on the
completion, and the reactor never looks inside it. It is the pointer by which a
finished result finds the fiber that was waiting. There is no need for a separate,
stable identifier to survive work stealing, because a fiber waiting on I/O is suspended
and so off every queue --- it cannot be stolen while its operation is in flight, the
completion always returns to the channel that submitted it, and the fiber it belongs to
is exactly where it was left. The routing key that a shared queue would have demanded
never arises.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Operation*], [*What it is*]),
  [Timer], [Wait out a deadline; no descriptor. Completes when the time arrives.],
  [Read / write], [Transfer bytes to or from a descriptor. Completes when the transfer finishes or fails.],
  [Cancel], [Stop one in-flight operation, named by its fiber data; it completes as cancelled.],
  [No-op], [Completes at once; the way the submit-and-complete path is exercised on its own.],
)

=== Waking Without Knowing

When the reactor finishes an operation it puts the result on the owning channel and
then tells the scheduler that _that channel has events_ --- nothing more. It calls a
single seam, `notify(channel_id)`, and the scheduler decides what that means. The
reactor knows channels; it does not know workers, parking, or how a sleeping thread is
woken. The scheduler owns the map from channel to worker and the wake primitive, and
hides both behind the seam. This keeps the reactor as ignorant of scheduling as the
scheduler is of I/O --- the agnosticism cuts both ways across the boundary.

A result is collected in one of two ways, one for each state a worker can be in. A
worker that is _running_ drains its own completion queue as an ordinary step of its
loop --- a cheap read of a queue it already owns, needing no notification at all. A
worker that has gone to sleep with nothing left to run cannot drain anything; for it,
the notification is the only thing that wakes it. So the notification exists for exactly
one purpose: to rouse a _parked_ worker. As with every wake in this design it must be
free of the lost-wakeup race --- a worker, in the act of parking, commits only after
confirming its completion queue is empty and no notification is pending, so a result
that lands in the very instant it falls asleep is never lost.

=== Time

A timer is just an operation with no descriptor. The reactor keeps the pending timers
in a heap ordered by deadline, and each time it is about to wait it sets its timeout to
the nearest deadline --- or to forever, when no timer is pending. A newly submitted
timer whose deadline falls sooner than the current wait would otherwise allow needs no
special handling: the same nudge that announces a new descriptor announces it, the
reactor inserts it, recomputes the nearest deadline, and waits afresh on the shorter
interval. "A sooner timer" is not a case to handle; it falls out of recomputing the
timeout on every pass.

=== Order

Completion interfaces invite a worry about ordering: if two writes to a socket may
finish in either order, the bytes could interleave. For a single fiber the worry
dissolves, because the blocking shape of the surface permits a fiber only one operation
in flight at a time --- it submits a write, suspends, and cannot submit the next until
the first has completed. The reactor therefore never holds two of one fiber's
operations at once, and there is nothing to reorder. Two _different_ fibers sharing one
descriptor can of course interleave, but that is an ordinary race over a shared
resource, to be settled by whatever higher-level object owns the descriptor, not by the
reactor papering over it.

=== Stopping

The reactor changes what it means for the system to be done. The scheduler alone could
stop the moment no fiber was ready, but a fiber suspended on I/O is not ready and yet
must not be abandoned --- its result is still coming. So quiescence gains a clause: the
system is finished only when no fiber is runnable _and_ no operation is in flight, the
latter tracked by a single count the reactor keeps. Three situations follow.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Situation*], [*What happens*]),
  [Quiescent], [Nothing runnable, nothing in flight --- the natural end. Everything is torn down.],
  [Graceful], [A stop is requested mid-flight (a signal, say). New submissions are refused --- a fiber that asks to wait is handed a cancelled result and unwinds --- while operations already in flight are allowed to finish and their fibers to drain. When the last one completes, the graceful case has become the quiescent one.],
  [Forced], [The abrupt stop. The reactor thread may be inside a syscall, where nothing outside can cleanly unwind it, so little is promised beyond letting the process fall away and the operating system reclaim what remains.],
)

The graceful drain completes only as its in-flight operations do; an operation that
never completes of its own accord --- a read on a connection that stays silent, a long
timer --- is bounded by _cancelling_ it, the subject of the next section.

=== Cancelling an Operation, Versus a Fiber

A line the rest of the design leans on is worth drawing plainly. The reactor knows only
operations, so the most it can cancel is _one operation_: named by its fiber data, an
in-flight operation is stopped and delivered as a cancelled result to whatever waited on
it. Cancelling a _fiber_ is a larger idea, and not the reactor's to perform. A fiber
suspended on I/O is cancelled by cancelling the operation it waits on; a fiber busy on
the processor is cancelled by setting a flag it reads at its next suspend point. Either
way the fiber unwinds itself --- cooperatively, since C affords no unwinding through
frozen frames --- and the reactor's per-operation cancel is one of the two means by
which the scheduler cancels a fiber. The reactor cancels operations; the scheduler
cancels fibers.

== Summary

The design gathers into a small set of commitments.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Aspect*], [*Choice*]),
  [Execution model], [Stackful, cooperative],
  [Stack size], [Fixed; no growth],
  [Overflow], [Guard page; deterministic fault],
  [Stack memory], [`mmap` + `mprotect` (POSIX), behind a provider seam],
  [Scheduler], [M:N work-stealing --- per-worker Chase--Lev deques, a shared global queue, idle workers steal],
  [I/O], [A separate completion-based reactor on its own thread; the scheduler itself stays reason-agnostic],
  [Sanitiser], [`__sanitizer_*_switch_fiber` around every switch],
  [Fiber memory], [Given a `srn_context_t`; not owned],
  [Language surface], [Out of scope; a layer over spawn, suspend, ready, and wait_for],
)

