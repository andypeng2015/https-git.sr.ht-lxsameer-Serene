; locals.scm - Scope and variable binding queries for Serene Lisp

; Function definitions create scope
(list . (atom) @_def (#eq? @_def "defn")
  (atom) @definition.function) @scope

; Variable definitions
(list . (atom) @_def (#eq? @_def "def")
  (atom) @definition.var) @scope

; Macro definitions
(list . (atom) @_def (#eq? @_def "defmacro")
  (atom) @definition.macro) @scope

; Let bindings create local scope
(list . (atom) @_let (#match? @_let "^(let|let\\*)$")
  (seq
    (seq
      (atom) @definition.var)*)*) @scope

; Function parameters
(list . (atom) @_defn (#eq? @_defn "defn")
  (atom) ; function name
  (seq
    (atom) @definition.parameter)*) @scope

; Lambda parameters
(list . (atom) @_fn (#match? @_fn "^(fn|lambda)$")
  (seq
    (atom) @definition.parameter)*) @scope

; Variable references
(atom) @reference
