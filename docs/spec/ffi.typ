= Foreign Function Interface (FFI)

== Design Philosophy

Serene's FFI design acknowledges a fundamental truth: interoperability with existing C libraries is essential,
but C code cannot be made inherently safe without modifying it. Rather than pretending otherwise, Serene makes
the safety boundaries explicit through its effect system and provides frameworks to build safer abstractions incrementally.

== Effect System for Safety

=== The Unsafe Effect

All C FFI calls are marked with the Unsafe effect, which propagates virally through the call stack:

```lisp
; Direct C bindings are always unsafe
(def c-malloc (: unsafe (Int -> CPtr)))
(def c-free (: unsafe (CPtr -> Unit)))
(def strlen (: unsafe (CString -> Nat)))

; Any function calling unsafe code becomes unsafe
(def allocate-buffer (: Int -> (Unsafe CPtr))
  (λ [(: size Int)]
    (c-malloc size)))  ; Unsafe effect propagates

; Safe code cannot call unsafe code
(def pure-function (: Int -> Int)
  (λ [(: x Int)]
    (allocate-buffer x)))  ; COMPILE ERROR: pure function calling unsafe
```

=== Effect Hierarchy

Serene uses a simple effect hierarchy where Unsafe subsumes all other effects:

$sans("Pure") subset.eq sans("IO") subset.eq sans("Unsafe")$

This allows unsafe functions to perform any operation, while maintaining clear boundaries:

```lisp
(def mixed-operation (: String -> (Unsafe String))
  (λ [(: filename String)]
    (let [content (read-file filename)]  ; IO effect ⊆ Unsafe
      (c-strlen content))))              ; Unsafe effect
```

=== Rejected Approaches

*Fine-grained Effect Tracking*: We considered tracking specific unsafe operations (MemoryUnsafe, NullPointer, Segfault) but rejected this as:
- Too complex for practical use
- Impossible to categorize all C library behaviors accurately
- The fundamental issue remains: C code is unpredictably unsafe

*Capability-Based Primary Interface*: While capabilities have merit for sensitive operations, using them as the primary FFI mechanism was rejected because:
- Too heavyweight for simple C function calls
- Doesn't solve the fundamental safety problem
- Reduces ergonomics significantly

== Validation Combinators Framework

=== Foundation

Serene provides composable validation functions that can be combined to create safer C bindings:

```lisp
; Core validation combinators
(def check-not-null (: ∀ [a] (CPtr a) -> (Either NullPtr (CPtr a))))
(def check-errno (: ∀ [a] a -> (Either CError a)))
(def check-range (: Int -> Int -> Int -> (Either RangeError Int)))
(def check-positive (: Int -> (Either RangeError Int)))

; Composition using monadic operations
(def safe-malloc (: Int -> (Unsafe (Either MemoryError CPtr)))
  (λ [(: size Int)]
    (>>= (check-positive size)
         (λ [valid-size]
           (>>= (check-not-null (c-malloc valid-size))
                check-errno)))))
```

=== Resource Management Layer

Built on validation combinators, resource management protocols provide RAII-style safety:

```lisp
(defprotocol SafeResource [r]
  (: safe-acquire (Unsafe (Either Error r)))
  (: safe-release (r -> (Unsafe (Either Error Unit))))
  (: with-resource (∀ [a] (r -> (Unsafe (Either Error a))) -> (Unsafe (Either Error a)))))

; Implementation for files
(definstance (: SafeResource CFile)
  (: safe-acquire
     (λ [(: path String)]
       (>>= (check-not-null (fopen path "r"))
            check-errno)))

  (: safe-release
     (λ [(: file CFile)]
       (check-errno (fclose file))))

  (: with-resource
     (λ [(: action (CFile -> (Unsafe (Either Error a))))]
       (>>= safe-acquire
            (λ [file]
              (finally (action file)
                      (safe-release file)))))))

; Usage
(def read-file-safely (: String -> (Unsafe (Either Error String)))
  (λ [(: path String)]
    (with-resource
      (λ [(: file CFile)]
        (read-all file)))))
```

=== Capability Layer (Optional)

For sensitive operations, capabilities can provide additional access control:

```lisp
; Optional capability tokens for privileged operations
(def with-file-system (: ∀ [a] ((Cap FileSystem) -> (Unsafe a)) -> (Unsafe a)))
(def with-network (: ∀ [a] ((Cap Network) -> (Unsafe a)) -> (Unsafe a)))

; High-privilege operations require explicit capability
(def format-disk (: (Cap FileSystem) -> String -> (Unsafe (Either Error Unit)))
  (λ [(: fs-cap (Cap FileSystem)) (: device String)]
    (c-format-device device)))
```

== Memory Layout and Interoperability

=== Predictable Layout

Serene guarantees predictable memory layouts for FFI interoperability:

```lisp
; C-compatible struct layout
(deftype (: Point (universe 0))
  (: x Float64)   ; 8 bytes, 8-byte aligned
  (: y Float64))  ; 8 bytes, 8-byte aligned
  ; Total: 16 bytes

; Explicit packing when needed
(deftype (: PackedHeader (universe 0))
  (: packed true)
  (: magic UInt32)    ; 4 bytes
  (: version UInt16)  ; 2 bytes
  (: flags UInt16))   ; 2 bytes, total 8 bytes
```

=== No Mandatory Runtime

Serene programs can be compiled to standalone libraries without requiring a runtime, enabling seamless integration with existing systems:

```lisp
; Export C-compatible functions
(def-export add-numbers (: Int -> Int -> Int)
  (λ [(: a Int) (: b Int)]
    (+ a b)))

; Generates C header:
; int add_numbers(int a, int b);
```

== Design Rationale

=== Why This Approach

*Honest About Limitations*: Rather than claiming false safety guarantees, Serene explicitly marks where safety boundaries end. This aligns with the principle of "explicit over implicit."

*Incremental Safety*: The layered approach allows developers to start with basic unsafe bindings and incrementally add safety through validation combinators and resource management.

*Composability*: Validation combinators compose functionally, fitting naturally with Serene's functional programming model.

*Practical Interoperability*: The effect system provides safety guarantees while still allowing necessary interaction with existing C ecosystems.

=== Rejected Alternative: Automatic Safety

We considered requiring all C libraries to be wrapped in safe interfaces, but rejected this because:

- Impossible to retrofit safety onto arbitrary third-party libraries
- Would severely limit interoperability
- Creates a false sense of security
- Conflicts with the principle of "interoperability as necessity"

=== Rejected Alternative: Rust-Style Ownership

We considered adopting Rust's ownership model for FFI safety, but rejected this because:

- Conflicts with garbage collection (our chosen memory management strategy)
- Adds significant complexity to the type system
- Ownership cannot be verified across C boundaries anyway
- Does not align with functional programming paradigms

== Best Practices

=== Wrapping C Libraries

1. Start with basic unsafe bindings for rapid prototyping
2. Add validation combinators for common failure modes
3. Build resource management protocols for stateful APIs
4. Consider capabilities only for truly sensitive operations

=== Error Handling

```lisp
; Prefer explicit Either types over exceptions
(def safe-operation (: CPtr -> (Unsafe (Either Error Result)))
  (λ [(: ptr CPtr)]
    (>>= (check-not-null ptr)
         (λ [valid-ptr]
           (>>= (c-operation valid-ptr)
                check-errno)))))
```

=== Documentation

Always document the safety assumptions and potential failure modes of C bindings:

```lisp
; SAFETY: Assumes ptr points to valid null-terminated string
; FAILURE: Returns Left if ptr is null or operation fails
(def safe-strlen (: CString -> (Unsafe (Either Error Nat))))
```

== Conclusion

Serene's FFI design prioritizes honesty and incrementality over false promises of automatic safety. By making unsafe boundaries explicit and providing frameworks
for building safer abstractions, developers can achieve both safety and interoperability in a principled way.

The effect system ensures that unsafe operations cannot contaminate safe code without explicit acknowledgment, while the validation framework provides the tools
needed to build robust, safe interfaces to C libraries incrementally.
