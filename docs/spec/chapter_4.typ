#import "@preview/curryst:0.6.0": rule, prooftree

= Operational Semantics

== Overview

Serene has two distinct evaluation strategies:
- *Compile-time*: Call-by-need (lazy) evaluation for type checking
- *Runtime*: Call-by-value (eager) evaluation for efficiency

This chapter defines the operational semantics for both phases.

== Runtime Syntax (Type-Erased)

After type checking, types are erased and we evaluate type-erased terms:

$
e ::= quad & x quad quad quad quad quad quad quad #h(1em) & "(variable)" \
     & | (lambda [x] med e) quad quad quad quad & "(abstraction)" \
     & | (e_1 med e_2) quad quad quad quad quad & "(application)" \
     & | (sans("let") med [x med e_1] med e_2) quad & "(let binding)" \
     & | c med overline(e) quad quad quad quad quad quad & "(constructor)" \
     & | (sans("match") med e med overline([p med e])) quad & "(pattern match)"
$

== Values

Values are terms that cannot reduce further:

$
v ::= quad & (lambda [x] med e) quad quad & "(lambda abstraction)" \
     & | c med overline(v) quad quad quad & "(fully applied constructor)"
$

== Small-Step Operational Semantics (Call-by-Value)

=== Reduction Rules

The relation $e arrow.squiggly e'$ defines one step of computation:

*Beta reduction:*

#prooftree(
  rule(
    label: [$beta$],
    $((lambda [x] med e) med v) arrow.squiggly e[v\/x]$,
  )
)

*Let reduction:*

#prooftree(
  rule(
    label: [let],
    $(sans("let") med [x med v] med e) arrow.squiggly e[v\/x]$,
  )
)

*Pattern matching:*

#prooftree(
  rule(
    label: [match],
    $(sans("match") med (c_i med overline(v)) med [p_1 med e_1] dots [p_n med e_n]) arrow.squiggly e_i sigma$,
    $sans("match")(c_i med overline(v), p_i) = sigma$,
  )
)

=== Congruence Rules

*Application (left):*

#prooftree(
  rule(
    label: [app-1],
    $(e_1 med e_2) arrow.squiggly (e'_1 med e_2)$,
    $e_1 arrow.squiggly e'_1$,
  )
)

*Application (right) --- only after left is a value:*

#prooftree(
  rule(
    label: [app-2],
    $(v med e_2) arrow.squiggly (v med e'_2)$,
    $e_2 arrow.squiggly e'_2$,
  )
)

*Let binding:*

#prooftree(
  rule(
    label: [let-1],
    $(sans("let") med [x med e_1] med e_2) arrow.squiggly (sans("let") med [x med e'_1] med e_2)$,
    $e_1 arrow.squiggly e'_1$,
  )
)

*Constructor arguments (left-to-right):*

#prooftree(
  rule(
    label: [con],
    $(c med v_1 dots v_(i-1) med e_i med e_(i+1) dots e_n) arrow.squiggly (c med v_1 dots v_(i-1) med e'_i med e_(i+1) dots e_n)$,
    $e_i arrow.squiggly e'_i$,
  )
)

*Match scrutinee:*

#prooftree(
  rule(
    label: [match-scrut],
    $(sans("match") med e med overline([p med e])) arrow.squiggly (sans("match") med e' med overline([p med e]))$,
    $e arrow.squiggly e'$,
  )
)

== Pattern Matching

=== Pattern Syntax

$
p ::= quad & x quad quad quad quad & "(variable pattern)" \
     & | c med overline(p) quad quad & "(constructor pattern)" \
     & | underscore quad quad quad quad & "(wildcard)"
$

=== Matching Function

The function $sans("match")(v, p)$ returns a substitution $sigma$ or fails:

$
sans("match")(v, x) &= [x |-> v] \
sans("match")(v, underscore) &= [] \
sans("match")(c med overline(v), c med overline(p)) &= sans("match")(v_1, p_1) union dots union sans("match")(v_n, p_n) \
sans("match")(c med overline(v), c' med overline(p)) &= sans("fail") quad "if" c eq.not c'
$

== Substitution

Capture-avoiding substitution $e[v\/x]$ replaces free occurrences of $x$ with $v$:

$
x[v\/x] &= v \
y[v\/x] &= y quad "if" x eq.not y \
(lambda [y] med e)[v\/x] &= lambda [y] med e quad "if" x = y \
(lambda [y] med e)[v\/x] &= lambda [z] med (e[z\/y][v\/x]) quad "if" x eq.not y, z "fresh" \
(e_1 med e_2)[v\/x] &= (e_1[v\/x] med e_2[v\/x]) \
(c med overline(e))[v\/x] &= c med overline(e[v\/x])
$

== Multi-Step Reduction

The reflexive transitive closure $e arrow.squiggly^* e'$:

#prooftree(
  rule(
    label: [refl],
    $e arrow.squiggly^* e$,
  )
)

#prooftree(
  rule(
    label: [trans],
    $e arrow.squiggly^* e''$,
    $e arrow.squiggly e'$,
    $e' arrow.squiggly^* e''$,
  )
)

== Examples

=== Example 1: Function Application

```lisp
((λ [x] (λ [y] (+ x y))) 2 3)
```

Reduction sequence:

$
& ((lambda [x] med (lambda [y] med (+ med x med y))) med 2 med 3) \
arrow.squiggly & ((lambda [y] med (+ med 2 med y)) med 3) quad &"by" (beta) \
arrow.squiggly & (+ med 2 med 3) quad &"by" (beta) \
arrow.squiggly & 5 quad &"by primitive operation"
$

=== Example 2: Pattern Matching

```lisp
(match (cons 1 nil)
  [(nil) 0]
  [(cons x xs) x])
```

Reduction:

$
& (sans("match") med (sans("cons") med 1 med sans("nil")) med [(sans("nil")) med 0] med [(sans("cons") med x med italic("xs")) med x]) \
arrow.squiggly & x[x |-> 1, italic("xs") |-> sans("nil")] quad "by (match)" \
= & 1
$

== Compile-Time Evaluation (Call-by-Need)

During type checking, we use call-by-need evaluation to normalize type expressions:

=== Weak Head Normal Form (WHNF)

$
italic("whnf") ::= quad & (lambda [x] med e) \
                 & | c med overline(e) \
                 & | x med overline(e) quad "(neutral term)"
$

=== Call-by-Need Reduction

#prooftree(
  rule(
    label: [],
    $(e_1 med e_2) arrow.b.double v$,
    $e_1 arrow.b.double (lambda [x] med e)$,
    $e[e_2\/x] arrow.b.double v$,
  )
)

#prooftree(
  rule(
    label: [],
    $(e_1 med e_2) arrow.b.double (c med overline(e) med e_2)$,
    $e_1 arrow.b.double c med overline(e)$,
  )
)

#prooftree(
  rule(
    label: [],
    $(e_1 med e_2) arrow.b.double (x med overline(e) med e_2)$,
    $e_1 arrow.b.double x med overline(e)$,
  )
)

== Properties

=== Determinism

If $e arrow.squiggly e_1$ and $e arrow.squiggly e_2$, then $e_1 = e_2$.

*Proof*: By induction on the derivation of $e arrow.squiggly e_1$.

=== Type Preservation (from Chapter 3)

If $Gamma tack e : tau$ and $e arrow.squiggly e'$, then $Gamma tack e' : tau$.

=== Progress (from Chapter 3)

If $dot tack e : tau$, then either $e$ is a value or $exists e'. med e arrow.squiggly e'$.

=== Confluence (for Call-by-Need)

If $e arrow.b.double v_1$ and $e arrow.b.double v_2$, then $v_1 = v_2$ (up to $alpha$-equivalence).

== Relationship to Type System

The operational semantics respects the type system through erasure:

#prooftree(
  rule(
    label: [],
    $sans("erase")(e) arrow.squiggly sans("erase")(e')$,
    $Gamma tack e : tau$,
    $e arrow.squiggly e'$,
  )
)

This ensures that:
1. Type checking does not affect runtime behavior
2. Type erasure preserves operational semantics
3. Well-typed programs don't get stuck

== Implementation Considerations

=== JIT Compilation

During type checking, expressions can be JIT-compiled for fast normalization:
- Compile $e$ to native code
- Execute to get normal form
- Reify back to term representation

=== Closure Representation

At runtime, closures capture their environment:

```
Closure = {
  code: Function,
  env: Environment
}
```

=== Pattern Matching Compilation

Pattern matches compile to decision trees:
1. Test constructor tags
2. Branch to appropriate case
3. Extract fields
4. Bind pattern variables
