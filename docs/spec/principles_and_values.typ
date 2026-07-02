= Guiding Principles and Values

The design of Serene is guided by the following core principles#footnote[Principles and not guarantees],
explicitly listed in order of priority. Earlier principles take precedence when resolving design conflicts.

== Correctness Over Performance

Serene puts correctness and robustness first. It should make writing correct programs easy and writing incorrect ones hard. Performance optimisations must never break correctness.

- Type checking is decidable and terminating, explicitly enforced.
- Memory safety is guaranteed without unsafe escape mechanisms.
- All functions must be total: they must terminate for all well-typed inputs.
- Runtime errors must be impossible for well-typed programs.

== Mathematical Simplicity Over Surface Simplicity

The language stays simple by using a small set of orthogonal concepts. It favours deep mathematical simplicity over surface convenience. Serene prefers designs with lower information entropy.

- Single, powerful dependent function type.
- Unified types and values.
- No distinction between statements and expressions.
- Consistent evaluation across contexts.

== Small, Composable Rule Set

Serene is minimal. It is defined by a small set of rules that interact clearly.

- Minimal core language.
- Each rule serves one clear purpose.
- No special cases or ad-hoc rules.
- Understandable fully by comprehending core constructs.

== Proofs as Programs, Programs as Proofs

Serene uses the Curry--Howard correspondence to combine programming with theorem proving. It
stays a general-purpose language.

- Specifications as types, implementations as terms.
- Unified language for proofs and programs.
- Computable proofs, verifiable programs.
- No separation of "value-level" and "type-level" programming.

== Explicit Over Implicit

Explicit notation is preferred to avoid ambiguity. Implicit notation is allowed only when it is clear.

- Predictable, decidable type inference.
- Implicit arguments resolved by clear, decidable unification.
- Explicit evaluation order.
- No hidden allocations or side effects.

== Phase Distinction Clarity

Serene explicitly distinguishes compile-time and runtime phases.

- Types exist exclusively at compile time.
- Macros and staging explicitly marked.
- No runtime type information by default.
- Clear compile-time evaluation semantics.

== Composition Over Inheritance

Serene favours composing small, reusable components over inheritance hierarchies.

- First-class types, namespaces, functions, macros, etc.
- Structural typing where suitable.

== Declarative Instead of Imperative

Serene promotes declarative programming. It expresses logic clearly, without explicit control flow.

- Clear and direct logical expression.
- No free mutable state and side effects.
- Facilitates reasoning, refactoring, and verification.

== Transparency and Predictability

Program behaviour in Serene is transparent and predictable.

- No implicit side effects or hidden states.
- Defined semantics for intuitive reasoning.
- Supports debugging, testing, and verification.

== Local Reasoning

One should be able to reason about expressions locally.

== Secure by Construction

Serene builds in security through explicit constraints and clear encapsulation.

- Clearly delineated unsafe operations.
- Explicit management of IO and unsafe operations.
- Safe and secure program design by default.

== Human-Friendly Tooling and Documentation

Serene aims for tooling and documentation that are easy to use and complete.

- Built-in documentation.
- Intuitive refactoring and navigation tools.
- Complements instructive error messages.

== Error Messages as Teaching Tools

Error messages teach the user. They explain clearly why an issue happened.

- Detailed explanations of errors.
- Type errors include derivation details.
- Suggestions for resolutions.
- References to relevant language principles.

== Stability Through Simplicity

Serene stays stable by staying simple. It avoids frequent changes to the core.

- Small and stable core language.
- Extensions via libraries rather than language features.
- Guaranteed backward compatibility.
- Features expressible through existing constructs.

== Interoperability as Necessity

Interoperability with existing systems is essential for Serene.

- Clean FFI to C and other system libraries.
- Predictable memory layout for integration.
- No mandatory runtime or garbage collection.
- Generates interoperable libraries for other languages.

== Non-Goals

Explicit non-priorities for Serene include:

- Compatibility with existing Lisp languages.
- Type-level Turing completeness.
- Maximum performance at correctness's expense.
- Feature parity with extensive languages (Haskell, Agda, Coq).
- Implicit coercions; all conversions are explicit.
- Full fledge theorem prover.
