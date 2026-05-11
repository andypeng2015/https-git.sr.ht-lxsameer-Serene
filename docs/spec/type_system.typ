#import "@preview/curryst:0.6.0": rule, prooftree

= Type System

== Typing Contexts and Judgments

=== Contexts

A *context* $Gamma$ is a sequence of variable bindings:

$ Gamma ::= dot | Gamma, x : tau $

=== Judgment Forms

1. $Gamma tack e : tau$ --- "in context $Gamma$, expression $e$ has type $tau$"
2. $Gamma tack tau : sans("Type")_i$ --- "in context $Gamma$, $tau$ is a type at level $i$"
3. $Gamma tack e equiv e' : tau$ --- "in context $Gamma$, $e$ and $e'$ are definitionally equal at type $tau$"

== Core Typing Rules

=== Variables

#prooftree(
  rule(
    label: [],
    $Gamma tack x : tau$,
    $Gamma tack sans("ok")$,
    $x : tau in Gamma$,
  )
)

=== Type Universe

#prooftree(
  rule(
    label: [],
    $Gamma tack mu_i : mu_(i+1)$,
    $Gamma tack sans("ok")$,
  )
)

=== Function Types ($Pi$-types)

*Formation:*

#prooftree(
  rule(
    label: [],
    $Gamma tack (forall [x : A] med B) : sans("Type")_(max(i,j))$,
    $Gamma tack A : sans("Type")_i$,
    $Gamma, x : A tack B : sans("Type")_j$,
  )
)

*Introduction (Lambda):*

#prooftree(
  rule(
    label: [],
    $Gamma tack (lambda [x] med e) : (forall [x : A] med B)$,
    $Gamma, x : A tack e : B$,
  )
)

*Elimination (Application):*

#prooftree(
  rule(
    label: [],
    $Gamma tack (f med a) : B[a\/x]$,
    $Gamma tack f : (forall [x : A] med B)$,
    $Gamma tack a : A$,
  )
)

=== Let Binding

#prooftree(
  rule(
    label: [],
    $Gamma tack (sans("let") med [x med e_1] med e_2) : sigma$,
    $Gamma tack e_1 : tau$,
    $Gamma, x : tau tack e_2 : sigma$,
  )
)

=== Type Annotation

#prooftree(
  rule(
    label: [],
    $Gamma tack (: e med tau) : tau$,
    $Gamma tack e : tau$,
    $Gamma tack tau : sans("Type")_i$,
  )
)

== Definitional Equality

=== $beta$-reduction (Computation)

$
((lambda [x] med e) med a) &equiv e[a\/x] \
(sans("let") med [x med e_1] med e_2) &equiv e_2[e_1\/x]
$

=== $eta$-expansion (Extensionality)

$ f equiv (lambda [x] med (f med x)) quad "when" x in.not sans("FV")(f) $

=== Conversion Rule

#prooftree(
  rule(
    label: [],
    $Gamma tack e : sigma$,
    $Gamma tack e : tau$,
    $Gamma tack tau equiv sigma : sans("Type")_i$,
  )
)

== Inductive Types

=== Formation Rule

#prooftree(
  rule(
    label: [],
    $Gamma tack (sans("deftype") med D med italic("params") : sans("Type")_i med italic("constructors"))$,
    $Gamma tack italic("params") med sans("ok")$,
    $Gamma, italic("params") tack italic("constructors") med sans("ok")$,
  )
)

=== Example: Natural Numbers

```lisp
(deftype Nat : Type
  zero : Nat
  succ : (→ Nat Nat))
```

This generates:
- Type constructor: $sans("Nat") : sans("Type")$
- Data constructors: $sans("zero") : sans("Nat")$, $sans("succ") : sans("Nat") -> sans("Nat")$
- Eliminator: $sans("Nat-elim") : forall P : (sans("Nat") -> sans("Type")) -> P med sans("zero") -> (forall n -> P med n -> P med (sans("succ") med n)) -> forall n -> P med n$

=== Pattern Matching

#prooftree(
  rule(
    label: [],
    $Gamma tack (sans("match") med e med [p_1 med e_1] dots [p_n med e_n]) : tau$,
    $Gamma tack e : D$,
    $"for each" i: Gamma, Delta_i tack e_i : tau$,
  )
)

Where patterns must be:
1. *Exhaustive*: Cover all constructors
2. *Non-overlapping*: Each value matches at most one pattern

== Type Checking Algorithm

=== Bidirectional Type Checking

We split typing into two modes:

*Inference mode* $Gamma tack e arrow.r.double tau$ (synthesize type):

#prooftree(
  rule(
    label: [],
    $Gamma tack x arrow.r.double tau$,
    $x : tau in Gamma$,
  )
)

#prooftree(
  rule(
    label: [],
    $Gamma tack (: e med tau) arrow.r.double tau$,
    $Gamma tack e arrow.l.double tau$,
  )
)

#prooftree(
  rule(
    label: [],
    $Gamma tack (f med a) arrow.r.double B[a\/x]$,
    $Gamma tack f arrow.r.double (forall [x : A] med B)$,
    $Gamma tack a arrow.l.double A$,
  )
)

*Checking mode* $Gamma tack e arrow.l.double tau$ (check against type):

#prooftree(
  rule(
    label: [],
    $Gamma tack (lambda [x] med e) arrow.l.double (forall [x : A] med B)$,
    $Gamma, x : A tack e arrow.l.double B$,
  )
)

#prooftree(
  rule(
    label: [],
    $Gamma tack e arrow.l.double tau$,
    $Gamma tack e arrow.r.double tau'$,
    $Gamma tack tau' equiv tau$,
  )
)

== Evaluation Strategy

=== Compile-Time Normalization

During type checking, we normalize terms to check equality:

$
sans("normalize")(sans("Type")_i) &= sans("Type")_i \
sans("normalize")((lambda [x] med e)) &= (lambda [x] med sans("normalize")(e)) \
sans("normalize")((f med a)) &= cases(
  sans("normalize")(e[a\/x]) & "if" sans("normalize")(f) = (lambda [x] med e),
  (f' med sans("normalize")(a)) & "if" sans("normalize")(f) = f'
)
$

=== Type Erasure

After type checking, we erase all type information:

$
sans("erase")(x) &= x \
sans("erase")((lambda [x : tau] med e)) &= (lambda [x] med sans("erase")(e)) \
sans("erase")((f med a)) &= (sans("erase")(f) med sans("erase")(a)) \
sans("erase")((forall [x : tau] med sigma)) &= bot \
sans("erase")(sans("Type")_i) &= bot
$

== Examples

=== Identity Function

```lisp
Γ ⊢ id : (∀ [A : Type] (→ A A))
id = (λ [A] (λ [x] x))
```

*Derivation:*

#prooftree(
  rule(
    label: [$lambda$],
    $dot tack (lambda [A] med (lambda [x] med x)) : (forall [A : sans("Type")] med (A -> A))$,
    rule(
      label: [$lambda$],
      $dot, A : sans("Type") tack (lambda [x] med x) : (A -> A)$,
      rule(
        label: [],
        $dot, A : sans("Type"), x : A tack x : A$,
        $x : A in (dot, A : sans("Type"), x : A)$,
      ),
    ),
  )
)

=== Vector Type

```lisp
(deftype Vec (n : Nat) (A : Type) : Type
  nil : (Vec zero A)
  cons : (∀ [m : Nat] (→ A (Vec m A) (Vec (succ m) A))))
```

=== Safe Head Function

```lisp
head : (∀ [n : Nat] [A : Type] (→ (Vec (succ n) A) A))
head = (λ [n] (λ [A] (λ [v]
  (match v
    [(cons m x xs) x]))))
```

The pattern match is exhaustive because $v : sans("Vec") med (sans("succ") med n) med A$ can only be constructed with $sans("cons")$!

== Properties

=== Type Safety

*Progress*: If $dot tack e : tau$, then either:
1. $e$ is a value (lambda or constructor), or
2. $e arrow.squiggly e'$ for some $e'$

*Preservation*: If $Gamma tack e : tau$ and $e arrow.squiggly e'$, then $Gamma tack e' : tau$

=== Strong Normalization

Every well-typed term reduces to a normal form in finitely many steps.

=== Decidability

Type checking is decidable: given $Gamma$, $e$, and $tau$, we can algorithmically determine whether $Gamma tack e : tau$.
