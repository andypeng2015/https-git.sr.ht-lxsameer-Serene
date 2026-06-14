+++
title = "About"
description = "What Serene is, its quantities, and the principles that shape its design."
template = "page.html"
+++

Serene is _not_ a Lisp dialect. It is purely functional with no imperative
constructs: every function is curried, and zero-argument functions do not exist.
Types and values share one language — there is no statement/expression
distinction and no separate type-level sublanguage.

## Quantities

Serene's type system is Quantitative Type Theory (QTT). Quantities on binders
track how each value may be used:

- `0` — **erased**, exists at compile time only
- `1` — **linear**, used exactly once
- `ω` — **unrestricted**, the default

## Design principles

These are priority-ordered; higher principles win when they conflict.

1. **Correctness over performance** — decidable, terminating type checking, memory
   safety, total functions, and no runtime errors for well-typed programs.
2. **Mathematical simplicity** — a single powerful dependent function type (Π),
   unified types and values, and designs with lower information entropy.
3. **Small, composable rules** — a minimal core where each rule serves one clear
   purpose, with no special cases or ad-hoc magic.
4. **Proofs as programs** — Curry–Howard throughout: types are specifications,
   terms are their implementations.
5. **Explicit over implicit** — predictable, decidable inference, explicit
   evaluation order, and no hidden allocations or side effects.
6. **Phase distinction** — types exist exclusively at compile time; there is no
   runtime type information by default, and macros and staging are explicitly
   marked.

## Design goals

- Values in Serene are normal forms.
- Serene is eager.
- All lisp symbols are constructors.
- Serene is dependently typed.
- Evaluation means normalizing expressions.
- A lisp on top of Π, Σ, and identity types.
- Constructors and type constructors are just functions.
- Russell's universes are the default; Tarski universes are available.

## A taste of the syntax

The surface syntax is lispy, but the semantics are those of a dependent type
theory: evaluation is normalization, and values are expressions already in
normal form.

```clojure
;; Definitions bind a name to an expression.
(def main (fn () 4))

;; Functions are curried by default.
(def add (fn (x y) (+ x y)))
```
