+++
title = "Overview"
description = "How the Serene compiler and runtime fit together — a big-picture tour for developers."
template = "page.html"

[extra]
mermaid = true
+++

**Serene is going to be a self-hosted compiler** — its real compiler will be
written in Serene itself. To get there we first need to bootstrap, and that is
what we are building right now: the **stage-0 compiler**, a throwaway whose only
job is to compile enough of Serene to write the self-hosted compiler in.

This is a big-picture tour of how that stage-0 compiler is put together: the
compiler front end (`lscz2`, written in Idris2), the C **runtime**, and how the
two are meant to meet to form a working compiler.

> **Forward-looking.** This describes the *intended* architecture, assuming the
> in-progress pieces are finished. Several parts — most of the backend, the
> compiler↔runtime bridge, and large chunks of the type checker — are still
> under construction today. Read this for the shape of the system, not its
> current state. Sections that lean on unfinished work are marked _(in progress)_.

## The shape of stage 0

The stage-0 compiler (`lscz`, "lxsameer's serene compiler") is a deliberate
throwaway: its only job is to compile enough of Serene that Serene can be
written in itself. It has two halves — a front end that produces **well-typed
core terms**, and a runtime those terms ultimately *run on*. The bridge between
them is codegen plus a small ABI.

{% mermaid() %}
flowchart TB
  src["`Serene Source`"] --> core
  subgraph FE["`Front end — lscz2 (Idris2)`"]
    core["`Typed core terms (QTT)`"]
  end
  subgraph RT["Runtime — C (libserene.runtime.a)"]
    rt["Values · data structures · memory · fibers · JIT · FFI"]
  end
  core -->|bridge| rt
  rt --> prog["A linked, runnable Serene program"]
{% end %}

## The front end: `lscz2`

The front end is a pipeline of small, total passes. Each stage narrows the
representation: free-form text becomes structured syntax, syntax becomes a
high-level expression tree, and that tree is elaborated down to a tiny, fully
explicit core.

{% mermaid() %}
flowchart TD
  s["source.srn"] -->|"Serene.Reader"| syn["Syntax (raw forms)"]
  syn -->|"HighLevel.Semantic"| expr["HighLevel.Expr"]
  expr -->|"elaborator"| tt["TT.Term — core (Π, universes, QTT)"]
  tt -->|"TT.Checker (bidirectional)"| ok["Well-typed core term"]
{% end %}

- **Reader** (`Serene.Reader`) reads source into `Syntax` — Serene is homoiconic,
  so this is a Lisp reader, not a bespoke grammar.
- **Semantic analysis** (`Serene.HighLevel`) turns `Syntax` into a high-level
  `Expr`: it desugars surface forms, resolves names, and attaches metadata.
- **Elaboration** lowers `Expr` into the core term language (`Serene.TT.Term`),
  making everything explicit — including the parts the programmer left implicit.
- **The checker** (`Serene.TT.Checker`) is **bidirectional**: it alternates
  between *checking* a term against a known type and *inferring* a type from a
  term, normalizing as it goes. _(in progress)_

### The core: Quantitative Type Theory

The core language is small on purpose. Everything reduces to a single dependent
function type (`Π`), a universe hierarchy, and a **quantity** on every binder
that says how a value may be used:

| Quantity | Meaning |
| --- | --- |
| `0` | **erased** — exists only at compile time, never at runtime |
| `1` | **linear** — used exactly once |
| `ω` | **unrestricted** — the default; used freely |

Quantities are what let types disappear at runtime (they are `0`-use) and what
will eventually let the compiler reason about resources. Evaluation *is*
normalization: a value is just a term already in normal form.

## The graph

Namespaces are not compiled in isolation; they live in a **graph**
(`Serene.Graph`). Each namespace is a node, definitions are terms hanging off
it, and once a term is checked it is evaluated and the resulting **value** is
written back into the graph.

{% mermaid() %}
flowchart LR
  subgraph G["Serene.Graph"]
    f["namespace A — def f : T = e"] -->|"check + evaluate"| v["value of f"]
    v --> g["namespace B — def g = … f …"]
  end
{% end %}

This is what makes dependent typing tractable: type checking a later definition
can *run* an earlier one, because its value is already sitting in the graph.

## The runtime

The runtime is a static C library (`libserene.runtime.a`) that compiled Serene
code links against. It owns everything that has to exist at run time.

{% mermaid() %}
flowchart TD
  subgraph RT["Serene runtime (C)"]
    direction TB
    a["Engine / Context — long-lived state, allocation + lookup scope"]
    b["Object model — values, symbols, keywords, strings, namespaces"]
    c["Persistent data — lists · seqs (vector trie) · maps (HAMT)"]
    d["Memory manager (mm) — block-based allocator (no tracing GC)"]
    e["Concurrency — fibers · M:N work-stealing scheduler · reactor"]
    j["JIT / ABI / FFI — run compiled code; call into C"]
    a --- b --- c --- d --- e --- j
  end
{% end %}

- **Object model & data structures.** Serene values are immutable. The runtime
  ships persistent collections — cons lists, a vector-trie `seq`, and a
  HAMT-backed `map` — so "updates" share structure instead of copying.
- **Memory.** Allocation goes through a block-based **memory manager** (`mm`)
  rather than a tracing GC; the long-term plan is precise, quantity-informed
  reclamation.
- **Concurrency.** The runtime has stackful **fibers** multiplexed over OS
  threads by an **M:N work-stealing scheduler**, with an `io_uring`-based
  reactor for non-blocking IO. _(reactor in progress)_
- **Execution.** A **JIT** runs code at compile time (for the evaluator), and an
  **ABI/FFI** layer lets Serene call C and vice versa.

See the [runtime API reference](/runtime/) for the concrete types and functions.

## Connecting the two halves

The front end produces typed core terms; the runtime knows how to *hold values
and run code*. Two paths bridge them, and they share one value representation:

1. **Compile-time evaluation.** Normalization during type checking needs to
   actually reduce terms. The interpreter (and, for speed, the runtime's JIT)
   evaluates core terms into runtime **values**, which flow back into the graph.
2. **Code generation _(in progress)_.** The backend (`Serene.Compiler.Backend`)
   lowers `0`-erased, fully-checked core terms to native code (via LLVM) or
   WebAssembly. Emitted code is just calls into the runtime's object model,
   data structures, and scheduler.

{% mermaid() %}
flowchart TD
  subgraph FE["Front end (lscz2)"]
    chk["Reader → Semantic → Elaborate → Check  ⇒  typed core terms"]
  end
  chk -->|"erase 0-use, Backend lowers to native / wasm"| obj["Object code"]
  obj -->|"link"| exe["Self-contained Serene executable"]
  subgraph RT["Runtime (C)"]
    rt["values · collections · mm · fibers · JIT · FFI"]
  end
  obj -.->|"calls"| rt
{% end %}

Because types and proofs are erased (quantity `0`), what reaches the runtime is
ordinary first-order code over the runtime's value model — no types travel to
run time. That erasure boundary is exactly where the front end ends and the
runtime begins.

## Where things stand

A rough map of what exists versus what this overview assumes:

- **Working today:** the reader, high-level/semantic layer, the core term
  language and elaborator skeleton, the namespace graph, and a substantial slice
  of the C runtime (object model, persistent data structures, memory manager,
  fibers, and the work-stealing scheduler).
- **In progress / assumed complete here:** the full bidirectional type checker,
  the reactor, the codegen backend, and the compiler↔runtime bridge that turns
  checked terms into a linked executable.

When those land, the pieces above form the complete stage-0 compiler — the one
we then use to write Serene's real, self-hosted compiler.
