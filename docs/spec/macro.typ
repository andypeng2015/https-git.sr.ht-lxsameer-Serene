= Introduction to Macros

== What Are Macros?

Macros in Serene are compile-time functions that transform code. Unlike simple text substitution, Serene macros operate on structured syntax objects and can perform arbitrary computation during expansion.

```lisp
;; A simple macro that transforms syntax
(defmacro when [(: condition Syntax) (: body Syntax)]
  `(if ,condition ,body unit))

;; Usage
(when (> x 0) (print x))
;; Expands to: (if (> x 0) (print x) unit)
```

== Why Hygienic Macros?

Traditional macro systems suffer from variable capture problems:

```lisp
;; BAD: Non-hygienic macro (like C preprocessor)
(defmacro-unhygienic swap [x y]
  `(let [temp ,x]     ; 'temp' might capture user variable!
     (set! ,x ,y)
     (set! ,y temp)))

;; Problem: what if user has a variable named 'temp'?
(let [temp 42]
  (swap a b)  ; This breaks! User's 'temp' gets overwritten
  temp)       ; Returns the value of 'a', not 42
```

Hygienic macros solve this by automatically managing lexical scope:

```lisp
;; GOOD: Hygienic macro
(defmacro swap [x y]
  `(let [temp ,x]    ; 'temp' gets fresh lexical context
      (set! ,x ,y)
      (set! ,y temp)))

;; Safe: 'temp' in macro doesn't interfere with user code
(let [temp 42]
  (swap a b)  ; Works correctly
  temp)       ; Still 42
```

= Syntax Objects

== Structure of Syntax Objects

Syntax objects are the foundation of hygienic macros. They wrap S-expressions with metadata:

```lisp
(deftype (: Syntax (universe 1))
  (: datum Any)                    ; The actual S-expression data
  (: source-location SourceLoc)    ; File, line, column information
  (: lexical-context LexicalEnv)   ; Scoping information for hygiene
  (: original-syntax Syntax)       ; Original source for error tracing
  (: properties PropertyMap))      ; Extensible metadata

;; Example syntax object
`x  ; Represents the symbol 'x' with full metadata
```

== First-Class Macros with $mu$

Serene treats macros as first-class values using the macro constructor $mu$ (mu), parallel to $lambda$ (lambda) for functions:

```lisp
;; Function constructor
(λ [(: x Int)] (+ x 1))          ; Creates a function

;; Macro constructor with types
(μ [(: x Syntax)] `(+ ,x 1))     ; Creates a macro

;; Macros have types just like functions
;; Type: Syntax -> Syntax
(def my-increment-macro
  (: Syntax -> Syntax)
  (μ [(: x Syntax)] `(+ ,x 1)))

;; More specific macro types
(def increment-fn
  (: Int -> Int)
  (λ [(: x Int)] (+ x 1)))

;; Both can be stored, passed around, composed
(def macro-list
  (: [Syntax -> Syntax])
  [my-increment-macro (μ [(: x Syntax)] `(* ,x 2))])
```

== Creating and Manipulating Syntax Objects

```lisp
;; Template/quasiquote syntax (`)
`(+ 1 2)           ; Creates syntax object for (+ 1 2)
`(f ,x ,y)         ; Unquote (,) inserts syntax objects
`(list ,@args)     ; Splice (,@) inserts multiple syntax objects

;; Syntax object operations
(syntax-datum `hello)          ; Extract the underlying symbol: hello
(syntax-location `hello)       ; Get source location information
(syntax->string `(+ 1 2))      ; Convert to string: "(+ 1 2)"

;; Creating syntax from data
(datum->syntax #f 'hello)       ; Create syntax object from symbol
(datum->syntax ctx '(+ 1 2))    ; Use lexical context from 'ctx'
```

== Lexical Context and Hygiene

Each syntax object carries lexical context that determines variable bindings:

```lisp
;; Macro that creates a binding
(defmacro with-temp [value body]
  (with-syntax [temp (generate-temporary 'temp)]
    `(let [,temp ,value]
        ,body)))

;; The generated 'temp' has fresh lexical context
(with-temp 42
  (+ temp 1))  ; 'temp' refers to macro-generated binding

;; User's 'temp' is in different lexical context
(let [temp "hello"]
  (with-temp 42
    (list temp temp)))  ; Two different 'temp' variables!
```

= Basic Macro Definition

== Simple Macros with defmacro

```lisp
;; Basic syntax transformation with type annotations
(defmacro unless [(: condition Syntax) (: body Syntax)]
  (: Syntax)  ; Return type annotation
  `(if (not ,condition) ,body unit))

;; Usage
(unless (empty? list) (process list))
;; Expands to: (if (not (empty? list)) (process list) unit)

;; Macro with multiple arguments
(defmacro and [(: x Syntax) (: y Syntax)]
  (: Syntax)
  `(if ,x ,y false))

(and (> x 0) (< x 10))
;; Expands to: (if (> x 0) (< x 10) false)
```

== First-Class Macros and Higher-Order Macros

Since macros are first-class values created with $mu$, they can be manipulated like any other value:

```lisp
;; Store typed macros in data structures
(def control-flow-macros
  (: [Syntax -> Syntax -> Syntax -> Syntax])
  [(μ [(: test Syntax) (: then Syntax) (: else Syntax)] `(if ,test ,then ,else))
   (μ [(: condition Syntax) (: body Syntax) (: else Syntax)] `(when ,condition ,body))
   (μ [(: condition Syntax) (: body Syntax) (: else Syntax)] `(unless ,condition ,body))])

;; Apply macros programmatically
(def my-if (: Syntax -> Syntax -> Syntax -> Syntax) (first control-flow-macros))
(my-if (> x 0) (print "positive") (print "non-positive"))

;; Higher-order macros that operate on other macros
(defmacro trace-macro [(: macro-expr (Syntax -> Syntax))]
  (: Syntax -> Syntax)
  `(μ [(: expr Syntax)]
     (let [result (,macro-expr expr)]
       (printf "Macro expanded to: ~a~n" result)
       result)))

;; Create traced versions of existing macros
(def traced-when (: Syntax -> Syntax) (trace-macro when))
```

== Macro Composition

```lisp
;; Compose macros to create new functionality
(defmacro chain-macros [macro1 macro2]
  (μ [expr]
    (let [result1 (,macro1 expr)]
      (,macro2 result1))))

;; Create macro that applies logging then optimization
(def logged-optimized (chain-macros log-expansion optimize-code))

;; Conditional macro application
(defmacro maybe-apply-macro [condition macro]
  (μ [expr]
    (if ,condition
        (,macro expr)
        expr)))
```

== Using the $mu$ Constructor Directly

```lisp
;; Equivalent definitions using μ constructor
(def unless (μ [condition body] `(if (not ,condition) ,body unit)))
(def and (μ [x y] `(if ,x ,y false)))

;; First-class macro manipulation
(def conditional-macros [unless and])
(def my-unless (first conditional-macros))

;; Apply macro at compile time
(my-unless (empty? list) (process list))
```

== Relationship Between defmacro and $mu$

The defmacro form is syntactic sugar for defining and binding a macro created with $mu$:

```lisp
;; These are equivalent:
(defmacro when [(: condition Syntax) (: body Syntax)]
  (: Syntax)
  `(if ,condition ,body unit))

;; Desugars to:
(def when
  (: Syntax -> Syntax -> Syntax)
  (μ [(: condition Syntax) (: body Syntax)] `(if ,condition ,body unit)))

;; This makes the first-class nature explicit
;; You can see that macros are just typed values bound to names
```

== Generic and Polymorphic Macros

Macros can be generic over types, enabling powerful compile-time polymorphism:

```lisp
;; Generic macro that works with any type
(defmacro make-accessor [∀ [(: T Type)] (: field-name Symbol)]
  (: Syntax)
  (let [getter-name (format-symbol "get-~a" field-name)
        setter-name (format-symbol "set-~a!" field-name)]
    `(begin
       (def ,getter-name (: ,T -> FieldType) (λ [(: obj ,T)] (. obj ,field-name)))
       (def ,setter-name (: ,T -> FieldType -> ,T) (λ [(: obj ,T) (: val FieldType)]
                                                     (set-field obj ,field-name val))))))

;; Usage with specific types
(make-accessor Person name)  ; T = Person
(make-accessor Car model)    ; T = Car

;; Macro that requires specific syntax structure
(defmacro typed-let [(: bindings (List (Pair Symbol Syntax))) (: body Syntax)]
  (: Syntax)
  (unless (even? (length bindings))
    (syntax-error "typed-let requires even number of binding elements"))
  `(let [,@(map (λ [(: binding (Pair Symbol Syntax))]
                  `[,(first binding) (: ,(first binding) ,(second binding))])
                bindings)]
     ,body))
```

== Macros with Variable Arguments

```lisp
;; Macro that handles multiple expressions with type safety
(defmacro begin [(: expr ...) (List Syntax)]
  (: Syntax)
  (syntax-case `(expr ...)
    [() `unit]                           ; Empty body
    [(e) `e]                            ; Single expression
    [(e1 e2 ...)                         ; Multiple expressions
     `(let [_ e1] (begin e2 ...))]))    ; Sequential evaluation

;; Usage - type checker ensures all arguments are valid syntax
(begin
  (print "first")
  (print "second")
  (+ 1 2))
;; Expands to nested let expressions

;; Macro with mixed argument types
(defmacro for-loop [(: var Symbol) (: start Syntax) (: end Syntax) (: body Syntax)]
  (: Syntax)
  `(let [,var ,start]
     (while (< ,var ,end)
       ,body
       (set! ,var (+ ,var 1)))))

;; Type error caught at macro expansion time
;; (for-loop "not-a-symbol" 0 10 (print i))  ; ERROR: expected Symbol, got String
```

== Pattern Matching in Macros

```lisp
;; Macro with multiple patterns
(defmacro cond
  [[(test result) ...]
   `(cond-helper ,@(map (λ [clause] `[,(first clause) ,(second clause)])
                          `((test result) ...)))]
  [[]
   `(error "No matching cond clause")])

;; Helper function for expansion
(defmacro cond-helper
  [[test result] rest ...]
   `(if ,test ,result (cond-helper ,@rest))]
  [[]
   `(error "No matching cond clause")])

;; Usage
(cond
  [(< x 0) "negative"]
  [(= x 0) "zero"]
  [(> x 0) "positive"])
```

= Advanced Syntax Manipulation

== Generating Identifiers

```lisp
;; Generate fresh identifiers to avoid capture
(defmacro with-gensyms [names body]
  (let [bindings (map (λ [name]
                        `[,name ,(generate-temporary name)])
                      names)]
    `(with-syntax [,@bindings] ,body)))

;; Usage in macro definition
(defmacro swap [x y]
  (with-gensyms [temp]
    `(let [,temp ,x]
        (set! ,x ,y)
        (set! ,y ,temp))))
```

== Computed Identifiers

```lisp
;; Generate identifiers based on computation
(defmacro make-accessors [fields]
  `(begin
      ,@(map (λ [field]
                (let [getter-name (format-symbol "get-~a" field)
                      setter-name (format-symbol "set-~a!" field)]
                  `(begin
                      (def ,getter-name (λ [obj] (. obj ,field)))
                      (def ,setter-name (λ [obj val] (set-field! obj ,field val))))))
              fields)))

;; Usage
(make-accessors [name age email])
;; Generates: get-name, set-name!, get-age, set-age!, get-email, set-email!
```

== Recursive Macro Expansion

```lisp
;; Macro that expands recursively
(defmacro let*
  [[] body]
  `,body]
  [[[var val] rest ...] body]
  `(let [,var ,val]
      (let* [,@rest] ,body)))

;; Usage
(let* [[x 1]
       [y (+ x 1)]
       [z (* y 2)]]
  (+ x y z))
;; Expands to nested let expressions
```

= Error Handling and Debugging

== Macro Error Messages

```lisp
;; Providing helpful error messages
(defmacro typed-let [bindings body]
  (unless (even? (length bindings))
    (syntax-error "typed-let requires even number of binding elements"
                  :location (syntax-location bindings)))

  (let [pairs (partition 2 bindings)]
    (for [pair pairs]
      (unless (and (symbol? (first pair)) (syntax? (second pair)))
        (syntax-error "Invalid binding pattern in typed-let"
                      :location (syntax-location pair)
                      :expected "symbol followed by type expression")))

    `(let ,(map (λ [[var type]] `[,var (: ,var ,type)]) pairs)
        ,body)))
```

== Source Location Preservation

```lisp
;; Preserve source information through expansion
(defmacro assert [condition message]
  (let [test-loc (syntax-location condition)]
    `(unless ,condition
        (error ,message
               :location ,test-loc
               :assertion ',condition))))

;; Error points to original assertion, not expanded code
(assert (> x 0) "x must be positive")
;; If this fails, error shows location of the assert call
```

== Macro Expansion Tracing

```lisp
;; Debug macro expansion
$ serene repl
> (expand-macro '(when (> x 0) (print x)))
(if (> x 0) (print x) unit)

> (expand-macro-fully '(cond [(< x 0) "neg"] [(> x 0) "pos"]))
(if (< x 0)
    "neg"
    (if (> x 0)
        "pos"
        (error "No matching cond clause")))

> (trace-expansion '(let* [[x 1] [y 2]] (+ x y)))
Expanding (let* [[x 1] [y 2]] (+ x y))
  → (let [x 1] (let* [[y 2]] (+ x y)))
  → (let [x 1] (let [y 2] (+ x y)))
  ✓ Final result
```

== Macro Type System

Serene's macro type system provides compile-time safety and documentation:

```lisp
;; Basic macro types
(def simple-macro (: Syntax -> Syntax) ...)           ; Takes one syntax, returns one
(def binary-macro (: Syntax -> Syntax -> Syntax) ...) ; Takes two syntax arguments
(def variadic-macro (: (List Syntax) -> Syntax) ...)  ; Takes list of syntax

;; More specific syntax types for better error messages
(deftype SymbolSyntax (Syntax Symbol))     ; Syntax that contains a symbol
(deftype NumberSyntax (Syntax Number))     ; Syntax that contains a number
(deftype ListSyntax (Syntax (List Any)))   ; Syntax that contains a list

;; Macro that requires specific syntax forms
(defmacro define-getter [(: field-name SymbolSyntax) (: type-name SymbolSyntax)]
  (: Syntax)
  (let [getter-name (format-symbol "get-~a" (syntax-datum field-name))]
    `(def ,getter-name
       (: ,(syntax-datum type-name) -> FieldType)
       (λ [(: obj ,(syntax-datum type-name))] (. obj ,(syntax-datum field-name))))))

;; Type error prevention at macro expansion time
;; (define-getter "not-symbol" Person)  ; ERROR: expected SymbolSyntax
;; (define-getter age 123)              ; ERROR: expected SymbolSyntax

;; Generic macros with type parameters
(defmacro make-container [∀ [(: T Type)] (: name SymbolSyntax)]
  (: Syntax)
  `(deftype ,(syntax-datum name)
     (: items (List ,T))
     (: add (: ,T -> ,(syntax-datum name) -> ,(syntax-datum name)))
     (: get (: Nat -> ,(syntax-datum name) -> (Maybe ,T)))))
```

= Philosophy and Design Goals

Serene's macro system serves as the primary mechanism for language extension and domain-specific language embedding. Rather than accumulating ad-hoc language features over time, Serene provides a powerful metaprogramming foundation that allows users to build new abstractions within the language itself.

== Macros as Compiler Extensions

Macros in Serene are not simple text substitution mechanisms, but first-class compiler extensions with access to the full language during compilation. This enables:

- *Syntax extension*: Define new syntactic forms that integrate seamlessly with the language
- *Type-level programming*: Generate types, type classes, and dependent type families
- *Proof automation*: Create custom proof tactics and decision procedures
- *Code optimization*: Perform compile-time specialization and optimization

== Preserving Language Guarantees

All macro expansions must preserve Serene's core guarantees:

- *Type safety*: Macro-generated code is subject to the same type checking as hand-written code
- *Totality*: Macros must terminate during expansion, and generated code must be total
- *Effect tracking*: Compile-time effects are tracked and managed through the effect system
- *Reproducibility*: Macro expansions are content-addressable and cacheable

= The Compile-Time Runtime Model

== Unified Execution Environment

Serene employs a unified execution model where the compiler's runtime environment serves as the compile-time environment for the program being compiled. This means:

```lisp
;; The compiler itself runs Serene code
;; Computed values live in compiler memory
;; Macros can call arbitrary Serene functions during expansion

;; Reading configuration at compile time
(def build-config
  (parse-json (read-file "build-config.json")))

(defmacro get-version []
  (get build-config "version"))

;; Usage: version string is baked into binary
(def app-version (get-version)) ; Expands to literal string "1.2.3"
```

== Compile-Time I/O and Effects

The unified runtime model enables powerful compile-time computation:

```lisp
;; Generate types from database schema at compile time
(def db-schema
  (query-database "SELECT * FROM information_schema.columns"))

(defmacro make-record-type [table-name]
  (let [columns (filter (λ [col] (= (get col "table_name") table-name))
                        db-schema)]
    `(deftype ,(string->symbol table-name)
        ,@(map column->field-def columns))))

(make-record-type "users") ; Generates User type from actual DB schema
```

== Persistent Compile-Time Environment

Values computed during macro expansion persist across the compilation session:

```lisp
;; Expensive computation cached across macro expansions
(def optimization-patterns
  (memoize
    (λ []
      (load-and-parse-optimization-rules "rules.json"))))

(defmacro optimize-expression [expr]
  (let [patterns (optimization-patterns)]
    (apply-optimizations patterns expr)))
```

= Type-Level Programming

== Generating Type Definitions

Macros can generate arbitrary type definitions with proper typing:

```lisp
;; Generate dependent types based on compile-time computation
(defmacro make-matrix-type [(: rows NumberSyntax) (: cols NumberSyntax)]
  (: Syntax)  ; Returns syntax that defines a type
  (let [size (* (syntax-datum rows) (syntax-datum cols))]
    `(deftype (: Matrix (universe 0))
        (: data (Vec ,size Float64))
        (: get-element (-> (Fin ,(syntax-datum rows)) (Fin ,(syntax-datum cols)) Float64)))))

;; Usage - type checker ensures arguments are numbers
(make-matrix-type 3 3) ; Generates Matrix3x3 type
;; (make-matrix-type "three" 3) ; ERROR: expected NumberSyntax

;; Generic type generation macro
(defmacro make-sized-type [∀ [(: T Type)] (: type-name SymbolSyntax) (: size NumberSyntax)]
  (: Syntax)
  `(deftype (: ,(syntax-datum type-name) (universe 0))
     (: data (Vec ,(syntax-datum size) ,T))
     (: length Nat ,(syntax-datum size))))

;; Type-safe usage
(make-sized-type Int Buffer 256)      ; Creates Buffer type with 256 Int elements
(make-sized-type String Cache 100)    ; Creates Cache type with 100 String elements
```

== Automatic Derivation

```lisp
;; Derive type class instances automatically
(defmacro derive-eq [type-name]
  (let [constructors (get-type-constructors type-name)]
    `(definstance (: Eq ,type-name)
        (: eq (λ [x y]
                (match [x y]
                  ,@(generate-eq-cases constructors)))))))

(deftype Color
  (: red Color)
  (: green Color)
  (: blue Color))

(derive-eq Color) ; Automatically generates equality instance
```

== Type Family Generation

```lisp
;; Generate parameterized type families
(defmacro make-sized-container [name element-type]
  `(deftype (: ,name (-> Nat (universe 0)))
      (: n Nat)
      (: mk-,name (-> (Vec n ,element-type) (,name n)))
      (: size (-> ∀ [(: m Nat)] (,name m) Nat))
      (: get (-> ∀ [(: m Nat)] (,name m) (Fin m) ,element-type))))

(make-sized-container IntBuffer Int)
(make-sized-container StringBuffer String)
```

= Proof Automation

== Custom Proof Tactics

```lisp
;; Define reusable proof patterns with proper typing
(defmacro induction-on [(: var SymbolSyntax) (: base-case Syntax) (: ind-case Syntax)]
  (: Syntax)  ; Returns syntax representing a proof term
  (case (infer-type (syntax-datum var))
    [Nat `(nat-induction ,(syntax-datum var) ,base-case ,ind-case)]
    [List `(list-induction ,(syntax-datum var) ,base-case ,ind-case)]
    [(Vec n) `(vector-induction ,(syntax-datum var) ,base-case ,ind-case)]
    [else (syntax-error "Cannot infer induction scheme for type"
                        (infer-type (syntax-datum var)))]))

;; Usage becomes much cleaner and type-safe
(def append-length-theorem
  (: ∀ [(: a Type)] (List a) -> (List a) -> (≡ (length (append xs ys))
                                                (+ (length xs) (length ys))))
  (λ [(: xs (List a)) (: ys (List a))]
    (induction-on xs
      (refl)  ; base case: length([] ++ ys) = length([]) + length(ys)
      (cong succ ih)))) ; ind case: use induction hypothesis

;; Type error prevention
;; (induction-on "not-a-variable" (refl) (refl))  ; ERROR: expected SymbolSyntax

;; Macro that generates typed proof terms
(defmacro auto-prove [(: proposition Syntax)]
  (: Syntax)  ; Returns proof term syntax
  (let [proof-term (search-proof-space (syntax-datum proposition))]
    (if proof-term
        `(: ,(syntax-datum proposition) ,proof-term)
        (syntax-error "Could not automatically prove" proposition))))
```

== Decision Procedures

```lisp
;; Automatic proof search for simple properties
(defmacro auto-prove [proposition]
  (let [proof-term (search-proof-space proposition)]
    (if proof-term
        proof-term
        (syntax-error "Could not automatically prove" proposition))))

;; Try various proof strategies
(def trivial-theorem
  (auto-prove (≡ (+ 2 3) 5))) ; Computes proof automatically
```

== Proof Term Generation

```lisp
;; Generate complex proof terms programmatically
(defmacro prove-associativity [operation]
  (let [assoc-proof (generate-associativity-proof operation)]
    `(λ [(: x a) (: y a) (: z a)]
        ,assoc-proof)))

(def plus-associative
  (prove-associativity +)) ; Generates proof of (+ (+ x y) z) ≡ (+ x (+ y z))
```

= Content-Addressable Compile-Time Store

== Store Architecture

Serene uses a Nix-style content-addressable store for compile-time computation results:

```lisp
;; Every compile-time computation gets cached based on inputs
(defmacro load-api-spec [url]
  ;; Compiler creates derivation:
  ;; hash(url + http-get-function + parse-json-function) -> result
  (parse-json (http-get url)))

;; First build: fetches and caches
(load-api-spec "some-api-spec")
;; → /serene/store/abc123-api-spec-result

;; Subsequent builds: uses cache if URL content unchanged
(load-api-spec "some-api-spec")
;; → cache hit, instant result
```

== Effect-Based Caching

Different effects have different caching strategies:

```lisp
;; File dependencies - cache based on content hash
(defmacro include-schema [file-path]
  ;; Derivation: hash(file-content + parse-schema-function)
  (parse-schema (read-file file-path)))

;; Network dependencies - cache based on ETag/headers
(defmacro fetch-external-types [api-url]
  ;; Derivation: hash(response-headers + api-url + fetch-function)
  (generate-types-from-api api-url))

;; Environment dependencies - cache based on env var values
(defmacro conditional-feature [feature-flag]
  ;; Derivation: hash(env-var-value + conditional-logic)
  (if (env-var feature-flag)
    `(include "feature.serene")
    `(include "stub.serene")))
```

== Store Operations

```bash
# Build with caching
$ serene build
Building myapp...
- Computing load-schema("schema.json")... cached as abc123
- Computing fetch-types("api.com")... cached as def456
- Generating code... done

# Force rebuild for determinism checking
$ serene build --check-determinism
Verifying build reproducibility...
- Rebuilding all derivations and comparing results
- ✓ All results match cached versions

# Garbage collection
$ serene gc
Collecting garbage...
- Removed 15 unused derivations (150MB freed)
- Kept 42 reachable derivations
```

= Effect System for Compile-Time Operations

== Compile-Time Effect Types

```lisp
;; Effect annotations for compile-time operations
(def-compile-time-effect (Filesystem file-path)
  :cache-key (file-hash file-path)
  :invalidate-on :content-change)

(def-compile-time-effect (Network url)
  :cache-key (http-headers url)
  :invalidate-on :cache-headers)

(def-compile-time-effect (Environment var-name)
  :cache-key (env-value var-name)
  :invalidate-on :env-change)
```

== Purity Levels

```lisp
;; Pure: Always cacheable, deterministic
(def-pure-macro fibonacci [n]
  ;; Store key: hash(fibonacci-function + n)
  ;; Never invalidated
  (if (< n 2) n (+ (fibonacci (- n 1)) (fibonacci (- n 2)))))

;; Content-Pure: Cacheable based on content
(def-content-pure-macro load-config [file]
  ;; Store key: hash(load-config-function + file-content-hash)
  ;; Invalidated when file changes
  (parse-json (read-file file)))

;; Impure: Limited caching
(def-impure-macro current-timestamp []
  ;; Store key: hash(timestamp-function + current-time)
  ;; Short TTL or no caching
  (get-current-time))
```

== Effect Propagation

```lisp
;; Effects propagate through macro calls
(defmacro process-config-file [file-path]
  ;; Inherits Filesystem effect from read-file
  (let [content (read-file file-path)]
    (validate-and-transform content)))

;; Macro becomes effectful due to nested calls
(defmacro load-and-validate [file-path api-url]
  ;; Combines Filesystem + Network effects
  (let [local-config (read-file file-path)
        remote-schema (http-get api-url)]
    (validate-config local-config remote-schema)))
```

= Pure Compilation Model

== Compiler as Pure Function

The compilation model treats the compiler as a pure function with explicit inputs:

```lisp
;; Traditional approach (impure):
;; compiler(source-files) + implicit(filesystem, network, env) -> binary

;; Serene approach (pure):
;; compile(source-files, dependencies, environment, resources) -> binary

(def compile
  (: CompileInputs -> CompilationResult)
  ;; All compilation dependencies are explicit inputs
  )
```

== Build Configuration

```lisp
;; Explicit build configuration
(def my-build-inputs
  (build-inputs
    :sources (load-source-tree "src/")
    :dependencies {
      "a-url-here"
      (fetch-with-cache "schema-v1.2.json")
    }
    :environment {
      "VERSION" "1.0.0"
      "BUILD_MODE" "release"
      "GIT_COMMIT" (git-rev-parse "HEAD")
    }
    :config (parse-config "build-config.json")))

;; Pure compilation - same inputs always produce same output
(def result (compile my-build-inputs))
```

== Macro Dependency Declaration

```lisp
;; Macros declare their dependencies instead of performing I/O
(defmacro load-schema [file-path]
  (require-dependency file-path)
  `(get-resolved-dependency ,file-path))

;; Build system resolves dependencies before compilation
(def build-with-schema
  (build-inputs
    :sources (load-source-tree "src/")
    :dependencies {
      "schema.json" (slurp "schema.json")  ; Resolved at build time
    }))
```

= Totality and Termination

== Macro Expansion Termination

All macro expansions must terminate:

```lisp
;; Macro expansion functions must be total
(defmacro repeat-n [n expr]
  ;; Structural recursion on n ensures termination
  (if (= n 0)
      `unit
      `(begin ,expr ,(repeat-n (- n 1) expr))))

;; Fuel-based recursion for complex expansions
(defmacro complex-expansion [fuel expr]
  (if (= fuel 0)
      (syntax-error "Expansion fuel exhausted")
      (complex-transform (- fuel 1) expr)))
```

== Compile-Time Resource Limits

```lisp
;; Compiler enforces resource limits during macro expansion
(def-macro-limits
  :max-expansion-depth 1000
  :max-memory-usage "1GB"
  :max-computation-time "30s"
  :max-network-requests 100)

;; Macros can check and manage their resource usage
(defmacro expensive-macro [data]
  (check-memory-usage "expensive-macro")
  (let [result (expensive-computation data)]
    (report-memory-usage "expensive-macro")
    result))
```

== Totality Checking for Generated Code

```lisp
;; Generated code must also satisfy totality requirements
(defmacro generate-recursive-function [name cases]
  (let [generated-body (compile-pattern-matches cases)]
    ;; Verify generated function is structurally recursive
    (check-structural-recursion generated-body)
    `(def ,name ,generated-body)))
```

= Standard Macro Library

== Common Patterns

```lisp
;; Standard library provides common macro patterns
(import serene.macros.common
  [define-getter define-setter define-record
   auto-derive with-resources assert-type])

;; Pattern matching helpers
(import serene.macros.patterns
  [match-lambda case-lambda pattern-lambda])

;; Proof automation
(import serene.macros.proofs
  [auto-induction auto-rewrite simplify-equation])
```

== Syntax Utilities

```lisp
;; Syntax manipulation utilities
(def generate-temporary (: Symbol -> Syntax))
(def syntax-map (: (Syntax -> Syntax) -> Syntax -> Syntax))
(def syntax-filter (: (Syntax -> Bool) -> [Syntax] -> [Syntax]))
(def format-symbol (: String -> Any ... -> Symbol))
```

== Build System Integration

```lisp
;; Macros for build system integration
(defmacro include-at-compile-time [file-path]
  (require-file-dependency file-path)
  `(quote ,(read-file file-path)))

(defmacro embed-resource [resource-path]
  (require-file-dependency resource-path)
  `(vector ,@(file->byte-array resource-path)))
```

= Best Practices

== Macro Design Guidelines

1. *Prefer functions over macros* --- Use macros only when syntax transformation is necessary
2. *Maintain hygiene* --- Don't break variable scoping unless explicitly needed
3. *Provide good error messages* --- Include source locations and helpful suggestions
4. *Document expansions* --- Clearly explain what the macro generates
5. *Test thoroughly* --- Test both successful expansion and error cases

== Performance Considerations

```lisp
;; Cache expensive compile-time computations
(def expensive-lookup-table
  (memoize (λ [] (generate-large-lookup-table))))

(defmacro optimized-lookup [key]
  (let [table (expensive-lookup-table)]
    `(array-ref table ,key)))

;; Prefer compile-time specialization over runtime generics
(defmacro specialized-sort [element-type comparison]
  (generate-optimized-sort-for element-type comparison))
```

== Debugging Strategies

```lisp
;; Use conditional compilation for debug information
(defmacro debug-trace [expr]
  (if (env-var "DEBUG")
      `(let [result ,expr]
          (printf "Debug: ~a = ~a~n" ',expr result)
          result)
      expr))

;; Provide macro expansion introspection
(defmacro expand-and-show [macro-call]
  (let [expansion (expand-macro macro-call)]
    (printf "Expansion: ~a~n" expansion)
    expansion))
```

== Benefits of Typed Macros

Serene's typed macro system provides significant advantages over untyped approaches:

```lisp
;; 1. Early Error Detection
(defmacro safe-division [(: numerator NumberSyntax) (: denominator NumberSyntax)]
  (: Syntax)
  (let [denom-val (syntax-datum denominator)]
    (if (= denom-val 0)
        (syntax-error "Division by zero detected at compile time")
        `(/ ,(syntax-datum numerator) ,denom-val))))

;; Error caught during macro expansion, not runtime
;; (safe-division 10 0)  ; COMPILE ERROR: Division by zero detected

;; 2. Self-Documenting Code
(defmacro define-protocol [(: name SymbolSyntax)
                           (: type-param SymbolSyntax)
                           (: methods (List (Pair SymbolSyntax Syntax)))]
  (: Syntax)
  ;; Types clearly show what this macro expects
  ...)

;; 3. Better IDE Support
;; Type annotations enable:
;; - Autocompletion for macro arguments
;; - Inline error checking
;; - Hover documentation
;; - Refactoring tools

;; 4. Composition Safety
(defmacro compose-macros [(: macro1 (Syntax -> Syntax))
                          (: macro2 (Syntax -> Syntax))]
  (: Syntax -> Syntax)
  (μ [(: expr Syntax)]
    (,macro1 (,macro2 expr))))

;; Type system ensures only compatible macros can be composed
```

= Conclusion

Serene's macro system provides a powerful foundation for language extension and domain-specific programming. By combining hygienic macros,
full syntax objects, first-class macro values, a comprehensive type system for macros, content-addressable caching, and a pure compilation model, Serene enables:

- *Seamless language extension* without modifying the core language
- *Type-safe metaprogramming* with full dependent type support at both the macro and generated code level
- *First-class macro manipulation* through the $mu$ constructor and typed macro values
- *Early error detection* through typed macro parameters and return values
- *Reproducible builds* through content-addressable compilation
- *Practical proof automation* for theorem proving and verification
- *High-performance code generation* through compile-time specialization

The typed macro system ensures that metaprogramming errors are caught early, provides excellent documentation through type signatures,
and enables sophisticated composition patterns. The unified compile-time runtime model allows macros to perform sophisticated computation
while maintaining the language's guarantees of safety, totality, and reproducibility.

Combined with first-class macro values created with $mu$, this makes Serene uniquely powerful for both systems programming and formal
verification applications. The macro system serves as a multiplier for all other language features --- making dependent types more ergonomic,
proof development more automated, and domain-specific languages more natural to embed within Serene programs.
