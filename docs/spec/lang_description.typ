
= Description of the Language

This chapter pertains to the grammar and description of the implementation-agnostic *Serene language*.

== Mathematical Foundation

Serene is designed based on intensional dependent type theory with quantitative type theory (QTT) as
an extension.

We will dive into the mathematical aspects of Serene in the next chapter, but for now, we just need
to know the bare minimum constructs that Serene provides in terms of a dependent type theory.

- A hierarchy of Universes
- $Pi$-Type
- $Sigma$-Type
- Identity Type
- Inductive Type

== Serene Programs

A program is consist of an expression and an environment.

== Expressions

Everything in Serene is an expression, and expressions are either types, or are described
by some types. Expressions have evaluation (normalization) rules based on their types.

== Values

Expressions that are in their normal form are Values. And Values naturally, always evaluate
to themselves.

== Atoms#footnote[Quark would've been a better name. But let's stay true to our roots.]

Atoms are the basic building blocks of Serene expressions. They include:

=== Numbers

Numbers are values#footnote[Thus, evaluate to themselves].

```clojure
42        ; Integer
3.14      ; Float
-17       ; Negative integer
```

=== Strings

Strings are values.

```clojure
"hello"           ; String literal
"line one\ntwo"   ; With escape sequences
```

=== Symbols

Symbols are not values. Every symbol is a data constructor of type `Symbol`. Symbols normalise
to a value that they are bound to. In simpler terms, symbols are assigned a value within the
environment in which they evaluate to. Similar to variables in other languages, but immutable.

```clojure
x
Int
+
```

Built-in symbolic constants include:

```clojure
  λ          ; Lambda symbol
  ∀          ; Universal quantifier (Π-Type)
  ∃          ; Existential quantifier (Σ-Type)
  ->         ; Function type constructor
  ≡          ; Identity type
  universe   ; Universe function (Υ is an alias)
  quote      ; Prevent evaluation (also written as ')
  quasiquote ; Enable interpolated quoting (also written as `)
  unquote    ; Evaluate inside quasiquote
  splice     ; Splice multiple elements
  force      ; Evaluate a quoted form
  refl       ; Equality proof constructor
  :          ; Type annotation
  the        ; Another way type annotation
```

== Compound Forms

=== Vectors

Vectors are values.

```clojure
[x y z]
[1 2 3]
```

=== Lists

Lists are not values. They normalise to a function application.

```clojure
(f x)
(f x y z)
```

== Functions and Application

The first element of a list will be evaluated and will be called based on its type and the rest of elements will be passed to it as arguments.

```clojure
(+ 1 2)   ; => 3
((+ 1) 2) ; => 3
```

== Core Built-in Forms

=== Type Annotation

```clojure
  (: x Int)           ; x of type Int
  (: x Int y String)  ; x of type Int and y of type String

  ;; Or as an alternative to the above
  (the Int x)
  (the Int x String y)
```

Both `:` and `the` are functions.

=== Function Type Constructor (->)

```clojure
   (-> Int Bool) ; A function that take an Int and returns a Bool
   ;; A function that taken and Int and returns a function
   ;; that take an Int and returns an Int
   (-> Int (-> Int Int))
```

=== Lambda ($lambda$)

Lambda is a function. And functions are values. $lambda$ itself, is a function that expects a *vector* of parameters as the first argument
and an expression of the body, as the second argument.

```clojure
  (λ [x] x)
  (the (-> Nat Nat) (λ [x] (+ 1 x)))
  (: (λ [x] (+ 1 x)) (-> Nat Nat))
  (λ [(: x Int)] (+ x 1))
  (λ [(: x Int) (: y Int)] (+ x y))
```

=== Universal Quantifier ($forall$)

Universal quantifier or a $Pi$-type.

```clojure
(∀ [(: x A)] B)
```

=== Existential Quantifier ($exists$)

Existential quantifier or a $Sigma$-type.

```clojure
(∃ [(: x A)] B)
(: example (∃ [(: n Nat)] (Vec n Int)))
```

=== Identity Type ($equiv$)

```clojure
(≡ 2 2)
```

=== Quoting and Laziness

Quotes are values.

```clojure
(quote x)
'x
(force (quote (+ 1 2)))
(quasiquote (list ,x ,y))
(unquote x)
(splice xs)
```

== Binding Constructs

=== def

Short for _definition_, binds the first argument to the second argument globally.

```clojure
(def x 5)
(def (: x Int) 5)
```

=== let

```clojure
   (let [(: x Int) 10
         y         30]
     (+ x y))
```

=== match

```clojure
(match expr [(pattern result) ...])
```

== Defining Data Types

=== deftype

```clojure
(deftype (: Bool (universe 0)) (: true Bool) (: false Bool))
(deftype (: Nat (universe 0)) (: zero Nat) (: succ (-> Nat Nat)))
(deftype (: List (-> (universe 0) (universe 0)))
  (: a (universe 0))
  (: nil (List a))
  (: cons (-> a (List a) (List a))))
(deftype (: Vec (-> Nat (universe 0) (universe 0)))
  (: n Nat)
  (: a (universe 0))
  (: nil (Vec zero a))
  (: cons (∀ [(: m Nat)] (-> a (Vec m a) (Vec (succ m) a)))))
```

== Evaluation Order

=== Compile Time

- Type expressions are normalized during compilation.
- Normalization follows a strict call-by-value strategy.

=== Runtime

- Types are erased.
- Runtime uses call-by-value for evaluation.

== Type Universes

```clojure
(: (universe 0) (universe 1))
(: Int (universe 0))
(: (List Int) (universe 0))
(: (-> (universe 0) (universe 0)) (universe 1))
(: (μ 0) (μ 1))
```

== Complete Example

```clojure
(deftype (: Nat (universe 0))
  (: zero Nat)
  (: succ (-> Nat Nat)))

(def (: plus (-> Nat Nat Nat))
  (λ [(: m Nat) (: n Nat)]
    (match m
      [zero n]
      [(succ m′) (succ (plus m′ n))])))

(def (: head (∀ [(: n Nat) (: a (universe 0))]
                (-> (Vec (succ n) a) a)))
  (λ [(: n Nat) (: a (universe 0)) (: xs (Vec (succ n) a))]
    (match xs [(cons m x xs′) x])))
```

== Type Inference

- All unannotated definitions infer the most general type.
- Inference is conservative: either succeeds uniquely or fails.
- Annotations do not affect behaviour, only document intent.

== Protocols (Preview)

```clojure
(defprotocol Num [a]
  (: zero a)
  (: plus (-> a a a)))

(definstance (: Num Nat)
  (: zero zero)
  (: plus (λ [(x Nat) (y Nat)] ...)))
(Vec (plus 2 2) Int)
```

== Scope and Closures

Serene uses *lexical scoping*: variables are bound according to the structure of the code, not the call site. The scoping rules apply uniformly to all binding forms---such as $lambda$, `let`, `match`, and `def`.

- *Bindings are local* to their enclosing expression.
- *Shadowing* is permitted.
- *Closures* capture their environment.
- *Name resolution* is lexical.

```clojure
(def (: make-adder (-> Int (-> Int Int)))
  (λ [(: x Int)]
    (λ [(: y Int)] (+ x y))))

(def add-five (make-adder 5))
(add-five 2) ; → 7
```

== Totality and Recursion

Serene enforces totality for all functions: every function must terminate for all well-typed inputs. This commitment enables strong guarantees such as memory safety, predictable evaluation, and decidable type checking. Consequently, Serene prohibits general recursion and partial functions by design.

=== Structural Recursion (Required)

All recursive functions must be written in a structurally recursive style. That is, recursive calls must be made on arguments that are syntactically smaller. The compiler enforces this constraint statically.

```clojure
(def length [(: xs (List a))]
  (match xs
    [nil 0]
    [(cons _ tail) (succ (length tail))]))
```

This form of recursion is predictable, simple to implement, and makes termination checking transparent to the user.

=== Fuel-Based Recursion

Some computations are not structurally recursive but are still terminating. In these cases, Serene encourages an encoding style based on *fuel*---an explicit counter argument that bounds the recursion.

```clojure
(def retry [(: fuel Nat) (: try (-> Result))]
  (match fuel
    [zero fail]
    [(succ f) (match (try)
                 [success x x]
                 [fail (retry f try)])]))
```

This technique models bounded retries, search loops, and backtracking, while preserving totality. Since the fuel argument strictly decreases, termination is evident and enforced.

=== Rejected Idea: Partial Functions

We considered supporting partial functions via a `Partial` type qualifier or metadata annotation. However, we rejected this approach for the following reasons:

- Violates Serene's principle of "correctness over convenience"
- Introduces implicit unsoundness at the boundary of total and partial code
- Complicates type checking and user understanding
- Requires a whole system of purity tracking, totality propagation, and unsafe coercions

Instead, all functions in Serene must be total. Users can use explicit `Maybe` or `Either` types to express failure or non-returning computations.

=== Rejected Idea: General Well-Founded Recursion

We also considered supporting well-founded recursion via user-defined measures (e.g., lexicographic orderings) or sized types. While this would allow definitions such as the Ackermann function, it was rejected for the following reasons:

- Substantially increases complexity of the termination checker
- Introduces new syntax and user obligations for defining and verifying measures
- Makes error messages harder to understand and reason about
- Violates Serene's design principle of having a small, composable rule set

Serene remains limited to structural recursion in its initial form. However, users may encode well-founded or non-structural behaviour using fuel arguments or coinductive techniques.

=== Example: Fuel-Based Ackermann Approximation

The Ackermann function is known to be total but not structurally recursive. In Serene, one must encode it using fuel:

```clojure
(def ack-fuel [(: fuel Nat) (: m Nat) (: n Nat)]
  (match fuel
    [zero n] ; give up
    [(succ f)
     (match m
       [zero (succ n)]
       [(succ m1)
         (match n
           [zero (ack-fuel f m1 1)]
           [(succ n1)
            (ack-fuel f m1 (ack-fuel f m n1))])])]))
```

This encoding ensures termination by bounding recursion depth, even though the original function cannot be expressed structurally.

=== Summary

Serene enforces totality through structural recursion. Computations that are not structurally recursive can be encoded using explicit constructs such as fuel.
Rejected alternatives such as partial functions and general well-founded recursion are documented to clarify Serene's priorities: simplicity, predictability, and mathematical integrity.

#line(length: 100%)

This concludes the core language description. All features build upon this uniform, total, and type-safe foundation.
