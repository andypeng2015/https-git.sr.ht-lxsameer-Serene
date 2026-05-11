= Effects and I/O

== Design Philosophy

Serene's effect system makes computational side effects explicit in the type system, ensuring that effectful
operations cannot be confused with pure computations. This maintains the principle of "explicit over implicit"
while enabling safe interaction with the outside world.

== Core Effect Types

=== Pure Computations

Pure functions have no effects and are guaranteed to be referentially transparent:

```lisp
; Pure functions have no effect annotation
(def add (: Int -> Int -> Int)
  (λ [(: x Int) (: y Int)]
    (+ x y)))

; Mathematical computations are pure
(def factorial (: Nat -> Nat)
  (λ [(: n Nat)]
    (match n
      [zero (succ zero)]
      [(succ m) (* n (factorial m))])))
```

=== IO Effect

The IO effect represents computations that interact with the outside world:

```lisp
; Reading from the file system
(def read-file (: String -> (IO String)))

; Writing to standard output
(def print-line (: String -> (IO Unit)))

; Getting current time
(def current-time (: (IO Timestamp)))
```

=== Effect Propagation

Effects propagate through the call stack --- any function calling an effectful function becomes effectful:

```lisp
; This function becomes IO because it calls read-file
(def process-config (: String -> (IO Config))
  (λ [(: path String)]
    (let [content (read-file path)]  ; IO effect
      (parse-config content))))      ; parse-config is pure

; This is a compile error - pure function cannot call IO
(def bad-function (: String -> Config)  ; Claims to be pure
  (λ [(: path String)]
    (process-config path)))  ; ERROR: IO effect in pure context
```

== Error Handling

=== Fallible Operations

I/O operations can fail, so Serene represents this explicitly using Either types:

```lisp
; File operations can fail
(def read-file (: String -> (IO (Either IOError String)))
  (λ [(: path String)]
    (io-try (system-read-file path))))

; Network operations can fail
(def http-get (: URL -> (IO (Either NetworkError Response)))
  (λ [(: url URL)]
    (io-try (system-http-request url))))

; Parsing can fail (but is pure)
(def parse-int (: String -> (Either ParseError Int))
  (λ [(: str String)]
    (if (valid-int-format? str)
        (Right (string-to-int str))
        (Left invalid-format))))
```

=== Composing Fallible Operations

Serene provides monadic operations for composing operations that can fail:

```lisp
; Monadic bind for Either
(def >>= (: ∀ [(: a Type) (: b Type) (: e Type)]
            (Either e a) -> (a -> (Either e b)) -> (Either e b))
  (λ [(: ma (Either e a)) (: f (a -> (Either e b)))]
    (match ma
      [(Left err) (Left err)]
      [(Right val) (f val)])))

; Monadic return for Either
(def return (: ∀ [(: a Type) (: e Type)] a -> (Either e a))
  (λ [(: val a)] (Right val)))

; Example: chaining fallible operations
(def process-number-from-file (: String -> (IO (Either Error Int)))
  (λ [(: path String)]
    (>>= (read-file path)
         (λ [content]
           (>>= (return (parse-int content))
                (λ [num]
                  (if (> num 0)
                      (return num)
                      (Left negative-number))))))))
```

== Do-Notation Equivalent

For ergonomic composition of effectful operations, Serene provides do syntax:

```lisp
; Traditional monadic composition
(def read-two-files (: String -> String -> (IO (Either Error String)))
  (λ [(: path1 String) (: path2 String)]
    (>>= (read-file path1)
         (λ [content1]
           (>>= (read-file path2)
                (λ [content2]
                  (return (string-append content1 content2))))))))

; Equivalent using do-notation
(def read-two-files (: String -> String -> (IO (Either Error String)))
  (λ [(: path1 String) (: path2 String)]
    (do [content1 <- (read-file path1)
         content2 <- (read-file path2)]
        (return (string-append content1 content2)))))
```

== Effect Polymorphism

=== Generic Effectful Functions

Functions can be polymorphic over effects using protocols:

```lisp
; Protocol for functors (containers that can be mapped over)
(defprotocol Functor [f]
  (: map (∀ [(: a Type) (: b Type)]
          (a -> b) -> (f a) -> (f b))))

; Instances for our effect types
(definstance (: Functor (IO))
  (: map (λ [(: f (a -> b)) (: io-a (IO a))]
           (>>= io-a (λ [a] (return (f a)))))))

(definstance (: Functor (Either e))
  (: map (λ [(: f (a -> b)) (: either-a (Either e a))]
           (match either-a
             [(Left err) (Left err)]
             [(Right val) (Right (f val))]))))

; Now we can write generic functions
(def increment-in-context (: ∀ [(: f (Type -> Type))]
                             (Functor f) -> (f Int) -> (f Int))
  (λ [(: dict (Functor f)) (: f-int (f Int))]
    (map (+ 1) f-int)))

; Works with both IO and Either
(increment-in-context (read-int-from-file "number.txt"))  ; IO Int
(increment-in-context (parse-int "42"))                   ; Either Error Int
```

== Async I/O (Preview)

=== Future/Promise Type

Asynchronous operations are represented using Future types:

```lisp
; Async file reading
(def async-read-file (: String -> (Future (Either IOError String))))

; Async HTTP request
(def async-http-get (: URL -> (Future (Either NetworkError Response))))

; Combining async operations
(def fetch-and-process (: URL -> (Future (Either Error ProcessedData)))
  (λ [(: url URL)]
    (async-do [response <- (async-http-get url)
               data <- (return (parse-response response))]
              (return (process-data data)))))
```

=== Async Effect Composition

```lisp
; Racing multiple async operations
(def race-requests (: URL -> URL -> (Future (Either Error Response)))
  (λ [(: url1 URL) (: url2 URL)]
    (async-race (async-http-get url1) (async-http-get url2))))

; Parallel composition
(def parallel-fetch (: (List URL) -> (Future (List (Either Error Response))))
  (λ [(: urls (List URL))]
    (async-parallel (map async-http-get urls))))
```

== Relationship to Totality

=== Maintaining Total Functions

Effects allow Serene to maintain total functions while interacting with the partial external world:

```lisp
; This function is total - it always returns a value
(def safe-divide (: Int -> Int -> (Either DivisionError Int))
  (λ [(: x Int) (: y Int)]
    (if (= y 0)
        (Left division-by-zero)
        (Right (/ x y)))))

; I/O operations are total - they always return either success or failure
(def read-config (: String -> (IO (Either ConfigError Config)))
  (λ [(: path String)]
    (do [content <- (read-file path)]
        (return (parse-config content)))))
```

=== No Runtime Exceptions

Well-typed Serene programs cannot throw runtime exceptions because:

1. All partial operations return Either types
2. Pattern matching ensures all cases are handled
3. Effects are tracked in the type system
4. Totality checker ensures termination

```lisp
; This is guaranteed to handle all cases
(def process-file (: String -> (IO String))
  (λ [(: path String)]
    (do [result <- (read-file path)]
        (match result
          [(Left err) (return (error-message err))]    ; Handle failure
          [(Right content) (return (process content))] ; Handle success
        ))))
```

== Effect Inference

=== Automatic Effect Inference

Serene infers the minimal effects required for unannotated functions:

```lisp
; Effect is inferred as IO
(def load-and-process
  (λ [path]  ; Types and effects inferred
    (let [content (read-file path)]  ; Requires IO
      (process content))))           ; Pure operation

; Equivalent to explicit annotation:
(def load-and-process (: String -> (IO ProcessedData))
  (λ [(: path String)]
    (let [content (read-file path)]
      (process content))))
```

=== Effect Constraints

When inference cannot determine a unique effect, the compiler requests annotation:

```lisp
; This cannot be inferred without more context
(def mystery-function
  (λ [f x]  ; What effects does f have?
    (f x)))

; Compiler error: "Cannot infer effects for function 'f'"
; Solution: add type annotation
(def mystery-function (: ∀ [(: a Type) (: b Type) (: e Effect)]
                          (a -> (e b)) -> a -> (e b))
  (λ [(: f (a -> (e b))) (: x a)]
    (f x)))
```

== Best Practices

=== Effect Boundaries

Keep effects at the boundaries of your program:

```lisp
; Good: effects at the boundary
(def main (: (IO Unit))
  (do [args <- get-command-line-args
       result <- (process-pure args)]  ; process-pure is pure
      (print-result result)))

; Avoid: mixing effects throughout the codebase
(def bad-process (: Data -> (IO ProcessedData))  ; Should be pure
  (λ [(: data Data)]
    (do [timestamp <- current-time]  ; Unnecessary IO dependency
        (return (add-timestamp data timestamp)))))
```

=== Error Accumulation

Use appropriate types for accumulating multiple errors:

```lisp
; For independent validation errors
(def validate-user (: UserData -> (Either (List ValidationError) User))
  (λ [(: data UserData)]
    (combine-validations
      [(validate-email (email data))
       (validate-age (age data))
       (validate-name (name data))])))

; For sequential operations that should stop on first error
(def process-pipeline (: Input -> (Either ProcessError Output))
  (λ [(: input Input)]
    (>>= (step1 input)
         (>>= step2
              (>>= step3
                   return)))))
```

== Design Rationale

=== Why Explicit Effects?

*Predictability*: Effects make side effects visible in types, enabling local reasoning about code behavior.

*Composability*: Effect-polymorphic functions work with any effect type, enabling reusable abstractions.

*Safety*: Effect tracking prevents accidental side effects in pure contexts.

*Debugging*: Effect annotations help identify the source of non-deterministic behavior.

=== Why Not Implicit Effects?

*Hidden Dependencies*: Implicit effects make it unclear what external dependencies a function has.

*Unpredictable Behavior*: Without effect tracking, pure-looking functions might have side effects.

*Testing Difficulty*: Implicit effects make it harder to write deterministic tests.

*Refactoring Brittleness*: Changes to deeply nested functions can accidentally introduce effects.

=== Comparison to Other Approaches

*Monads (Haskell)*: Serene's effects are similar to Haskell's IO monad but integrated more deeply into the type system with better inference.

*Algebraic Effects*: Unlike algebraic effect systems, Serene keeps effects simple and focuses on practical interoperability.

*Exception Systems*: Unlike exceptions, Serene's Either types make failure explicit and force handling at compile time.

== Conclusion

Serene's effect system provides a principled foundation for interacting with the external world while maintaining the language's core guarantees of correctness and predictability. By making effects explicit, Serene enables local reasoning about code behavior while providing the tools necessary for practical software development.

The combination of effect tracking, totality, and explicit error handling ensures that well-typed Serene programs behave predictably and handle all edge cases explicitly.
