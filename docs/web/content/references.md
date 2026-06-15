+++
title = "References"
description = "Curated reading and resources that inform the design and implementation of Serene."
template = "page.html"
+++

Curated reading and resources that inform the design and implementation of
Serene — across type theory, compilers, runtimes, and language design.


## Haskell
- [Megaparsec tutorial](https://markkarpov.com/tutorial/megaparsec.html)
- [Parser Combinators in Haskell](https://serokell.io/blog/parser-combinators-in-haskell)
- [https://www.learnyouahaskell.com/](https://www.learnyouahaskell.com/)
- [Static binaries with Haskell](https://vaibhavsagar.com/blog/2018/01/03/static-haskell-nix/)
- [Compiling a functional language to LLVM](https://danieljharvey.github.io/posts/2023-02-08-llvm-compiler-part-1.html)
- [An introduction to typeclass metaprogramming](https://lexi-lambda.github.io/blog/2021/03/25/an-introduction-to-typeclass-metaprogramming)
- [Error reporting made easy](https://github.com/Mesabloo/diagnose)
- [Existential Haskell](https://blog.sumtypeofway.com/posts/existential-haskell.html)
- [Falsify: Hypothesis-inspired shrinking for Haskell](https://well-typed.com/blog/2023/04/falsify/)
- [Fast Haskell: Competing with C at parsing XML](https://chrisdone.com/posts/fast-haskell-c-parsing-xml/)
- [hasp: Writing a Lisp Interpreter in Haskell](https://ericb.xyz/posts/hasp-lisp-interpreter/)
- [Typeclassopedia](https://wiki.haskell.org/Typeclassopedia)
- [Why GADTs matter for performance](https://blog.janestreet.com/why-gadts-matter-for-performance/)
- [lens (optics)](https://github.com/ekmett/lens/wiki) — composable getters/setters used across the `lscz` AST.
- [You could have invented free monads](https://www.haskellforall.com/2012/06/you-could-have-invented-free-monads.html) — the idea behind the `free` package.
- [An introduction to recursion schemes](https://blog.sumtypeofway.com/posts/introduction-to-recursion-schemes.html) — folding/unfolding ASTs.
- [Hedgehog](https://hackage.haskell.org/package/hedgehog) — property-based testing.
- [relude](https://github.com/kowainik/relude) — the alternative prelude `lscz` builds on.

## Nix
- [FHS Environment](https://ryantm.github.io/nixpkgs/builders/special/fhs-environments/)
- [Zero to Nix](https://zero-to-nix.com/) — a friendly intro to Nix flakes.

## Lisp
- [Fexprs as the basis of Lisp function application](https://web.cs.wpi.edu/~jshutt/dissertation/etd-090110-124904-Shutt-Dissertation.pdf) <br/>
  An alternative to macros
- [Realistic Compilation By Partial Evaluation](https://dl.acm.org/doi/pdf/10.1145/249069.231419)<br/>
  Fexpr related paper
  [Fexprs as the basis of Lisp function application](https://web.cs.wpi.edu/~jshutt/dissertation/etd-090110-124904-Shutt-Dissertation.pdf)

- [Practical compilation of fexprs using partial evaluation](https://arxiv.org/pdf/2303.12254)
  An implementation of Fexprs that suppose to be pretty fast.

### Macros
- [Structure and Interpretation of Computer Programs (SICP)](https://sarabander.github.io/sicp/) — the classic on evaluators and metalinguistic abstraction.
- [Macros That Work](https://doi.org/10.1145/99583.99607) — Clinger & Rees; hygienic macro expansion done right.
- [Hygienic macro expansion](https://doi.org/10.1145/319838.319859) — Kohlbecker et al; where hygiene started.
- [Fear of Macros](https://www.greghendershott.com/fear-of-macros/) — a hands-on, modern macro tutorial (Racket).

## LLVM
- [Brief Overview of LLVM](https://www.infoworld.com/article/3247799/what-is-llvm-the-power-behind-swift-rust-clang-and-more.html)
- [A bit in depth details on LLVM](https://aosabook.org/en/llvm.html)
- [Official LLVM tutorial C++](https://llvm.org/docs/tutorial/)
- [Interactive C++ with Cling](https://blog.llvm.org/posts/2020-11-30-interactive-cpp-with-cling/)
- [My First LLVM Compiler](https://www.wilfred.me.uk/blog/2015/02/21/my-first-llvm-compiler/)
- [A Complete Guide to LLVM for Programming Language Creators](https://mukulrathi.co.uk/create-your-own-programming-language/llvm-ir-cpp-api-tutorial/)
- [LLVM Internals](https://blog.yossarian.net/2021/07/19/LLVM-internals-part-1-bitcode-format)
- [How to learn about compilers (LLVM Version)](https://lowlevelbits.org/how-to-learn-compilers-llvm-edition/)
- [Compiling a functional language to LLVM](https://danieljharvey.github.io/posts/2023-02-08-llvm-compiler-part-1.html)
- [Micro C](https://blog.josephmorag.com/posts/mcc0/)
- [MLIR: A Compiler Infrastructure for the End of Moore's Law](https://arxiv.org/abs/2002.11054) — the framework Serene's C++/MLIR era was built on.
### TableGen
- [Create a backend](https://llvm.org/docs/TableGen/BackGuide.html#creating-a-new-backend)

## Data Structures
- [Pure functional datastructures papaer](https://www.cs.cmu.edu/~rwh/students/okasaki.pdf)
- [Dynamic typing: syntax and proof theory](https://doi.org/10.1016/0167-6423(94)00004-2)
- [Representing Type Information in Dynamically Typed Languages](https://citeseer.ist.psu.edu/viewdoc/summary?doi=10.1.1.39.4394)
- [An empirical study on the impact of static typing on software maintainability](http://dx.doi.org/10.1007/s10664-013-9289-1)
- [Mapping High Level Constructs to LLVM IR](https://mapping-high-level-constructs-to-llvm-ir.readthedocs.io/en/latest/)
- [Ideal Hash Trees](https://lampwww.epfl.ch/papers/idealhashtrees.pdf) — Bagwell; the basis for the runtime's HAMT maps and vector-trie `seq`.
- [Optimizing Hash-Array Mapped Tries (CHAMP)](https://michael.steindorfer.name/publications/oopsla15.pdf) — Steindorfer & Vinju; the map design the runtime cites.
- [Understanding Clojure's Persistent Vectors](https://hypirion.com/musings/understanding-persistent-vector-pt-1) — the clearest explanation of vector tries.

## Other languages
- [Julia: A Fresh Approach toNumerical Computing](https://cn.julialang.org/assets/research/julia-fresh-approach-BEKS.pdf)
  [The implementation of functional programming languages](https://simon.peytonjones.org/assets/pdfs/slpj-book-1987-2up-searchable.pdf)

## Memory management
- [Visualizing memory management in Golang](https://deepu.tech/memory-management-in-golang/)
- [TCMalloc : Thread-Caching Malloc](http://goog-perftools.sourceforge.net/doc/tcmalloc.html)
- [A visual guide to Go Memory Allocator from scratch (Golang)](https://medium.com/@ankur_anand/a-visual-guide-to-golang-memory-allocator-from-ground-up-e132258453ed)
- [What Every Programmer Should Know About Memory](https://people.freebsd.org/~lstewart/articles/cpumemory.pdf) — Drepper; caches, alignment, allocation.

## Concurrency
- [Scheduling In Go (Series)](https://www.ardanlabs.com/blog/2018/08/scheduling-in-go-part1.html)
- [Revisiting Coroutines](https://doi.org/10.1145/1462166.1462167) — de Moura & Ierusalimschy; the semantics of stackful coroutines/fibers.
- [Dynamic Circular Work-Stealing Deque](https://doi.org/10.1145/1073970.1073974) — Chase & Lev; the deque the fiber scheduler implements.
- [Correct and Efficient Work-Stealing for Weak Memory Models](https://fzn.fr/readings/ppopp13.pdf) — Lê, Pop, Cohen & Zappa Nardelli; cited in the scheduler for the atomics.

## Asynchronous I/O
- [Efficient IO with io_uring](https://kernel.dk/io_uring.pdf) — Axboe; the design of io_uring (the reactor backend).
- [liburing](https://github.com/axboe/liburing) — the library the reactor uses.
- [libuv design overview](https://docs.libuv.org/en/v1.x/design.html) — an alternative event loop the project has used.

## Garbage collection
- [GC on V8](https://v8.dev/blog/high-performance-cpp-gc)
- [Perceus: Garbage Free Reference Counting with Reuse](https://www.microsoft.com/en-us/research/uploads/prod/2020/11/perceus-tr-v1.pdf)
- [Boehm GC](https://www.hboehm.info/gc/)
- [MPS](https://www.ravenbrook.com/project/mps/)
- [MMTK](https://www.mmtk.io/code)
- [Whiro](https://github.com/JWesleySM/Whiro)<br/>
  This is not GC but a tool to debug GC and memory allocation.

## JIT
- [Machine code generator for C++](https://asmjit.com/)
- [LLVM's Next Generation of JIT API](https://www.youtube.com/watch?v=hILdR8XRvdQ)

## Optimizations
- [Canonicalization](https://sunfishcode.github.io/blog/2018/10/22/Canonicalization.html)

## Hashing & text
- [xxHash](https://github.com/Cyan4973/xxHash) — Collet; the runtime's hash function (`third_party/xxhash.h`).
- [Hacker's Delight](https://en.wikipedia.org/wiki/Hacker%27s_Delight) — Warren; popcount and the bit tricks behind HAMT indexing.
- [The WTF-8 encoding](https://simonsapin.github.io/wtf-8/) — Sapin; Serene strings follow this (`rt/strings.h`).

## Compiler
- [Stack frame layout on x86-64](https://eli.thegreenplace.net/2011/09/06/stack-frame-layout-on-x86-64)
- [Pointers Are Complicated](https://www.ralfj.de/blog/2020/12/14/provenance.html)
- [Pointers Are Complicated III, or: Pointer-integer casts exposed](https://www.ralfj.de/blog/2022/04/11/provenance-exposed.html)
- [A compiler writting journal](https://github.com/DoctorWkt/acwj)
- [The Spineless Tagless G-machine](https://dl.acm.org/doi/pdf/10.1145/99370.99385)
  A great paper on the foundations of laziness in GHC
- [GHC's code generation](https://gitlab.haskell.org/ghc/ghc/-/wikis/commentary/compiler/generated-code)
- [Making a Fast Curry: Push/Enter vs Eval/Apply for Higher-order Languages](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/07/eval-apply.pdf)
- [System V AMD64 ABI](https://gitlab.com/x86-psABIs/x86-64-ABI) — calling conventions, register usage, stack alignment (the fiber context switch follows it).
- [An Introduction to Lock-Free Programming](https://preshing.com/20120612/an-introduction-to-lock-free-programming/) — Preshing; the C/C++ memory model in practice.
- [cppreference: memory order](https://en.cppreference.com/w/c/atomic/memory_order) — the precise semantics of the atomics used throughout the scheduler.
- [Threads Cannot Be Implemented as a Library](https://www.hpl.hp.com/techreports/2004/HPL-2004-209.pdf) — Boehm; why the memory model matters.

## Linker
- [20 part linker essay](https://lwn.net/Articles/276782/)
- [LLD Usage](https://lld.llvm.org/index.html)

## Toolchain Related
- [Building LLVM Distribution](https://llvm.org/docs/BuildingADistribution.html)
- [Meson build system](https://mesonbuild.com/) — builds the C runtime.

## Cross compilation

- [Creating portable Linux binaries](https://blog.gibson.sh/2017/11/26/creating-portable-linux-binaries/#some-general-suggestions)<br/>
  A nice to read article on some of the common problems when linking statically
  with none default libc or libc++

## Lang
- Scheme
  * [Chicken Scheme - Easy-to-use compiler and interpreter, with lots of libraries](https://call-cc.org)
  * [Stalin - Brutally optimizing Scheme compiler, with lots of optimization flags](https://github.com/barak/stalin)
* [Crafting Interpreters](https://craftinginterpreters.com/contents.html)

## Emacs mode
- [Adding A New Language to Emacs](https://www.wilfred.me.uk/blog/2015/03/19/adding-a-new-language-to-emacs/)
- [The Definitive Guide To Syntax Highlighting](https://www.wilfred.me.uk/blog/2014/09/27/the-definitive-guide-to-syntax-highlighting/)
- [NewLisp](https://www.newlisp.org)<br/>
  A lisp based on Fexprs

## Mathematics
- [CS410 course: Advance Functional Programming](https://github.com/pigworker/CS410-18)<br/>
  If you need to learn Agda (We use it for the mathematics side of Serene, to proof certain features)
  check out

- [Programming Language Foundations in Agda](https://plfa.github.io/)<br/>
  This book is an introduction to programming language theory using the proof assistant Agda.

- [Logic and linear algebra: an introduction](https://arxiv.org/pdf/1407.2650v3) <br/>
  An introduction to linear algebra that can be used to model concurrency in Serene

### Curry-Howard correspondence
- [The formulae-as-types notion of construction](https://www.dcc.fc.up.pt/~acm/howard2.pdf)
- [Propositions as Types](https://www.youtube.com/watch?v=IOiZatlZtGU) ([paper](https://homepages.inf.ed.ac.uk/wadler/papers/propositions-as-types/propositions-as-types.pdf)) — Wadler.

### Type Theory
- [Homotopy Type Theory](https://www.cs.cmu.edu/~rwh/courses/hott/)
- [No, dynamic type systems are not inherently more open](https://lexi-lambda.github.io/blog/2020/01/19/no-dynamic-type-systems-are-not-inherently-more-open/)
- [A tutorial implementation of a dependently typed lambda calculus (LambdaPi)](https://www.andres-loeh.de/LambdaPi/) — Löh, McBride & Swierstra; a "build a tiny dependent checker" walkthrough.

- Practical Foundations of Programming Languages
    + [Online copy (2nd Edition Preview)](http://www.cs.cmu.edu/~rwh/pfpl)
    + [Dead-tree copy (2nd Edition)](https://www.amazon.com/Practical-Foundations-Programming-Languages-Robert/dp/1107150302)


- Types and Programming Languages
    + [Online supplements](http://www.cis.upenn.edu/~bcpierce/tapl/)
    + [Dead-tree copy](https://mitpress.mit.edu/books/types-and-programming-languages)

- Advanced Topics in Types and Programming Languages
    + [Online supplements](http://www.cis.upenn.edu/~bcpierce/attapl/)
    + [Dead-tree copy](http://www.amazon.com/exec/obidos/ASIN/0262162288/benjamcpierce)

- A Library of papers on Dependent Type Theory:
    + [Dependent Type Theory Library](https://github.com/dpndnt/library)

- The Works of Per Martin-Löf:
    + [1972](https://github.com/michaelt/martin-lof/blob/master/pdfs/An-Intuitionistic-Theory-of-Types-1972.pdf?raw=true)
    + [1979](https://github.com/michaelt/martin-lof/blob/master/pdfs/Constructive-mathematics-and-computer-programming-1982.pdf?raw=true)
    + [1984](https://github.com/michaelt/martin-lof/blob/master/pdfs/Bibliopolis-Book-retypeset-1984.pdf?raw=true)
    + [The Complete Works of Per Martin-Löf](https://github.com/michaelt/martin-lof)
    + [The collected works of Per Martin-Löf](https://archive-pml.github.io/)

- [Programming In Martin-Löf's Type Theory](http://www.cse.chalmers.se/research/group/logic/book/book.pdf)

- The Works of John Reynolds
    * [Types, Abstraction and Parametric Polymorphism](https://www.cs.cornell.edu/courses/cs7194/2019sp/slides/reynolds-1.pdf)
    * [Parametricity for System F](https://www.cs.utexas.edu/~bornholt/courses/cs345h-24sp/lectures/8-system-f/)
    * [A Logic For Shared Mutable State](http://www.cs.cmu.edu/~jcr/seplogic.pdf)
    * [Course notes on separation logic](http://www.cs.cmu.edu/afs/cs.cmu.edu/project/fox-19/member/jcr/www15818As2011/cs818A3-11.html)
    * [Course notes on denotational semantics](http://www.cs.cmu.edu/~jcr/cs819-00.html)

- [The HoTT book](http://homotopytypetheory.org/book/)
- [Student's Notes on HoTT](https://github.com/RobertHarper/hott-notes)
- [Materials for the Schools and Workshops on UniMath](https://github.com/UniMath/Schools)
- Dependently typed programming with singletons [ACM](https://dl.acm.org/doi/10.1145/2364506.2364522) or [brynmaw](https://repository.brynmawr.edu/cgi/viewcontent.cgi?article=1009&context=compsci_pubs)

### Quantitative Type Theory
- [Syntax and Semantics of Quantitative Type Theory](https://bentnib.org/quantitative-type-theory.html) — Atkey; defines QTT (Serene's `0`/`1`/`ω` quantities).
- [I Got Plenty o' Nuttin'](https://doi.org/10.1007/978-3-319-30936-1_12) — McBride; the precursor motivating resource tracking.
- [Idris 2: Quantitative Type Theory in Practice](https://doi.org/10.4230/LIPIcs.ECOOP.2021.9) — Brady; QTT in a real implementation.

### Bidirectional type checking
- [Complete and Easy Bidirectional Typechecking for Higher-Rank Polymorphism](https://dl.acm.org/doi/10.1145/2500365.2500582) — Dunfield & Krishnaswami (cited in the spec).
- [Bidirectional Typing (survey)](https://arxiv.org/abs/1908.05839) — Dunfield & Krishnaswami; the whole design space.
- [A judgmental reconstruction of modal logic](https://doi.org/10.1017/S0960129501003322) — Pfenning & Davies (cited in the spec for the judgmental rules).

### Normalization by evaluation & elaboration
- [elaboration-zoo](https://github.com/AndrasKovacs/elaboration-zoo) — Kovács; the best practical NbE + elaboration resource.
- [Normalization by Evaluation: Dependent Types and Impredicativity](https://www.cse.chalmers.se/~abela/habil.pdf) — Abel; the theory behind NbE for dependent types.

### Idris2 (the lscz2 host language)
- [Idris2 documentation](https://idris2.readthedocs.io/) — the manual.
- [Type-Driven Development with Idris](https://www.manning.com/books/type-driven-development-with-idris) — Brady; the book.

### Proof Theory

- Frank Pfenning's Lecture Notes
     * [Introductory Course](http://www.cs.cmu.edu/~fp/courses/15317-f09/)
     * [Linear Logic](http://www.cs.cmu.edu/~fp/courses/15816-s12/)
     * [Modal Logic](http://www.cs.cmu.edu/~fp/courses/15816-s10/)

- [Proofs and Types](http://www.paultaylor.eu/stable/prot.pdf)
- [The Blind Spot: Lectures on Logic](http://www.ems-ph.org/books/book.php?proj_nr=136&srch=browse_authors%7CGirard%2C+Jean-Yves)
- [Mustard Watches: An Integrated Approach to Time and Food](http://girard.perso.math.cnrs.fr/mustard/page1.html)

### Category Theory

- Category Theory in Context
     * [Online version](http://www.math.jhu.edu/~eriehl/context.pdf)
     * [Dead-tree version](http://store.doverpublications.com/048680903x.html)
     * [The author's post on the book](https://golem.ph.utexas.edu/category/2016/11/category_theory_in_context.html)

- Practical Foundations of Mathematics
     * [HTML version](http://www.paultaylor.eu/~pt/prafm/)
     * [Dead-tree version](https://www.amazon.com/gp/product/0521631076)

- [Category Theory](http://www.amazon.com/Category-Theory-Oxford-Logic-Guides/dp/0199237182/ref=sr_1_1?ie=UTF8&qid=1439348930&sr=8-1&keywords=awodey+category+theory)

- [Ed Morehouse's Category Theory Lecture Notes](https://emorehouse.wescreates.wesleyan.edu/research/notes/intro_categorical_semantics.pdf)

- Categorical Logic and Type Theory
     * [Jacob's thesis, containing much of what went into the book](http://www.cs.ru.nl/B.Jacobs/PAPERS/PhD.ps)
     * [A definitely not suspicious online copy](https://people.mpi-sws.org/~dreyer/courses/catlogic/jacobs.pdf)
     * [Dead-tree copy](https://www.amazon.com/exec/obidos/ASIN/0444501703/qid%3D922441598/002-9790597-0750031)

- [Introduction to Higher-Order Categorical Logic](https://www.amazon.com/Introduction-Higher-Order-Categorical-Cambridge-Mathematics/dp/0521356539/ref=pd_sim_14_5?_encoding=UTF8&psc=1&refRID=V4H286NSZWK4MWDPV17R)

- [Sheaves in Geometry and Logic](https://www.amazon.com/Sheaves-Geometry-Logic-Introduction-Universitext/dp/0387977104)


### Others

- [Gunter's "Semantics of Programming Language"](http://www.amazon.com/Semantics-Programming-Languages-Structures-Foundations/dp/0262071436/ref=sr_1_1?ie=UTF8&qid=1439349219&sr=8-1&keywords=gunter+semantics+of+programming+languages)

- [Abramsky and Jung's "Domain Theory"](http://citeseerx.ist.psu.edu/viewdoc/summary?doi=10.1.1.50.8851)

- [Realizability: An Introduction to Its Categorical Side](https://www.amazon.com/Realizability-Introduction-its-Categorical-Side/dp/0444550208)


- OPLSS:<br/>
  The Oregon Programming Languages Summer School is a 2 week long
  bootcamp on PLs held annually at the university of Oregon. It's a
  wonderful event to attend but if you can't make it they record all
  their lectures anyways! They're taught be a variety of lecturers
  but they're all world class researchers.

     * [2012](https://www.cs.uoregon.edu/research/summerschool/summer12/curriculum.html)
     * [2013](https://www.cs.uoregon.edu/research/summerschool/summer13/curriculum.html)
     * [2014](https://www.cs.uoregon.edu/research/summerschool/summer14/curriculum.html)
     * [2015](https://www.cs.uoregon.edu/research/summerschool/summer15/curriculum.html)
     * [2016](https://www.cs.uoregon.edu/research/summerschool/summer16/curriculum.php)
     * [2017](https://www.cs.uoregon.edu/research/summerschool/summer17/topics.php)
     * [2018](https://www.cs.uoregon.edu/research/summerschool/summer18/topics.php)

- [SIGPLAN Conferences](https://www.sigplan.org/Conferences/)
- [SIGPLAN](https://sigplan.org)
- [An index of research confs](https://conf.researchr.org)
