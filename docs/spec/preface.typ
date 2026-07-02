= Preface
#quote(attribution: [Richard Feynman])[
    What I cannot create, I do not understand
]

== The Journey to Serene

In 2018, I tried several times to contribute to a certain programming language. I proposed improvements that I
believed would help the community. None of them succeeded. The reason was not technical merit. It was that the
people who governed the language did not want to improve it and were happy with things as they were. That
experience left a bad taste, but it also gave me an idea. With my wife's steady encouragement, I decided to renew
my love of computer science and programming languages by building my own.

At that time, as a software engineer, I liked dynamically typed languages with very dynamic runtimes, such as Ruby,
Clojure, and Scheme. So it made sense to start by reading their codebases, studying their designs, and looking at
how they solved problems. I tried to follow the evidence and the logic like a careful scientist. But I could not
find good reasons for many of the design decisions in my favourite languages. The more I looked, the more I saw
that I had to start from the beginning: by studying logic, mathematics, and the history of computer science.

Now, after seven years of studying mathematics and logic, trying out different ideas, implementing imaginary
languages in various host languages, and building many experimental interpreters and compilers, I can finally say I
know what I want. My vision has changed a lot since those early days. It now rests on a deep understanding of the
mathematics rather than on surface preferences.

This document is the specification of the language I set out to build---a language called *Serene*.

== What is Serene?

Serene is the result of that seven-year journey from intuition to mathematical understanding. It is a programming
language for the next generation of software systems, where correctness is not optional but essential. Today a
software failure can spread across connected systems and cause anything from financial loss to danger to life. We
need languages that help us build reliable software from the start, not as an afterthought.

Serene combines the mathematical rigour of dependent type theory with the practical needs of systems programming.
It is both a programming language and a theorem prover. It follows the Curry--Howard correspondence, where programs
are proofs and proofs are programs. This is not just academic elegance. It is a practical foundation for building
software we can reason about with mathematical certainty.

The language grew out of a simple realization. The problems I had with existing languages were not surface issues
that better syntax or more features could fix. They were fundamental design problems that came from a lack of a
mathematical foundation. Phillip Wadler#footnote[https://homepages.inf.ed.ac.uk/wadler/] puts it well: there are
two kinds of programming languages, those that were invented and those that were discovered. Serene starts from
solid mathematical principles and builds upward, instead of piling on features and hoping they fit together.

First I set up a mathematical system by defining the principles and axioms that govern computation. Then I discover
the language that follows naturally from those foundations. This is how mathematicians work: they do not make up
theorems at random, but discover what must follow from their axioms.

The foundation I chose is recursive functions of symbolic expressions together with dependent type theory and the
Curry--Howard correspondence, where types are propositions and programs are proofs. Guided by my values and
principles, I derive from this foundation, step by step:

- What constitutes a valid expression (the syntax emerges from proof terms)
- How expressions should be evaluated (operational semantics follow from proof normalization)
- What guarantees the language can provide (safety properties are theorems about the type system)
- How effects should be tracked (effect systems emerge from modal logic)
- How modules should compose (following categorical principles of composition)

Because of this approach, every feature in Serene exists not because it seemed like a good idea, but because it
follows from the mathematical foundation. There are no arbitrary design decisions---only discoveries about what the
mathematics implies.

== Why Serene Matters

The software industry has a deep problem with complexity. Our systems have grown too large for us to understand
fully, which leads to subtle bugs, security holes, and unpredictable failures. The usual tools for software
quality---testing, code review, static analysis---are needed but not enough. They can find bugs, but they cannot
prove that no bugs remain.

Working across different programming paradigms taught me that this problem is not inevitable. It comes from
languages that put convenience over correctness, that hide complexity instead of managing it, and that push
problems to runtime instead of solving them at compile time.

Serene takes a different path: make incorrect programs impossible to write. Through its dependent type system,
totality requirements, and explicit effect tracking, Serene ensures that well-typed programs cannot crash, cannot
access memory unsafely, and cannot have undefined behaviour. It does this not through runtime checks or garbage
collection alone, but through compile-time verification that guarantees correctness.

== What This Specification Covers

This specification is a complete technical description of the Serene language, from its mathematical foundations to
practical matters of implementation. It includes:

- Guiding Principles: The philosophical foundation that drives every design decision
- Core Language: Syntax, semantics, and type system with formal mathematical treatment
- Type System: Dependent types, universes, and bidirectional type checking
- Operational Semantics: How programs execute at both compile-time and runtime
- Namespaces and Compilation: Modular programming and separate compilation
- Macro System: Hygienic, typed macros with first-class support
- Effects and I/O: Safe interaction with the external world
- Foreign Function Interface: Honest interoperability with existing C libraries

Each chapter builds on earlier concepts while keeping mathematical rigour. The specification aims to be precise
enough for implementers and still clear enough for language users who want to understand the theory behind it.

== The Future of Programming

This specification is more than another programming language. It carries a different view of what programming
languages should be. Years of study and experiment have convinced me that programming languages must move past
their current limits. Software has become too important to accept a world where bugs, crashes, and security holes
are treated as normal.

Serene points to one possible future: a world where program correctness is checked mechanically, where software
failure is as rare as an error in a mathematical proof, and where "it compiles, therefore it works" actually means
something.

This specification both describes that future and offers a plan for building it. It is not just a set of technical
design decisions. It is a belief that we can do better---that we already have the mathematical tools to build
software we can trust completely, not because we tested it a lot, but because we proved it correct.

As Feynman said, "What I cannot create, I do not understand." This specification is my attempt to understand
programming languages by creating one built on the mathematical principles I have learned. I invite you to join me
in this understanding, and in building software we can trust completely.

#line(length: 100%)

_Sameer Rahmani_ \
_March 21, 2025_
