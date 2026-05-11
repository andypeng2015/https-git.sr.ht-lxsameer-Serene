= Preface
#quote(attribution: [Richard Feynman])[
    What I cannot create, I do not understand
]

== The Journey to Serene

In 2018, I made a series of attempts to contribute to a certain programming language, proposing improvements that,
I believed, would benefit the community. Regrettably, none of them succeeded---not because of technical merit, but
rather because the governing body of that language was unconcerned with improving the language and was content with
the current state of affairs. Though that interaction left a bitter taste, it also planted a seed. I resolved to
reignite my passion for computer science and programming languages by pursuing an exhilarating endeavor to create
my own language, with the unwavering encouragement of my lovely wife.

At that time, I was attracted to dynamically typed languages with highly dynamic runtimes, such as Ruby, Clojure,
and Scheme, as a software engineer. It appeared logical to commence by examining their codebases, designs, and
problem-solving strategies. However, despite my efforts to emulate a diligent scientist by adhering to evidence and
logic, I was unable to identify compelling rationales for specific design decisions in my preferred programming languages.
The more I investigated, the more I realized I needed to start from the beginning: by studying logic, mathematics, and the
history of computer science.

Fast-forward to the present: after seven years of studying mathematics and logic, experimenting with different ideas,
implementing imaginary languages in various host languages, and building countless experimental interpreters and compilers,
I can finally say I know what I want. My vision has evolved dramatically from those early days, shaped by deep mathematical
understanding rather than surface preferences.

This document lays out the specification of the programming language I set out to build---a language called *Serene*.

== What is Serene?

Serene represents the culmination of that seven-year journey from intuition to mathematical understanding.
It is a programming language designed for the next generation of software systems where correctness is not
optional, but essential. In an era where software failures cascade across interconnected systems, causing
everything from financial losses to life-threatening situations, we need programming languages that help us
build reliable software by construction, not as an afterthought.

Serene combines the mathematical rigour of dependent type theory with the practical needs of systems programming.
It is simultaneously a programming language and a theorem prover, embodying the Curry--Howard correspondence,
where programs are proofs and proofs are programs. This isn't just academic elegance---it's a practical foundation for
building software that we can reason about with mathematical certainty.

The language emerged from a simple realization: the problems I encountered with existing languages weren't
surface-level issues that could be resolved with better syntax or more features. They were fundamental design
problems rooted in a lack of mathematical foundation. Phillip Wadler#footnote[https://homepages.inf.ed.ac.uk/wadler/]
articulates it succinctly: There are two categories of programming languages: those that were invented and
those that were discovered. Serene starts from solid mathematical principles and builds upward, rather than
accumulating features and hoping they work together.

Initially, I establish a mathematical system by defining the initial principles and axioms that regulate computation,
and subsequently identify/discover the language that emerges naturally from those foundations.
Similar to the manner in which mathematicians operate---they do not generate theorems at random, but rather
discover what follows necessarily from their axioms.

The mathematical foundation I chose is recursive functions of symbolic expressions and dependent type
theory with the Curry--Howard correspondence, where types are propositions and programs are proofs.
Guided by my values and principles, I systematically derive from this foundation:

- What constitutes a valid expression (the syntax emerges from proof terms)
- How expressions should be evaluated (operational semantics follow from proof normalization)
- What guarantees the language can provide (safety properties are theorems about the type system)
- How effects should be tracked (effect systems emerge from modal logic)
- How modules should compose (following categorical principles of composition)

This approach means that every feature in Serene exists not because it seemed like a good idea, but
because it follows necessarily from the mathematical foundation. There are no arbitrary design decisions---only
discoveries about what the mathematics implies.

== Why Serene Matters

The software industry faces a fundamental crisis of complexity. Our systems have grown beyond our ability to
understand them fully, leading to subtle bugs, security vulnerabilities, and unpredictable failures. Traditional
approaches to software quality---testing, code review, static analysis---are necessary but insufficient. They can
find bugs, but they cannot prove their absence.

My journey through different programming paradigms taught me that this crisis isn't inevitable. It's a consequence
of languages that prioritize convenience over correctness, that hide complexity instead of managing it, and that
defer issues to runtime instead of solving them at compile time.

Serene takes a different approach: make incorrect programs impossible to write. Through its dependent type system,
totality requirements, and explicit effect tracking, Serene ensures that well-typed programs cannot crash, cannot
access memory unsafely, and cannot have undefined behaviour. This isn't achieved through runtime checks or garbage
collection alone, but through compile-time verification that guarantees correctness.

== What This Specification Covers

This specification is a complete technical description of the Serene language, from its mathematical foundations
to its practical implementation considerations. It includes:

- Guiding Principles: The philosophical foundation that drives every design decision
- Core Language: Syntax, semantics, and type system with formal mathematical treatment
- Type System: Dependent types, universes, and bidirectional type checking
- Operational Semantics: How programs execute at both compile-time and runtime
- Namespaces and Compilation: Modular programming and separate compilation
- Macro System: Hygienic, typed macros with first-class support
- Effects and I/O: Safe interaction with the external world
- Foreign Function Interface: Honest interoperability with existing C libraries

Each chapter builds upon previous concepts while maintaining mathematical rigour. The specification is intended to be
precise enough for implementers while remaining accessible to language users who want to understand the theoretical foundations.

== The Future of Programming

This specification represents more than just another programming language---it embodies a different philosophy about
what programming languages should be. Through years of study and experimentation, I've become convinced that programming
languages must evolve beyond their current limitations. Software has become too important to accept the current state
of affairs where bugs, crashes, and security vulnerabilities are considered normal.

Serene represents one possible future: a world where program correctness is verified mechanically, where software
failure becomes as rare as mathematical proof errors, and where the phrase "it compiles; therefore it works" actually means something.

This specification is both a description of that future and a roadmap for building it. It represents not just technical
design decisions, but a commitment to the idea that we can do better---that the mathematical tools exist to build software
we can trust completely, not because we've tested it extensively, but because we've proven it correct.

As Feynman said, "What I cannot create, I do not understand." This language specification is my attempt to understand
programming languages by creating one that embodies the mathematical principles I've learned. I invite you to join me in
this understanding, and in creating software that we can trust completely.

#line(length: 100%)

_Sameer Rahmani_ \
_March 21, 2025_
