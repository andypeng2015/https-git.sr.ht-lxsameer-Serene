// LSC --- lxsameer's Serene Compiler.
// Implementation-level details, kept out of the language specification: the
// specification describes Serene's design, while these notes describe how the
// compiler realises it.

#set page(paper: "a4", margin: auto)
#set heading(numbering: "1.")

= Implementation Considerations

== JIT Compilation

During type checking, expressions can be JIT-compiled for fast normalization:
- Compile $e$ to native code
- Execute to get normal form
- Reify back to term representation

== Closure Representation

At runtime, closures capture their environment:

```
Closure = {
  code: Function,
  env: Environment
}
```

== Pattern Matching Compilation

Pattern matches compile to decision trees:
1. Test constructor tags
2. Branch to appropriate case
3. Extract fields
4. Bind pattern variables

== Blocking Foreign Calls

A fiber may call a foreign function that blocks --- a synchronous read, a name
lookup, a lock acquisition. The call runs on the worker's operating-system
thread, so it blocks that whole worker: while it is in the call, the worker
cannot run, steal, or yield any of its other fibers. With $M$ workers one
blocking call removes a worker from rotation, and if enough workers block while
the fibers that would release them sit in the blocked workers' queues, the
scheduler deadlocks.

The reactor does not address this. The reactor turns asynchronous operations the
runtime issues itself into completions; it has no purchase on an opaque foreign
function that blocks inside a synchronous syscall. A blocking call cannot be made
non-blocking --- it must block some thread. The only choice is which thread: a
cooperative worker, or a thread that is allowed to block.

Two approaches address it.

=== Transparent handoff

The runtime instruments every foreign-call boundary and, when a call blocks,
hands the worker's scheduling slot to another operating-system thread (spawned or
drawn from a spare pool), leaving the blocked thread parked in the call. This is
Go's model for cgo and syscalls (`entersyscall` / `exitsyscall`). It is
transparent to the programmer, but it requires instrumentation on every foreign
crossing, an elastic thread pool, and a scheduler that can detach a worker
mid-call. It is also implicit, which sits poorly with explicit control.

=== Explicit offload

Workers never block. A blocking call is run on a separate, elastic offload pool;
the calling fiber suspends, and when the pool thread finishes it wakes the fiber
through `srn_fiber_ready` --- the same seam the reactor uses. This is the model
of Tokio's `spawn_blocking` and libuv's work queue. The offload pool is the
reactor's sibling: the reactor turns asynchronous IO into completions, the pool
turns blocking calls into completions, and both feed the one wake seam.

Explicit offload is the better fit:

- It preserves the invariant that workers never block, which structurally
  prevents the deadlock --- there is always a live worker to run the fiber that
  releases a blocked one.
- It introduces no new mechanism, reusing suspend and ready.
- It composes with the foreign-interface effect system. A blocking binding is
  declared with a blocking effect; the type system propagates it; the runtime
  routes effectful calls to the offload pool and runs pure or fast calls inline.
  "Do not block a worker" becomes a property the type system enforces rather than
  a convention left to the programmer.

The residual hazard is a binding declared pure that in fact blocks; such a call
still stalls a worker. This is the boundary the unsafe foreign interface already
owns.

The offload pool is a subsystem separate from the reactor. The reactor's design
does not depend on it; the two share only the `srn_fiber_ready` wake seam.
