= Type System
This chapter is dedicated to the type theory behind the language. This chapter is purely about the type
theoric concepts and not the implementation. We are trying to use a type theoric syntax as close as possible
to the common litrature of the field and in particular the style of @pfenning_judgmental_2001.

Serene's type checker is a bidirectional type checker heavily influenced by @dunfield_complete_2013.

== Contexts

A *context* $Gamma$ is a sequence of variable bindings:

$ Gamma ::= dot | Gamma, x : tau $


== Syntax

=== Core Terms

$
    t, s ::= quad & c                                   && "constant" \
        & | x                                           && "variable" \
        & | (t med s)                                   && "(application)" \
        & | (#sym.lambda med x med t)                   && "abstraction" \
        & | (#sym.forall med x med B)                   && "dependent function type" \
        & | (: t med A)                                 && "(type annotation)" \
        & | "let" med [(: x med A) med s] med t) && "(let binding)" \
        & | mu_ell                                      && "(universe at level " ell ")" \
        & | ?alpha                                      && "(metavariable)"
$

=== Constants

Constants unify literals and primitive types into one sort:

$
    c ::= quad & n                && "(integer literal)" \
        & | r                    && "(double literal)" \
        & | s                    && "(string literal)" \
        & | sans("ch")           && "(character literal)" \
        & | T_"prim"             && "(primitive type as value)" \
        & | sans("world")        && "(IO token)"
$

$
    T_"prim" ::= sans("Int") | sans("I8") | sans("I16") | sans("I32") | sans("I64")
    | sans("B8") | sans("B16") | sans("B32") | sans("B64")
    | sans("String") | sans("Char") | sans("Double") | sans("World")
$

=== Semantic Values

Values produced by evaluation (NbE domain):

$
    V ::= quad & sans("VU") med ell           && "(universe value)" \
        & | sans("VConst") med c              && "(constant value)" \
        & | sans("VClosure") med rho med x med t  && "(closure)"
$

== Contexts and Judgments

A *context* $Gamma$ is a sequence of typed bindings:

$ Gamma ::= dot | Gamma, x : A $

We use the following judgment forms:

#table(
    columns: (auto, auto),
    inset: 8pt,
    align: left,
    table.header([*Judgment*], [*Reading*]),
    [$Gamma tack t : A$], [In context $Gamma$, term $t$ has type $A$],
    [$Gamma tack t arrow.r.double A$], [Synthesize: infer that $t$ has type $A$],
    [$Gamma tack t arrow.l.double A$], [Check: verify $t$ against type $A$],
    [$Gamma tack A equiv B$], [$A$ and $B$ are definitionally equal],
)

// == Typing Rules (Declarative)

// === Universes

// #prooftree(
//     rule(
//         label: [Univ],
//         $Gamma tack mu_ell : mu_(ell + 1)$,
//     )
// )

// === Constants

// Every constant has a type given by the function $sans("constType")$:

// #prooftree(
//     rule(
//         label: [Const],
//         $Gamma tack c : sans("constType")(c)$,
//     )
// )

// where:

// $
//     sans("constType")(n : sans("Int"))     &= sans("Int")     quad & sans("constType")(sans("Int"))     &= mu_0 \
//     sans("constType")(n : sans("I8"))      &= sans("I8")      quad & sans("constType")(sans("I8"))      &= mu_0 \
//     sans("constType")(n : sans("I16"))     &= sans("I16")     quad & sans("constType")(sans("I16"))     &= mu_0 \
//     sans("constType")(n : sans("I32"))     &= sans("I32")     quad & sans("constType")(sans("I32"))     &= mu_0 \
//     sans("constType")(n : sans("I64"))     &= sans("I64")     quad & sans("constType")(sans("I64"))     &= mu_0 \
//     sans("constType")(n : sans("B8"))      &= sans("B8")      quad & sans("constType")(sans("B8"))      &= mu_0 \
//     sans("constType")(n : sans("B16"))     &= sans("B16")     quad & sans("constType")(sans("B16"))     &= mu_0 \
//     sans("constType")(n : sans("B32"))     &= sans("B32")     quad & sans("constType")(sans("B32"))     &= mu_0 \
//     sans("constType")(n : sans("B64"))     &= sans("B64")     quad & sans("constType")(sans("B64"))     &= mu_0 \
//     sans("constType")(s : sans("String"))  &= sans("String")  quad & sans("constType")(sans("String"))  &= mu_0 \
//     sans("constType")(c : sans("Char"))    &= sans("Char")    quad & sans("constType")(sans("Char"))    &= mu_0 \
//     sans("constType")(r : sans("Double"))  &= sans("Double")  quad & sans("constType")(sans("Double"))  &= mu_0 \
//     sans("constType")(sans("world"))       &= sans("World")   quad & sans("constType")(sans("World"))   &= mu_0 \
// $

// Literals are typed by their primitive type; primitive types themselves live in $mu_0$.

// === Variables

// #prooftree(
//     rule(
//         label: [Var],
//         $Gamma tack x : A$,
//         $x : A in Gamma$,
//     )
// )

// === $Pi$-Types

// *Formation:*

// #prooftree(
//     rule(
//         label: [$Pi$-F],
//         $Gamma tack (forall [(: x med A)] med B) : mu_(max(i, j))$,
//         $Gamma tack A : mu_i$,
//         $Gamma, x : A tack B : mu_j$,
//     )
// )

// *Introduction:*

// #prooftree(
//     rule(
//         label: [$Pi$-I],
//         $Gamma tack (lambda [(: x med A)] med t) : (forall [(: x med A)] med B)$,
//         $Gamma tack A : mu_i$,
//         $Gamma, x : A tack t : B$,
//     )
// )

// *Elimination:*

// #prooftree(
//     rule(
//         label: [$Pi$-E],
//         $Gamma tack (f med a) : B[a \/ x]$,
//         $Gamma tack f : (forall [(: x med A)] med B)$,
//         $Gamma tack a : A$,
//     )
// )

// === Let Binding

// #prooftree(
//     rule(
//         label: [Let],
//         $Gamma tack (sans("let") med [(: x med A) med s] med t) : B$,
//         $Gamma tack A : mu_i$,
//         $Gamma tack s : A$,
//         $Gamma, x : A tack t : B$,
//     )
// )

// === Type Annotation

// #prooftree(
//     rule(
//         label: [Ann],
//         $Gamma tack (: t med A) : A$,
//         $Gamma tack A : mu_i$,
//         $Gamma tack t : A$,
//     )
// )

// === Conversion

// #prooftree(
//     rule(
//         label: [Conv],
//         $Gamma tack t : B$,
//         $Gamma tack t : A$,
//         $Gamma tack A equiv B$,
//     )
// )

// == Bidirectional Rules (Algorithmic)

// The declarative rules above are implemented as a bidirectional algorithm.
// Inference ($arrow.r.double$) synthesizes a type; checking ($arrow.l.double$) verifies against a known type.

// === Inference ($Gamma tack t arrow.r.double A$)

// #prooftree(
//     rule(
//         label: [Inf-Const],
//         $Gamma tack c arrow.r.double sans("constType")(c)$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Inf-Var],
//         $Gamma tack x arrow.r.double A$,
//         $x : A in Gamma$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Inf-Ann],
//         $Gamma tack (: t med A) arrow.r.double A$,
//         $Gamma tack A arrow.l.double mu_i$,
//         $Gamma tack t arrow.l.double A$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Inf-App],
//         $Gamma tack (f med a) arrow.r.double B[a \/ x]$,
//         $Gamma tack f arrow.r.double (forall [(: x med A)] med B)$,
//         $Gamma tack a arrow.l.double A$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Inf-$Pi$],
//         $Gamma tack (forall [(: x med A)] med B) arrow.r.double mu_(max(i,j))$,
//         $Gamma tack A arrow.l.double mu_i$,
//         $Gamma, x : A tack B arrow.l.double mu_j$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Inf-Univ],
//         $Gamma tack mu_ell arrow.r.double mu_(ell + 1)$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Inf-Let],
//         $Gamma tack (sans("let") med [(: x med A) med s] med t) arrow.r.double B$,
//         $Gamma tack A arrow.l.double mu_i$,
//         $Gamma tack s arrow.l.double A$,
//         $Gamma, x : A tack t arrow.r.double B$,
//     )
// )

// === Checking ($Gamma tack t arrow.l.double A$)

// #prooftree(
//     rule(
//         label: [Chk-Lam],
//         $Gamma tack (lambda [(: x med A)] med t) arrow.l.double (forall [(: x med A)] med B)$,
//         $Gamma, x : A tack t arrow.l.double B$,
//     )
// )

// #prooftree(
//     rule(
//         label: [Chk-Conv],
//         $Gamma tack t arrow.l.double B$,
//         $Gamma tack t arrow.r.double A$,
//         $Gamma tack A equiv B$,
//     )
// )

// == Computation Rules

// === $beta$-reduction

// $
//     ((lambda [(: x med A)] med t) med s) &equiv_beta t[s \/ x] \
//     (sans("let") med [(: x med A) med s] med t) &equiv_beta t[s \/ x]
// $

// === $eta$-expansion

// $ f equiv_eta (lambda [(: x med A)] med (f med x)) quad "when" x in.not sans("FV")(f) $

// === $delta$-reduction (Unfolding)

// For a top-level definition $x := s : A$ in the namespace:

// $ x equiv_delta s $

// == Operational Semantics (Call-by-Value)

// === Values

// $
//     v ::= quad & (lambda [(: x med A)] med t) quad quad & "(closure)" \
//         & | c med overline(v)               quad quad & "(fully applied constructor)" \
//         & | c                               quad quad & "(constant)"
// $

// === Reduction ($e arrow.squiggly e'$)

// *Beta:*

// #prooftree(
//     rule(
//         label: [$beta$],
//         $((lambda [(: x med A)] med t) med v) arrow.squiggly t[v \/ x]$,
//     )
// )

// *Let:*

// #prooftree(
//     rule(
//         label: [let],
//         $(sans("let") med [(: x med A) med v] med t) arrow.squiggly t[v \/ x]$,
//     )
// )

// *Application congruence:*

// #prooftree(
//     rule(
//         label: [app-L],
//         $(e_1 med e_2) arrow.squiggly (e'_1 med e_2)$,
//         $e_1 arrow.squiggly e'_1$,
//     )
// )

// #prooftree(
//     rule(
//         label: [app-R],
//         $(v med e) arrow.squiggly (v med e')$,
//         $e arrow.squiggly e'$,
//     )
// )

// *Let congruence:*

// #prooftree(
//     rule(
//         label: [let-cong],
//         $(sans("let") med [(: x med A) med e_1] med t) arrow.squiggly (sans("let") med [(: x med A) med e'_1] med t)$,
//         $e_1 arrow.squiggly e'_1$,
//     )
// )

// === Multi-Step Reduction

// #prooftree(
//     rule(
//         label: [refl],
//         $e arrow.squiggly^* e$,
//     )
// )

// #prooftree(
//     rule(
//         label: [trans],
//         $e arrow.squiggly^* e''$,
//         $e arrow.squiggly e'$,
//         $e' arrow.squiggly^* e''$,
//     )
// )

// == NbE: Evaluation and Read-Back

// The type checker uses Normalization by Evaluation. _Evaluation_ maps terms to
// semantic values; _read-back_ (quotation) maps values back to terms.

// === Evaluation ($rho tack.r t arrow.b.double V$)

// $
//     rho tack.r c &arrow.b.double sans("VConst") med c \
//     rho tack.r mu_ell &arrow.b.double sans("VU") med ell \
//     rho tack.r x &arrow.b.double rho(x) \
//     rho tack.r (lambda [(: x med A)] med t) &arrow.b.double sans("VClosure") med rho med x med t \
//     rho tack.r (f med a) &arrow.b.double sans("vApp")(rho tack.r f, med rho tack.r a) \
//     rho tack.r (sans("let") med [(: x med A) med s] med t) &arrow.b.double rho[x |-> rho tack.r s] tack.r t \
// $

// where $sans("vApp")(sans("VClosure") med rho med x med t, med V) = rho[x |-> V] tack.r t$.

// === Read-Back ($floor(V)_ell$)

// Read-back at level $ell$ converts values back to normal-form terms, enabling
// definitional equality checking via syntactic comparison of normal forms.

// $
//     floor(sans("VU") med k)_ell &= mu_k \
//     floor(sans("VConst") med c)_ell &= c \
//     floor(sans("VClosure") med rho med x med t)_ell &= (lambda [(: x_ell med floor(A)_ell)] med floor(rho[x |-> sans("var") med ell] tack.r t)_(ell + 1))
// $

// == Type Erasure

// After type checking, all type-level information is removed:

// $
//     sans("erase")(c) &= c \
//     sans("erase")(x) &= x \
//     sans("erase")((lambda [(: x med A)] med t)) &= (lambda [x] med sans("erase")(t)) \
//     sans("erase")((f med a)) &= (sans("erase")(f) med sans("erase")(a)) \
//     sans("erase")((sans("let") med [(: x med A) med s] med t)) &= (sans("let") med [x med sans("erase")(s)] med sans("erase")(t)) \
//     sans("erase")((forall [(: x med A)] med B)) &= bot \
//     sans("erase")(mu_ell) &= bot \
//     sans("erase")((: t med A)) &= sans("erase")(t)
// $

// == Properties

// === Type Safety

// *Progress*: If $dot tack t : A$, then either $t$ is a value or $exists t'. med t arrow.squiggly t'$.

// *Preservation*: If $Gamma tack t : A$ and $t arrow.squiggly t'$, then $Gamma tack t' : A$.

// === Strong Normalization

// Every well-typed term reduces to a unique normal form in finitely many steps.

// === Decidability

// Type checking is decidable: given $Gamma$, $t$, and $A$, we can algorithmically
// determine whether $Gamma tack t : A$.

// === Soundness of Bidirectional Rules

// The bidirectional rules are sound and complete with respect to the declarative system:

// - If $Gamma tack t arrow.r.double A$ then $Gamma tack t : A$.
// - If $Gamma tack t arrow.l.double A$ then $Gamma tack t : A$.
// - If $Gamma tack t : A$ and $t$ is checkable, then $Gamma tack t arrow.l.double A$.
// - If $Gamma tack t : A$ and $t$ is inferable, then $exists A'. med Gamma tack t arrow.r.double A'$ and $Gamma tack A' equiv A$.



#bibliography("./bib.bib", title: "Resources", style: "ieee", full: true)
