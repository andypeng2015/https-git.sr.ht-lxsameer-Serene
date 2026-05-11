= Namespaces as Compilation Units

== Overview

Namespaces in Serene serve two purposes:
1. *Organization* --- Group related definitions and avoid name conflicts
2. *Compilation* --- Define the unit of compilation and dependency tracking

Each namespace is a separate compilation unit with explicit dependencies declared through imports.

== Namespace Structure

=== Basic Structure

Each namespace corresponds to exactly one source file:

```lisp
;; File: data/list.serene
(namespace data.list
  ;; Imports must come first
  (import core)
  (import data.maybe :as maybe)

  ;; Then definitions
  (deftype (: List (-> (U 0) (U 0))) (: a (U 0))
    (: nil (List a))
    (: cons (-> a (List a) (List a))))

  (def (: map (∀ [(: a (U 0)) (: b (U 0))]
               (-> (-> a b) (List a) (List b))))
    ...))
```

=== File-Namespace Correspondence

- File path must match namespace: `data/list.serene` $arrow.r$ `data.list`
- One namespace per file, one file per namespace
- The `namespace` form must be the only top-level form in the file

```lisp
;; File: math/vector.serene
(namespace math.vector ...)  ; ✓ OK

;; ERROR: Multiple namespaces in one file
(namespace math.vector ...)
(namespace math.matrix ...)  ; ✗ ERROR

;; ERROR: Top-level forms outside namespace
(import something)           ; ✗ ERROR
(namespace math.vector ...)
```

== Imports and Dependencies

=== Import Declarations

Imports declare dependencies and must appear at the start of a namespace:

```lisp
(namespace my.app
  ;; All imports first
  (import core)
  (import data.list [List cons nil])
  (import algorithm.sort :as sort)
  (import utils [compose])

  ;; Then definitions
  (def main ...))
```

=== Dependency Graph

Imports form a directed acyclic graph (DAG):
- No circular dependencies allowed
- Compilation order follows topological sort
- Changes trigger recompilation of dependents

```lisp
;; data.list imports nothing (except core)
;; data.list.extra imports data.list
;; my.app imports both

;; If data.list changes:
;; - data.list recompiles
;; - data.list.extra recompiles (depends on data.list)
;; - my.app recompiles (depends on both)
```

=== Import Forms

All imports have the same basic forms as before:

```lisp
(import data.list)               ; Import with prefix
(import data.list :as l)         ; Import with alias
(import data.list [List cons])   ; Import specific names
(import data.list [List] :as l)  ; Combined form
```

== Compilation Model

=== Separate Compilation

Each namespace compiles independently:

1. *Parse* --- Read namespace file
2. *Resolve imports* --- Load imported namespace interfaces
3. *Type check* --- Check all definitions
4. *Generate code* --- Produce MLIR/LLVM for namespace
5. *Export interface* --- Save public names and types

=== Interface Files

After compilation, each namespace produces an interface:

```lisp
;; data/list.seri (interface file)
(interface data.list
  (: List (-> (U 0) (U 0)))
  (: nil (∀ [(: a (U 0))] (List a)))
  (: cons (∀ [(: a (U 0))] (-> a (List a) (List a))))
  (: map (∀ [(: a (U 0)) (: b (U 0))]
           (-> (-> a b) (List a) (List b)))))
```

=== Incremental Compilation

Only recompile what's necessary:
- If implementation changes but interface doesn't $arrow.r$ only recompile that namespace
- If interface changes $arrow.r$ recompile namespace and all dependents
- Track fine-grained dependencies for minimal recompilation

== Namespace Rules

=== No Forward References

Within a namespace, definitions must appear before use:

```lisp
(namespace example
  (def y (+ x 1))  ; ERROR: x not defined yet
  (def x 5))

(namespace example
  (def x 5)
  (def y (+ x 1))) ; OK: x defined before use
```

Mutual recursion requires explicit declaration:

```lisp
(namespace example
  ;; Declare mutually recursive group
  (mutual
    (def (: even (-> Nat Bool))
      (λ [(: n Nat)]
        (match n
          [zero true]
          [(succ m) (odd m)])))

    (def (: odd (-> Nat Bool))
      (λ [(: n Nat)]
        (match n
          [zero false]
          [(succ m) (even m)])))))
```

=== Export Control

All definitions in a namespace are public, but we can document intended API:

```lisp
(namespace data.list
  ;; Public API
  (def (: map ...) ...)
  (def (: filter ...) ...)

  ;; Internal helpers (prefix with _ by convention)
  (def (: _helper ...) ...)
  (def (: _unsafe-index ...) ...))
```

== Standard Namespaces

=== The `core` Namespace

Always implicitly imported, contains:

```lisp
(namespace core
  (: U (-> Nat (U 1)))           ; Universe constructor
  (: -> (-> (U n) (U n) (U n)))   ; Function type
  (: ∀ ...)                       ; Dependent function type
  (: ≡ ...)                       ; Equality type
  (: Nat (U 0))                   ; Natural numbers
  (: Int (U 0))                   ; Integers
  ;; ... other built-ins
)
```

=== Standard Library Organization

```
stdlib/
  core.serene
  data/
    list.serene
    vector.serene
    maybe.serene
  control/
    monad.serene
    functor.serene
  io/
    file.serene
    console.serene
```

== Examples

=== Simple Namespace

```lisp
;; File: data/option.serene
(namespace data.option
  (import core)

  (deftype (: Option (-> (U 0) (U 0))) (: a (U 0))
    (: none (Option a))
    (: some (-> a (Option a))))

  (def (: map (∀ [(: a (U 0)) (: b (U 0))]
                 (-> (-> a b) (Option a) (Option b))))
    (λ [(: a (U 0)) (: b (U 0))
        (: f (-> a b)) (: opt (Option a))]
      (match opt
        [none none]
        [(some x) (some (f x))]))))
```

=== Namespace with Dependencies

```lisp
;; File: algorithm/sort.serene
(namespace algorithm.sort
  (import core)
  (import data.list [List cons nil])
  (import data.order [Ordered compare])

  (def (: quicksort (∀ [(: a (U 0))]
                       (-> (Ordered a) (List a) (List a))))
    ...))

;; File: my/app.serene
(namespace my.app
  (import core)
  (import data.list :as list)
  (import algorithm.sort [quicksort])

  (def (: sorted-data (list.List Int))
    (quicksort Int-Ordered my-data)))
```

== Compilation Commands

=== Build Commands

```bash
# Compile a single namespace
serene compile data/list.serene

# Compile with dependencies
serene build my/app.serene  # Compiles all dependencies

# Check without code generation
serene check data/list.serene

# Clean build artifacts
serene clean
```

=== Build Artifacts

Each namespace produces:
- `.seri` --- Interface file (types and signatures)
- `.sero` --- Object file (compiled code)

```
data/
  list.serene  # Source
  list.seri    # Interface (after compilation)
  list.sero    # Object code (after compilation)
```

== Design Rationale

=== Why Namespaces as Compilation Units?

1. *Clear boundaries* --- Each file is a compilation unit
2. *Explicit dependencies* --- Imports show exactly what's needed
3. *Incremental compilation* --- Only recompile what changes
4. *Parallel compilation* --- Compile independent namespaces in parallel
5. *Simple* --- No separate module language or functors

=== Trade-offs

- ✓ Simple compilation model
- ✓ Fast incremental builds
- ✓ Clear dependency tracking
- ✓ Parallel compilation
- ✗ No true privacy (just conventions)
- ✗ No parameterized modules
- ✗ Must organize code by compilation boundaries

This design aligns with our principles while providing a practical compilation model for real programs.
