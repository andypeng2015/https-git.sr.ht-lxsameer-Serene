#import "@preview/cetz:0.5.0"

= Fibers
#quote(attribution: [Edsger W. Dijkstra])[
  The art of programming is the art of organising complexity, of mastering
  multitude and avoiding its bastard chaos as effectively as possible.
]

A language that talks to the world must, sooner or later, learn to wait. A program
reads from a socket that has nothing to say yet; it asks a disk for bytes that have
not arrived; it sleeps until a timer fires. The real question is what the rest of
the program does in the meantime. The answer that runs through this part of the
report is that it does other work. Waiting is not a wall the whole process hits,
but a single thread of computation stepping aside so its neighbours can run. This
chapter describes what makes stepping aside possible --- _fibers_.

This is a chapter about the C-level machinery. How fibers eventually surface in the
Serene language --- the `IO` type, `Future`, `async-race`, and friends --- is the
subject of the _Effects and I/O_ chapter, and we only point at it here. What
follows is the engine room --- how a stack is created, how the processor is handed
from one fiber to another, and how all of this stays safe when the ground beneath
it is raw memory and bare registers.

== What is a Fiber exactly?
A fiber is a unit of execution scheduled by the runtime, not the operating system
--- a _cooperative, lightweight thread_ that runs alongside the operating-system
thread. It can be paused in the middle of a deep call chain and resumed later
exactly where it stopped, with every local variable and every pending return
intact, and many fibers live inside a single operating-system thread, taking turns
cooperatively. A fiber and a thread are alike, and one difference between them
decides most of the rest --- _when_, and _by whom_, a running path is paused so that
another can run.

A thread is usually _preemptive_. (Whether it really is depends on the operating
system, so treat this as the common case, not a rule.) The system can interrupt it
at any point, on an instruction it did not choose. Two things follow from that.
First, data can be left in a bad state. A thread may be stopped halfway through
updating some data, and other threads must be kept from reading it until the update
finishes. Second, in return, the kernel can run several threads at once across many
CPUs and cores, which gives real parallelism --- but it leaves the programmer to
guard every piece of shared data.

A fiber is _cooperative_. Its own worker never interrupts it. It runs until it
yields (again, depending on what the layer below allows), so it stops and restarts
only at points it chose, and two fibers on the same worker never overlap. Switching
between them is cheap --- it stays in user space, with no trip into the kernel and
no full save of processor state. Fibers run on worker threads, and no two fibers can
run on the same woker in an instance. Cooperative scheduling removes preemption within
a worker, not concurrency across the pool. Fibers on different workers can run at once,
just as threads can.

None of this is new in the abstract --- green threads, coroutines, and goroutines
are cousins of the same idea --- but the shape it takes in Serene is forced by
Serene's own commitments, and that is what makes the design worth writing down
carefully. We have no garbage collector, no stack maps, and a runtime that must
host code the compiler never saw --- hand-written C, foreign libraries, and machine
code the JIT emits at run time. Every decision in this chapter follows from taking
those constraints seriously, and where one of Serene's guiding principles decides
the matter, I name it as we go.

== A Fiber Among Its Neighbours

The last section compared the fiber with the thread it most resembles. But the
thread is only one of a wider family, and a fiber is defined as much by what it is
_not_. It helps to place the others on the same axes --- who schedules them, whether
they can be interrupted against their will, whether they carry their own stack, and
whether they can use more than one processor at once. The thread sits at one end
--- scheduled by the kernel, preemptive, with its own large stack, and truly
parallel --- and Serene runs its fibers across a pool of such threads (see the
scheduler section), so threads give the parallelism and fibers the cheap, waitable
concurrency on top.

A _stackless coroutine_ --- the async/await of many modern languages --- gets the
same pause-and-resume behaviour a different way. The compiler rewrites a function that
can suspend into a state machine object on the heap, so there is no live stack to
keep. This is cheap and precise, but it _colours_ functions --- only a rewritten
function can suspend, and only another rewritten function can call it, so the
property spreads through the call graph and stops at any boundary the compiler does
not control. A fiber keeps a real stack so that it needs no rewriting and colours
nothing --- which is what lets it suspend hand-written C, foreign libraries, and
JIT-emitted code alike. The next sections make that argument in full.

A _goroutine_, or the older _green thread_, is the closest match --- also scheduled
in user space, also carrying a stack, also run over operating-system threads. The
differences are about policy. A goroutine runs on a stack that can grow and be
moved, and it can be preempted --- both of which a runtime can afford only if it
has a garbage collector and precise stack maps to fix the pointers a moved stack
breaks. Serene has neither, so its fibers are strictly cooperative and use a fixed
stack. That makes fibers a good candidateeven for use cases in which a garbage collector
is envolved.

A plain _callback_, or an _event loop_, gets concurrency with none of these. You
register a function to run when an event fires. The cost is that a computation that
would read top to bottom is turned inside out into a set of handlers, each having
lost the stack that said what it was doing. A fiber gives that stack back --- it
lets waiting code be written as if it did not wait, one line after another, while
the wait still hands the processor to others.

#table(
  columns: (auto, auto, auto, auto, auto),
  table.header(
    [*Primitive*], [*Scheduled by*], [*Preemptible*], [*Own stack*], [*Parallel*]
  ),
  [OS thread], [the kernel], [yes], [yes, large], [yes],
  [Stackless coroutine], [the caller], [no], [no], [no],
  [Goroutine / green thread], [a language runtime], [partly], [yes, growable], [yes],
  [Serene fiber], [the Serene runtime], [no], [yes, fixed], [yes, M:N over threads],
)
The Serene fiber sits where these three goals meet -- to follow the values from the
first chapter It is user-scheduled and cooperative, so nothing interrupts it without its consent
(explicit over implicit). It is stackful, so it can run foreign and generated code that
was never rewritten for it. And its stack has a fixed size, because without a garbage
collector a stack cannot be safely moved or grown. The next sections take each of these in turn.

== Why a Fiber Needs Its Own Stack

To pause a computation and resume it later, you must save everything it was in
the middle of doing. On a normal machine, that state lives on the stack --- the
chain of call frames, each holding the caller's saved registers, its locals, and
the address to return to. A fiber that suspends three calls deep into a parser,
which is itself ten calls deep into the evaluator, must keep that whole set of
frames in place. When it resumes, the processor finds the frames exactly as it
left them --- same frame pointers, same locals, same return addresses --- and
carries on.

So a fiber is a call chain frozen in place. A frozen call chain cannot share its
memory with anyone. Fiber A's suspended frames sit in a fixed span of addresses,
say `[base_A .. sp_A]`. If a second fiber started writing its own frames in the
same span, it would overwrite A's saved state, and A could never wake correctly.
The conclusion is clear. Each fiber must own its own separate region of memory to
use as a stack. This is the single fact that most of the chapter follows from,
and it names the model.

We call this the _stackful_ model, because each fiber carries a real machine
stack. The alternative is the _stackless_ model. There the compiler rewrites
every function that might suspend into a heap-allocated state machine, so
suspending means returning from the function with its progress recorded in an
object, not freezing a live stack. Stackless coroutines are cheap when they
apply, but they apply only to code the compiler rewrote. They "colour" every
function in the call chain --- a function that may suspend can only be called by
another that may suspend, and the property spreads outward until it reaches a
boundary the compiler does not control. Serene's runtime is built entirely of
such boundaries. The evaluator will hand control to JIT-produced machine code;
that code will call into hand-written C in the runtime; that C will call out
through the FFI into a foreign library; and any of those frames might be on the
stack when a fiber decides to wait. A stackful fiber suspends all of them the
same way, because suspending is a property of the _stack_, not of the _functions_
that built it. It needs no help from the compiler, so it works for code the
compiler never compiled. The fiber works with foreign code as it finds it, rather than demanding
that foreign code be rebuilt in the fiber's image. That is exactly what a
language with a JIT and an FFI needs, and it is why Serene is stackful.

The price of a real stack is that switching between fibers means switching
stacks, which we cover in the next section but one. First a harder question ---
how big should that stack be, and what happens when it is not big enough?

== Why the Stack Cannot Grow

The operating system gives a thread a stack that seems to grow on demand. You
might hope a fiber's stack could do the same. It cannot, and the reason drives
the rest of the design.

There are only two ways to grow a stack, and Serene can use neither.

The first is to _grow by moving_. When the stack fills, allocate a larger region,
copy the old contents over, and continue there. The problem is that a stack is
full of pointers _into itself_. Frame pointers chain one frame to the next;
the address of a local is taken and passed to a callee; an `alloca` buffer lives
at a computed offset; return addresses point back into the caller's frame. Move
the stack and every one of those pointers is now wrong. To fix them you must
know, at the moment of the move, exactly which words on the stack are pointers
into the stack and which are just integers that happen to look like addresses.
That knowledge is a _precise pointer map_, produced by the compiler and used by a
precise garbage collector. Serene has no garbage collector and emits no stack
maps, and it runs JIT and FFI code for which no such maps could exist. We cannot
find the pointers, so we cannot rewrite them, so we cannot move the stack. While it
might reads like a weakness but in fact, it is a trade-off that allows us to avoid
unnecessary logic in exchange for growable stack. Which makes the scheduler lighter,
faster, and safer.

The second is to _grow by chaining_, the segmented-stack approach. When a frame
would overflow the current chunk, allocate a fresh chunk, link it to the old one,
and run there, with a small check in every function's prologue to detect the
boundary. Golang took this road and then abandoned it because of the _hot split_
problem. Suppose a tight loop makes calls that straddle a segment boundary. Every
iteration crosses into a new chunk and then unwinds back, so the runtime
allocates and frees a segment on every trip through the loop --- a lot of churn
right where performance matters most. Worse for us, the scheme needs _every_
function prologue to cooperate, including the FFI and JIT code that, as we just
saw, cooperates with nothing.

That rules out both growth strategies. What remains is a stack of a _fixed_ size,
chosen when the fiber is created and never changed. This is not a reluctant
compromise. It is the only option that fits the universal reach that made us
choose stackful fibers in the first place. A fixed stack asks nothing of the
compiler and works for any code. Its cost is specific. A fiber that truly
outgrows its stack must _fault_ rather than expand. Left alone, that cost would
be unacceptable --- a silent overflow into a neighbour's frames is exactly the
kind of memory corruption Serene exists to abolish. The next section shows how a
single mechanism makes that cost acceptable.

== The Guard Page and Lazy Commit

What makes a fixed stack acceptable is the _guard page_. It is the first of four
reasons the runtime maps each fiber stack straight from the operating system's
virtual memory, rather than taking it from `malloc` or the block arena. The arena
is wrong for a separate reason --- it is a bump allocator that frees whole chains of
allocations at once, whereas fiber stacks are created and reclaimed one at a time.
A raw virtual memory mapping gives four properties the arena cannot, and every
platform Serene targets can provide them, each under its own name. On Linux, macOS,
and the BSDs the call is `mmap`; on Windows it is `VirtualAlloc`; on WebAssembly it
is a slice of linear memory.

It helps to picture the layout of a fiber stack. Addresses run from high at the
top to low at the bottom. The stack grows _downward_ as calls nest, and the guard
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

*Guard page --- overflow becomes a deterministic fault.* The lowest page is mapped
with no access at all (`PROT_NONE` on POSIX, `PAGE_NOACCESS` on Windows). The moment
the stack grows far enough to touch it --- just before it would start clobbering
whatever lies below --- the memory-management unit faults, and the process stops at
the exact instruction that overran. The failure is local, immediate, and easy to
debug --- a crash with a clear culprit, not a silent corruption that shows up a
thousand instructions later as a wrong answer somewhere unrelated. This is the most
important reason the runtime maps stacks this way, and it is _correctness over
performance_ almost word for word. We
accept a hard fault, which is a fixable engineering problem, to rule out silent
memory corruption, which is not. It turns the one real danger of a fixed stack
--- overflow --- from undefined behaviour into a clean, deterministic fault.

*Lazy commit --- "fixed but roomy" is nearly free.* A fresh mapping hands out
address space, not physical memory. Pages are backed by real memory only when
first touched, and zero-filled at that moment. So a fiber can reserve a large
stack and, if it only ever nests a few frames deep, pay for just one or two pages
of real memory. This answers the obvious objection to fixed stacks --- that
reserving room for the worst case wastes memory in the common case. It does not.
Reserving is cheap, and only use costs anything.

*Whole pages, aligned to a page.* Per-page protection can only be set on a page
boundary, so the guard page needs a mapping aligned to one. That same granularity
gives a clean half-open span `[base, base + size)` that we can hand straight to the
sanitiser, which we rely on shortly.

*Independent lifetime.* Each stack is its own mapping, reserved when a fiber is
created and unmapped or returned to a pool when it dies, on its own schedule, with
no ties to any other allocation's lifetime.

The trade is made on purpose. Overflow is made _visible and safe_ rather than
_absorbed automatically_. We reduce the cost by choosing a sensible default size,
by letting a caller that knows it will recurse deeply ask for a larger stack, and
in time by the evaluator's tail-call handling, which keeps many computations
shallow that would otherwise grow without bound.

== The Stack Provider

`mmap` is a POSIX idiom, but the runtime is not a POSIX program; it must also run
on Windows and inside WebAssembly. So getting a stack is hidden
behind a narrow internal interface, and the platform detail never reaches
`fiber.c`. This interface pays off twice. It keeps the fiber core portable, and it
leaves room for the _source_ of stacks to change later --- per-thread caches for
a multi-threaded scheduler, a stack pool in the memory manager, a WebAssembly
backend --- without touching anything above it. It is the small, composable rule
set applied to platform differences. The capability is the same everywhere, and
only how it is expressed changes from one platform to the next.

A stack is described by the two ends of its usable region and its guard page;
the usable size is derived (`srn_fiber_stack_size`). Two functions allocate and
free it.

```c
typedef struct srn_fiber_stack_t {
  void *start;  // high end of the usable region; SP starts here
  void *limit;  // low end of the usable region, one page above the guard
  void *guard;  // the guard page: the mapping's base address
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

The POSIX corner hides a few platform details worth recording, because they cost
an afternoon each if you find them the hard way. Anonymous mappings on POSIX are
demand-zero, so lazy commit is free without any special flag; `MAP_NORESERVE` is
mostly a Linux knob for swap accounting, since macOS overcommits anyway and
FreeBSD treats the flag as a no-op. `MAP_STACK` is the flag that really matters,
and it matters differently across the BSDs. OpenBSD _requires_ the stack pointer
to always sit in memory mapped with `MAP_STACK`, so fiber stacks there must
request it or the kernel faults the first time the switch lands on the new stack.
FreeBSD treats it as an advisory grows-down hint; Linux currently ignores it; and
macOS does not define it at all. Windows offers native OS fibers through
`CreateFiber` and `SwitchToFiber`; they are a fine option on that platform, but we
keep the hand-rolled switch everywhere for uniformity, so we debug one mechanism
rather than several. Each platform supplies a provider behind the same
two-function interface: POSIX through `mmap` plus `mprotect` (with `MAP_STACK`
where the platform honours it), Windows and WebAssembly through their own
mechanisms.

That leaves the size. A stack is fixed at creation, guarded, and faults on
overflow. The size is a per-fiber parameter, so a caller that knows it needs depth
can ask for it right at the creation site. This is _explicit over implicit_
applied to memory --- a fiber that will recurse deeply requests the room it needs,
rather than relying on a hidden mechanism to rescue it. When the caller states no
preference, the configured default applies --- the `fiber.stack_size` knob,
128 KiB unless overridden. Lazy commit makes the address-space cost of a generous
default nearly free, while committed memory stays one page until a fiber actually
recurses, so the default errs large and the per-fiber parameter covers the
outliers.

== Handing Over the Processor --- the Context Switch

With each fiber owning a stack, switching from one to another is a small act. The
processor state that must survive the switch is not the whole machine --- it is
only the registers the calling convention requires a function to preserve, plus
the stack pointer itself. Save those from the running fiber into its control
block, load them from the fiber being resumed, and the processor is now running on
the other fiber's stack, in the middle of whatever it was doing when it last
paused. One routine does this.

```c
// Save the current context into `from`, restore `to`, and resume on `to`'s
// stack. Returns --- on `from`'s stack --- when some fiber later switches
// back into `from`.
void srn_fiber_swap(srn_fiber_ctx_t *from, srn_fiber_ctx_t *to);
```

The signature is worth reading carefully. A call to `srn_fiber_swap` does not
return in the usual sense; control leaves onto `to`'s stack and may not come back
for a long time, or ever. When it _does_ return --- on `from`'s stack, to the
instruction after the call --- it is because some other fiber has switched back
into `from`. From `from`'s point of view the world simply resumes, perhaps much
later, perhaps doing something completely different. This single routine is the
pivot the whole library turns on.

Because what must be saved is set by the architecture's calling convention,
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
  [WASM], [Asyncify or the stack-switching proposal, behind the same signature.],
)

Two details in the saved set are easy to forget and costly to omit. The
floating-point control registers --- `MXCSR` and the x87 control word on x86-64,
the FP control register on aarch64 --- carry rounding modes and exception masks
that belong to the fiber as much as any general-purpose register, and a switch
that skipped them would let one fiber silently change another's arithmetic. The
general-purpose sets are exactly the callee-saved registers of the respective C
ABIs --- including the frame pointer and, on aarch64, the return-address register
`x30` --- because the switch is, formally, a function call the C compiler must see
as preserving them. This routine is the _only_ assembly in the whole library;
every other line is plain C. Keeping the machine-dependent surface this small is
the small-composable-core principle paying off where it is hardest to honour.

=== The Bootstrap Fiber

A switch needs two parties --- a fiber to switch _to_ and a fiber to switch _from_.
The very first switch has a problem --- the thread that calls it is not running
inside any fiber we created; it is running on the operating system's own thread
stack. We solve this by adopting that thread as _fiber #0_, the bootstrap fiber.
It is a fiber object like any other, except that its stack is the thread's
original stack --- no region is mapped for it, and its stack is never freed, because
the library did not create it. Its only job is to be a valid `from` for the first
switch, so that starting up has the same shape as every switch after it --- one
rule, no special case for the very first time.

=== Entry and Exit Trampolines

A freshly created fiber poses the opposite problem. It has never run, so its saved
context cannot point at "the instruction after some earlier switch" --- there is
no earlier switch. So its first resume cannot just restore registers and return
into frames, because no frames exist yet. The fix is to set the new fiber's saved
stack pointer so that the first switch lands not in the middle of some function
but at the top of a small C trampoline. The trampoline runs on the fresh stack and
calls the fiber's entry function, building the first real frame itself.

```c
// Runs on the new fiber's stack the first time it is resumed. The assembly
// trampoline pops the fiber pointer the frame fabrication planted and calls
// this launcher. The result is type erased and a null result is legal.
[[noreturn]] static void srn_fiber_launcher(void *fiber_ptr) {
  srn_fiber_t *fiber = fiber_ptr;
  fiber->result = fiber->entry(fiber->ctx, fiber->arg);
  fiber->state  = SRN_FIBER_DONE;
  srn_fiber_switch_final(srn_fiber_worker_loop()); // switches away; never back
}
```

The exit is the trampoline's job too, and it is delicate for a matching reason.
When the entry function returns, it returns _into the trampoline_ --- but the
trampoline must not return in turn, because there is nothing beneath it to return
to; the stack below the trampoline is empty. So instead of returning, the
trampoline marks the fiber `DONE`, records its result, and switches away to the
scheduler, never to come back. A fiber's life thus begins and ends inside the
trampoline, and control never falls off the bottom of a fresh stack into frames
that were never there.

The entry function's shape is generic at this tier --- it takes an opaque argument
--- so the fiber library stands on its own, with no dependency on the value model
above it. Fibers produced by code generation wrap the Serene ABI, the uniform
signature every compiled Serene function presents, behind this same generic entry.

```c
srn_value_t *(srn_context_t *ctx, srn_value_t *argv, uint32_t argc);
```

so a fiber is, in the end, just a Serene function running on a stack of its own.
The trampoline is the only code that calls the entry function, so switching from
the generic shape to the ABI shape later costs nothing above it.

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
    note(c4 - 0.42, [`switch_final` #sym.dash.en finished, sp discarded])
  }),
  caption: [The life of a worker fiber. Every arrow is one `srn_fiber_swap`, which
  saves the leaving context's stack pointer and loads the target's; the shaded bar
  shows which side is running. The trampoline is reached only on the first entry ---
  every later resume returns to the point just after the worker's own swap.],
)

=== Telling the Sanitiser About the Switch

There is a subtle hazard in hand-rolling a stack switch, and Serene hits it
because the build enables `-fsanitize=address,undefined` by default.
AddressSanitizer keeps its own shadow picture of where the stack is and what is
live on it. When we swap stacks behind its back, that picture goes stale, and the
sanitiser starts reporting things that are not there --- false stack-overflow
reports, and spurious use-after-return complaints as a fiber resumes on a stack
the sanitiser thinks was abandoned. The fix is to tell the sanitiser about the
switch explicitly, wrapping the swap in two calls.

```c
// On the outgoing fiber, immediately before swapping to `to`:
__sanitizer_start_switch_fiber(&from->fake_stack, to->stack.limit,
                               srn_fiber_stack_size(to->stack));
srn_fiber_swap(&from->fiber_ctx, &to->fiber_ctx);
// Back on `from` after it is later resumed:
__sanitizer_finish_switch_fiber(from->fake_stack, NULL, NULL);
```

The `start` call tells the sanitiser that execution is about to move to `to`'s
stack, hands it the clean `[limit, start)` span the provider kept, and saves
the outgoing fiber's shadow bookkeeping in `from->fake_stack` for when it resumes.
The matching `finish` call, run once `from` is scheduled again, restores that
bookkeeping. The two calls must sit right around the swap --- `start` the last
thing before it, `finish` the first thing after. There is one special case. A
fiber that is finishing and will never resume passes a null `fake_stack_save` to
`start`, which tells the sanitiser to discard rather than save the dying fiber's
shadow stack. This is the case the exit trampoline hits when it switches away from
a `DONE` fiber. ThreadSanitizer has a matching set of calls ---
`__tsan_create_fiber`, `__tsan_switch_to_fiber`, `__tsan_destroy_fiber` --- which
will matter once real threads arrive under a multi-threaded scheduler. Making the
switch announce itself to the tooling is not an afterthought; it is the same
correctness-over-performance commitment carried into the build configuration,
where the cheap thing would be to silence the sanitiser and the correct thing is
to teach it.

== The Fiber Object and Its Life

Everything above comes together in one structure. A fiber is created, runs,
perhaps yields or parks and resumes any number of times, and eventually finishes.
That history is a small state machine of five states.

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

The transitions are few, and each one says something plain about the fiber.

#table(
  columns: (auto, auto, auto),
  inset: 8pt,
  align: left,
  table.header([*From*], [*To*], [*Trigger*]),
  [`NEW`], [`READY`], [creation enqueues the fiber],
  [`RUNNING`], [`READY`], [`yield`],
  [`RUNNING`], [`SUSPENDED`], [`suspend`],
  [`SUSPENDED`], [`READY`], [`ready`],
  [`READY`], [`RUNNING`], [scheduled],
  [`RUNNING`], [`DONE`], [entry returns],
)

Every legal thing a fiber can do is one of these six arrows. `DONE` is terminal,
nothing re-enters `NEW`, and anything not on the list cannot happen --- a fiber
cannot be readied while it runs, cannot run while it is parked, cannot leave
`DONE`. The difference between `READY` and `SUSPENDED` is the hinge of the whole
design. A `READY` fiber will run again on its own, while a `SUSPENDED` fiber will
run again only when some outside party calls `ready` on it. That difference is
what keeps the scheduler from needing to know _why_ a fiber waits, a point we
return to below.

The structure that carries this is mostly built from parts the earlier sections
already justified, which is a good sign the design hangs together.

```c
typedef struct srn_fiber_t {
  srn_fiber_ctx_t           fiber_ctx;   // saved SP + callee-saved registers
  srn_fiber_stack_t         stack;       // mapped stack + guard page
  _Atomic srn_fiber_state_t state;       // wakers CAS SUSPENDED -> READY
  srn_context_t            *ctx;         // GIVEN, not owned (see below)
  srn_fiber_entry_t         entry;       // entry function
  void                     *arg;         // argument handed to the entry
  srn_fiber_result_t        result;      // set on DONE; type erased, may be null
  srn_fiber_park_fn         park_commit; // one-shot suspend hand-off
  void                     *park_arg;
  void                     *fake_stack;  // sanitizer bookkeeping
  struct srn_fiber_t       *link;        // intrusive run/wait-queue link
  struct srn_fiber_t       *waiters;     // fibers blocked in wait_for
  struct srn_fiber_t       *reg_prev, *reg_next; // live-fiber registry links
  const char               *name;        // optional, for debugging
} srn_fiber_t;
```

The `fiber_ctx` is the register and stack-pointer snapshot the context switch
saves and restores; `stack` is the mapping with its guard page; `fake_stack` is
the sanitiser's bookkeeping; `result` is the single, type-erased way an entry
ends (failures travel inside it as values).
The `link` field is worth a note. A fiber is threaded directly onto whatever queue
it belongs to --- the run queue, a wait queue --- through this one embedded
pointer, so enqueueing and dequeueing allocate nothing, and a fiber is on at most
one such queue at a time, exactly as the state machine guarantees. One field,
`mem`, carries a contract important enough to set apart.

=== The Memory Contract

A fiber does not create or own a memory context. It is _given_ one --- usually the
`srn_context_t` already in use at the site that spawned it --- and everything it
allocates goes into whatever block that context points at. Borrowing rather than
owning is _explicit over implicit_ applied to a fiber's memory, and the decision
has consequences worth spelling out, because they are what keeps fibers cheap and
their results easy to hand back.

- The fiber never releases the context. Its lifetime belongs to whoever created
  it, not to the fiber.
- Several fibers may share one context. Their allocations interleave in the same
  block and all live until the owner releases it, which is exactly what you want
  for a group of fibers working together on one task.
- A fiber's `result` is allocated in that shared context, so it lives as long as
  the context does. There is no separate copy-to-escape step when a result
  outlives its producer; it was never anywhere it needed to escape from.

The contract on the caller is simple, and it is the caller's job to honour it. The
context handed to a fiber must outlive the fiber and every consumer of its results.
Lend a fiber a context that you free too early and you have a use-after-free. The
design stays simple by making that the caller's explicit responsibility. There is
one wrinkle that does not bite today but will later. When a multi-threaded
scheduler arrives and two fibers that share a context run on two operating-system
threads at once, they will bump-allocate into the same block at the same time. The
block already carries a spinlock --- the same kind of lock the engine uses to
guard its shared tables --- so this is _safe_. But it is a point of contention,
and it is the one place where the convenience of a shared context will have to be
weighed against the cost of fibers fighting over one allocator. We note it now and
revisit it then.

== The Scheduler

A scheduler is what gives fibers their turns, and Serene's is deliberately minimal.
An `srn_scheduler_t` owns the ready work and the registry of live fibers, and that
is nearly all of it. There is _no event loop_ inside it. The verb `srn_sched_run`
drains the ready work across its worker threads --- resuming each ready fiber in
turn, letting it run until it yields, parks, or finishes --- and returns once the
pool goes quiet. What happens when the work runs out is not the scheduler's
concern; the embedder, or the reactor, decides when more arrives. This restraint
is the point. The scheduler hands out turns; it does not own the program's outer
loop and does not assume it knows what the program is for. A scheduler that does
exactly one thing is a scheduler you can reason about completely.

=== Suspend, Wake, and Staying Out of the I/O Business

The core discipline of the scheduler is that it never knows _why_ a fiber waits.
It knows only three verbs.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Primitive*], [*Behaviour*]),
  [`srn_fiber_yield`], [Cooperative. Re-enqueue self at the tail and pick the next ready fiber; the yielding fiber runs again soon, of its own accord.],
  [`srn_fiber_suspend`], [Park self off the run queue. The fiber stays parked until an external `ready` wakes it.],
  [`srn_fiber_ready(f)`], [Move a suspended fiber back to `READY`. This is what "wake me when X happens" actually calls.],
)

The useful idiom --- _suspend, and wake me when X happens_ --- is built from
these, and that is where the design's restraint pays off. Before it parks, a fiber
hands its own handle to whatever party can detect X --- a timer that will fire, an
I/O reactor watching a descriptor, another fiber that will finish a piece of work.
Then it suspends. When X finally happens, that party calls `srn_fiber_ready` on
the handle, and the fiber rejoins the run queue. The fiber library provides the
mechanism of waiting and waking and nothing more; it has no opinion about what is
being waited _on_. This is the clearest expression in the whole design of a small,
composable rule set. Rather than list the reasons a fiber might wait and bake each
one into the scheduler, we provide one reason-agnostic pair, suspend and ready,
and let every concrete reason be built on top of it without the scheduler ever
learning the reason's name. It is also why there is no built-in event loop and no
I/O in the scheduler itself; the scheduler is, by design, agnostic to the reason
any fiber waits.

The whole surface is small enough to read at a glance.

```c
srn_scheduler_t   *srn_sched_init(srn_engine_t *engine);
void               srn_sched_run(srn_scheduler_t *sched, size_t nworkers);

srn_fiber_t       *srn_fiber_make(srn_context_t *ctx, srn_scheduler_t *sched,
                                  const char *name, srn_fiber_entry_t entry,
                                  void *arg, size_t stack_size);
void               srn_fiber_schedule(srn_fiber_t *fiber);
srn_fiber_t       *srn_fiber_spawn(srn_context_t *ctx,
                                   srn_fiber_entry_t entry, void *arg);
srn_fiber_t       *srn_fiber_spawn_copy(srn_context_t *ctx,
                                        srn_fiber_entry_t entry,
                                        const void *arg, size_t size);
void               srn_fiber_yield(void);
void               srn_fiber_suspend(srn_fiber_park_fn commit, void *arg);
void               srn_fiber_ready(srn_fiber_t *fiber);
srn_fiber_result_t srn_fiber_wait_for(srn_fiber_t *target);
srn_fiber_t       *srn_fiber_current(void);
```

`srn_fiber_make` carries the two contracts of the chapter in its signature. It
takes the borrowed `ctx` the new fiber will allocate into, and the explicit
`stack_size` the caller chooses. Creation and execution are separate steps.
`make` registers the fiber and leaves it `NEW`, so a caller wires up a whole
graph of fibers before anything runs, and `srn_fiber_schedule` makes one
runnable, exactly once. The spawn pair collapses the two steps with every
default chosen, the engine's scheduler, the configured stack, an
autogenerated name, and `srn_fiber_spawn_copy` additionally copies the
argument into the fiber's context, so the argument's lifetime is the fiber's
own rather than the caller's stack frame. `srn_fiber_wait_for` is the one verb not yet
seen, and it is no new mechanism but a combination of the two above --- the waiting
fiber suspends itself until the target reaches `DONE`, and the target, as the last
thing it does before finishing, calls `ready` on its waiter and hands back the
`result`. `srn_fiber_current` reports the fiber running on the calling worker ---
a thread-local read.

== The Work-Stealing Deque

Fibers are spread across worker threads without a central bottleneck by the
classic method. Each worker owns its own run queue, and an idle worker _steals_
from a busy one. The queue is a #emph[Chase--Lev work-stealing deque] --- a fixed
ring of ready fibers with two ends, where the owning worker works one end and
thieves take from the other. Besides the per-worker deques, the scheduler keeps a
single shared global queue, which is both the overflow and the place fibers enter
from outside any worker.

This rests on one thing the design leaves out. A fiber stores no pointer to the
operating-system thread running it. It does not belong to a worker; which worker
runs it is decided fresh each time it is scheduled, never baked into the fiber.
That is what lets a fiber created on one worker be stolen and run on another. The
shared-context contention noted in the memory contract is the one place this
reaches back and touches another choice --- the block's spinlock keeps concurrent
allocation through a shared context correct.

Two signed, monotonically increasing counters index a worker's ring --- `bottom`,
the owner's end, and `top`, the thieves' end. The live slot for an index is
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

Because the owner alone touches `bottom`, the common path --- a busy worker
pushing and popping its own work --- is lock-free and contends with no one. A
thief reaches across to `top`, the opposite end, so owner and thief collide only
over the one remaining element when the deque is nearly empty. That single race is
settled by a sequentially-consistent fence and a compare-and-swap on `top`. `pop`
and `steal` both try the CAS, and exactly one succeeds. The counters are signed on
purpose --- the owner's `pop` briefly computes `bottom - 1`, which on an empty
deque must read as _empty_ rather than wrap to a huge value.

Getting that race right on a weakly-ordered processor (ARM, not just x86, whose
strong model would hide the bug) is the whole subtlety, and it is not ours to
reinvent. The implementation follows the published, machine-checked formulation.

- David Chase and Yossi Lev, #emph[Dynamic Circular Work-Stealing Deque], SPAA 2005 --- the
  original algorithm. #link("https://doi.org/10.1145/1073970.1073974")[doi.org/10.1145/1073970.1073974]
- Nhat Minh Lê, Antoniu Pop, Albert Cohen and Francesco Zappa Nardelli, #emph[Correct and
  Efficient Work-Stealing for Weak Memory Models], PPoPP 2013 --- the C11-atomics version
  with the exact fences, which is what the code implements.
  #link("https://doi.org/10.1145/2442516.2442524")[doi.org/10.1145/2442516.2442524]

A worker looks for work in a fixed order --- its own deque first, then the global
queue, then a steal from each peer in turn. Work produced while a fiber runs --- a
yield, a spawn, a wake --- is pushed onto the running worker's own deque, keeping
it close to the data it just touched; work entering from outside a worker, or
spilling from a full deque, goes to the global queue. The single shared lock the
scheduler still holds guards only that global queue and the parking of idle
workers, never the hot path, where each worker runs from its own deque untouched
by the others.

== The Reactor

The scheduler stays out of the I/O business on purpose, but few programs never
wait on the outside world. Something has to watch descriptors and clocks and turn
their events into the `ready` calls the scheduler understands. That something is
the _reactor_, and the same discipline that shaped the scheduler shapes it too.
The reactor is a wake source and nothing more. It connects the operating system to
the fibers by calling `srn_fiber_ready` when an awaited event arrives, and it does
so without the scheduler ever learning what was awaited. The scheduler leaves the
pumping of its queue to an outside agent; the reactor is that agent --- a separate
part, not stitched into the scheduler's core.

=== Completion, Not Readiness

There are two ways an I/O facility can talk. A _readiness_ interface --- the shape
of `epoll` and `kqueue` --- tells you _when_ a descriptor could be read or written
and leaves the syscall to you. A _completion_ interface --- the shape of `io_uring`
and IOCP --- takes the whole request, _read these bytes into this buffer_, and
tells you when it is _done_. Serene's reactor presents a completion interface,
because completion is the model that fits fibers. A fiber says "read this,"
suspends, and gets back a finished result, with no second step where it must
remember to do the read itself.

The model is not the mechanism. Underneath the completion-shaped surface sits a
_backend_, chosen for the platform, and the surface is the same whether that
backend is really completion-based or only readiness-based. A readiness backend
just does the translation the caller would otherwise do. It arms the descriptor,
and when the kernel signals readiness it does the transfer itself and posts the
finished result. So the contract is the common subset every platform can support;
anything one backend offers and another cannot stays private to that backend and
never surfaces. Which kernel facility noticed an event is hidden from the fibers
exactly as the reason a fiber waits is hidden from the scheduler --- the same
restraint, one level down.

=== A Thread of Its Own

The reactor runs on its own operating-system thread, outside the pool of workers
that run fibers. The analogy is `io_uring`'s own --- the reactor plays the part the
kernel plays there. Workers hand it requests and collect finished results; the
reactor does the waiting and the syscalls and produces the results, and ---
importantly --- it never runs a fiber. This costs one thread, but that thread
spends nearly all its life blocked in a single wait, so the cost is a _parked_
thread, which is to say almost nothing.

The reactor runs on its own between nudges. It sleeps in its wait until one of
three things wakes it --- an event it was watching for, a timer it was counting down,
or a _nudge_ from a worker that has just handed it new work. A worker submits by
placing a request on its channel and then poking the reactor's own wake
descriptor. The reactor cannot see a freshly placed request while asleep, so the
poke is what brings it back --- to drain the new work, arm the new descriptor or
insert the new timer, and return to waiting. It does not spin watching for work,
which would trade the parked thread for a busy one and buy nothing.

=== Channels

A worker and the reactor talk through a _channel_ --- a pair of queues, one carrying
requests toward the reactor and one carrying finished results back. There is one
channel per worker, and a channel's identity is just the worker's --- the
`channel_id` and the worker number are the same number. The reactor owns every
channel's queues and is solely responsible for their correctness; a worker holds
only the small integer that names its channel and never touches a raw queue. This
is the encapsulation the deque got, one part further out --- the hard concurrency
lives in one place, behind a handle.

Each request carries an opaque datum --- the _fiber data_ --- that the reactor
passes through untouched. It rides in on the submission and comes back out on the
completion, and the reactor never looks inside it. It is the pointer by which a
finished result finds the fiber that was waiting. No separate, stable identifier
is needed to survive work stealing, because a fiber waiting on I/O is suspended and
so off every queue. It cannot be stolen while its operation is in flight, the
completion always returns to the channel that submitted it, and the fiber it
belongs to is exactly where it was left. The routing key a shared queue would have
needed never comes up.

#figure(
  cetz.canvas(length: 0.85cm, {
    import cetz.draw: *

    // A worker on the left, the reactor in the middle, the kernel on the right.
    rect((0, 1.3), (2.6, 3.1))
    content((1.3, 2.2), [Worker])

    rect((5.4, 0.9), (8.2, 3.5))
    content((6.8, 2.2), [Reactor thread])

    rect((9.6, 1.3), (11.4, 3.1), fill: luma(240))
    content((10.5, 2.2), [kernel])

    // The channel: a submission queue toward the reactor, a completion queue back.
    line((2.6, 2.7), (5.4, 2.7), mark: (end: ">"), stroke: luma(90))
    content((4.0, 3.0), text(size: 9pt)[SQ (submit)])

    line((5.4, 1.7), (2.6, 1.7), mark: (end: ">"), stroke: luma(90))
    content((4.0, 1.4), text(size: 9pt)[CQ (complete)])

    // Reactor drives the kernel and is roused when the operation is ready.
    line((8.2, 2.4), (9.6, 2.4), mark: (end: ">"), stroke: luma(90))
    line((9.6, 2.0), (8.2, 2.0), mark: (end: ">"), stroke: luma(90))
    content((8.9, 2.72), text(size: 8pt)[arm])
    content((8.9, 1.63), text(size: 8pt)[ready])
  }),
caption: [A single worker's channel. Each worker has a submission queue and a
completion queue; the reactor takes submissions, drives the kernel, and posts each
finished result back to the channel it came from. There is one channel per worker,
and the fiber data on a request comes back on its completion.],
)

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Operation*], [*What it is*]),
  [Timer], [Wait out a deadline; no descriptor. Completes when the time arrives.],
  [Read / write], [Transfer bytes to or from a descriptor. Completes when the transfer finishes or fails.],
  [Accept / connect], [Establish stream connections: take a pending peer off a listener, or complete an outbound connect once the socket is ready.],
  [Recvfrom / sendto], [Datagram transfers with an explicit peer address.],
  [Recvmsg / sendmsg], [Scatter/gather and ancillary-data transfers through a `msghdr`.],
  [Poll], [Wait for readiness only, no transfer; the gateway for timerfd, signalfd, eventfd and friends.],
  [Cancel], [Stop one in-flight operation, named by its fiber data; it completes as cancelled.],
  [No-op], [Completes at once; the way the submit-and-complete path is exercised on its own.],
)

=== Waking Without Knowing

When the reactor finishes an operation it puts the result on the owning channel
and then tells the scheduler that _that channel has events_ --- nothing more. It
calls a single hook, `notify(channel_id)`, and the scheduler decides what that
means. The reactor knows channels; it does not know workers, parking, or how a
sleeping thread is woken. The scheduler owns the map from channel to worker and the
wake primitive, and hides both behind the hook. This keeps the reactor as unaware
of scheduling as the scheduler is of I/O --- neither side knows the other's
business, both ways across the boundary.

A result is collected in one of two ways, one for each state a worker can be in. A
worker that is _running_ drains its own completion queue as a normal step of its
loop --- a cheap read of a queue it already owns, needing no notification at all. A
worker that has gone to sleep with nothing left to run cannot drain anything; for
it, the notification is the only thing that wakes it. So the notification exists
for exactly one purpose --- to wake a _parked_ worker. As with every wake in this
design it must be free of the lost-wakeup race --- a worker, as it parks, commits
only after confirming its completion queue is empty and no notification is pending,
so a result that lands the instant it falls asleep is never lost.

=== Time

A timer is just an operation with no descriptor. The reactor keeps the pending
timers in a heap ordered by deadline, and each time it is about to wait it sets its
timeout to the nearest deadline --- or to forever, when no timer is pending. A
newly submitted timer whose deadline falls sooner than the current wait allows
needs no special handling. The same nudge that announces a new descriptor announces
it, the reactor inserts it, recomputes the nearest deadline, and waits again on the
shorter interval. "A sooner timer" is not a case to handle; it falls out of
recomputing the timeout on every pass.

=== Order

Completion interfaces raise a worry about ordering. If two writes to a socket can
finish in either order, the bytes could interleave. For a single fiber the worry
goes away, because the blocking shape of the surface lets a fiber have only one
operation in flight at a time --- it submits a write, suspends, and cannot submit
the next until the first has completed. So the reactor never holds two of one
fiber's operations at once, and there is nothing to reorder. Two _different_ fibers
sharing one descriptor can of course interleave, but that is an ordinary race over
a shared resource, to be settled by whatever higher-level object owns the
descriptor, not by the reactor covering it up.

=== Stopping

The reactor changes what it means for the system to be done. The scheduler alone
could stop the moment no fiber was ready, but a fiber suspended on I/O is not ready
and yet must not be abandoned --- its result is still coming. So the quiescence
condition gains a clause. The system is finished only when no fiber is runnable
_and_ no operation is in flight, the latter tracked by a single count the reactor
keeps. Three situations follow.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Situation*], [*What happens*]),
  [Quiescent], [Nothing runnable, nothing in flight --- the natural end. Everything is torn down.],
  [Graceful], [A stop is requested mid-flight (a signal, say). New submissions are refused --- a fiber that asks to wait is handed a cancelled result and unwinds --- while operations already in flight are allowed to finish and their fibers to drain. When the last one completes, the graceful case has turned into the quiescent one.],
  [Forced], [The abrupt stop. The reactor thread may be inside a syscall, where nothing outside can cleanly unwind it, so little is promised beyond letting the process end and the operating system reclaim what remains.],
)

The graceful drain finishes only as its in-flight operations do. An operation that
never completes on its own --- a read on a connection that stays silent, a long
timer --- is bounded by _cancelling_ it, the subject of the next section.

Two calls drive these endings from outside. `srn_sched_drain` asks for the graceful
wind-down. It blocks new submissions and lets the operations already in flight
finish, so the pool reaches quiescence on its own. `srn_sched_stop` is blunter --- it
stops the workers at the next clean boundary between fibers and leaves any
still-queued fibers unrun, to be cleaned up when the subsystem is torn down. Neither
call blocks, and both are safe to call from another thread or a fiber. Neither is
async-signal-safe, and by design. A runtime that owns an event loop folds signals
into it rather than promising handler safety call by call. A signal-initiated
shutdown routes the signal into ordinary thread context first --- a dedicated
thread in `sigwait`, or a `signalfd`-style registration with the reactor --- and
calls `stop` or `drain` from there.

=== Cancelling an Operation, Versus a Fiber

A line the rest of the design leans on is worth stating plainly. The reactor knows
only operations, so the most it can cancel is _one operation_ --- named by its fiber
data, an in-flight operation is stopped and delivered as a cancelled result to
whatever waited on it. Cancelling a _fiber_ is a larger idea, and not the reactor's
to do. A fiber suspended on I/O is cancelled by cancelling the operation it waits
on; a fiber busy on the processor is cancelled by setting a flag it reads at its
next suspend point. Either way the fiber unwinds itself --- cooperatively, since C
offers no way to unwind through frozen frames --- and the reactor's per-operation
cancel is one of the two ways the scheduler cancels a fiber. The reactor cancels
operations; the scheduler cancels fibers.

== Fiber I/O

The reactor is the engine; this is the surface a fiber actually calls. It is the
third tier of the design --- the blocking-shaped wrappers --- and the only part
that knows both the fiber world and the reactor. Everything above turned kernel
events into `ready` calls; this hides that machinery behind a call that reads like
ordinary code.

=== The Call That Looks Like It Blocks

From inside a fiber, I/O reads like plain code, one statement after another. A
fiber calls `srn_fiber_read`, and the bytes are there when the call returns.
Nothing at the call site shows that the fiber was parked and its worker ran other
fibers in the meantime. This is the scheduler's _suspend, and wake me when X
happens_ idiom, with I/O as the X, wrapped so closely that the suspension is out of
sight. There are no callbacks and no second colour of function; a fiber that does
I/O looks like one that does not.

The care is in the wrapping. The call builds its request on the fiber's own stack
and then suspends. The request is handed to the reactor not before the suspension
but _inside_ it, in the park-commit the worker runs once the fiber is off its
stack. This is the ordering that makes `suspend` race-free. The fiber is fully
parked before anything can wake it, so a completion cannot arrive while it is only
half parked. The request carries a pointer to a small _waiter_ on that parked
stack. When the completion comes back on the worker's channel, the worker copies
the result into the waiter and calls `srn_fiber_ready`; the fiber then resumes
where it suspended, reads its result off its own stack, and returns.

=== A Result That Carries Its Error

The surface does not copy the system calls beneath it. A system call reports
failure out of band, through a shared `errno` the caller has to remember to check.
Serene's I/O returns a _fallible value_ instead --- either the operation's result or
the error that replaced it. The error travels with the data it describes, and
success is just the absence of an error, checked in one place. A call with nothing
to report on success, such as a connect or a sleep, returns only that --- the error,
or nothing.

The errors are neutral. A failure is named by a tag that means the same on every
platform --- a refused connection, a reset peer, a broken pipe --- not by a raw
`errno` number whose value changes between systems. Only the backend touches the
platform, so only the backend translates. It maps the operating system's error to
one of the neutral tags, so a fiber handles a refused connection the same way
whether it came from `epoll` on Linux or a completion backend elsewhere. The same
rule that keeps the reactor from knowing about fibers keeps this surface from
knowing about the platform. A few of its calls --- create a socket, bind, open a
file --- wait on nothing and never touch the reactor; they are thin wrappers over
the plain system call that share only the same way of reporting failure, so a
caller sees one convention across the whole surface.

=== Files the Reactor Cannot Watch

One kind of descriptor defeats a readiness backend. `epoll` and `kqueue` answer the
question _is this ready yet_, but a regular file is always ready. There is no moment
of readiness to wait for, and arming a file for it is either an error or a no-op. A
readiness backend cannot serve a read of a file the way it serves a read of a
socket.

So the surface checks the descriptor first. When the backend cannot poll files and
the descriptor is a regular file --- or a block device, or a directory --- the read
or write runs synchronously, on the worker itself, and never reaches the reactor.
For that moment the worker is just busy, as it is while running a fiber busy on the
processor; the operation does not suspend and does not count against the number of
operations in flight that quiescence watches. A completion backend such as
`io_uring` has no such gap, serves files directly, and skips this detour.

The cost is plain. The worker's thread is blocked for the length of the syscall,
and with a single worker that is the whole pool. This is an accepted trade-off for
now. The next step --- a small pool of threads for blocking work, so that file I/O
concurrency no longer depends on the number of workers and one slow read cannot
stall the rest --- is designed but left until a real file workload needs it.

== Summary

The design comes down to a small set of commitments.

#table(
  columns: (auto, auto),
  inset: 8pt,
  align: left,
  table.header([*Aspect*], [*Choice*]),
  [Execution model], [Stackful, cooperative],
  [Stack size], [Fixed; no growth],
  [Overflow], [Guard page; deterministic fault],
  [Stack memory], [`mmap` + `mprotect` (POSIX), behind a provider interface],
  [Scheduler], [M:N work-stealing --- per-worker Chase--Lev deques, a shared global queue, idle workers steal],
  [I/O], [A separate completion-based reactor on its own thread; the scheduler itself stays reason-agnostic],
  [Sanitiser], [`__sanitizer_*_switch_fiber` around every switch],
  [Fiber memory], [Given a `srn_context_t`; not owned],
  [Language surface], [Out of scope; a layer over spawn, suspend, ready, and wait_for],
)
