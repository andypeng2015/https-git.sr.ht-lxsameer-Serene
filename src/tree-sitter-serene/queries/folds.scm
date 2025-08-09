; folds.scm - Code folding queries for Serene Lisp

; Fold lists (parentheses)
(list
  "(" @fold
  ")" @fold) @fold

; Fold sequences (brackets)
(seq
  "[" @fold
  "]" @fold) @fold

; Fold function definitions
(list . (atom) @_defn (#eq? @_defn "defn")) @fold

; Fold variable definitions with complex values
(list . (atom) @_def (#eq? @_def "def")
  (atom) ; variable name
  (list)) @fold

; Fold macro definitions
(list . (atom) @_defmacro (#eq? @_defmacro "defmacro")) @fold

; Fold let expressions
(list . (atom) @_let (#match? @_let "^(let|let\\*)$")) @fold

; Fold conditional expressions
(list . (atom) @_cond (#match? @_cond "^(if|when|unless|cond|case)$")) @fold

; Fold loop expressions
(list . (atom) @_loop (#match? @_loop "^(do|loop|while)$")) @fold
