; highlights.scm - Syntax highlighting queries for Serene Lisp

; Comments
(comment) @comment

; Strings and characters
(string) @string
(character) @string.special

; Numbers
(number) @number

; Quotes and special forms
"'" @operator
"`" @operator
"~" @operator
"~@" @operator

; Parentheses and brackets
["(" ")"] @punctuation.bracket
["[" "]"] @punctuation.bracket

; Special atoms/keywords (common Lisp special forms)
(list . (atom) @keyword
  (#match? @keyword "^(def|defn|defmacro|let|if|when|unless|cond|case|do|loop|recur|fn|lambda|quote|unquote|quasiquote|try|catch|finally|throw|ns|require|use|import|export)$"))

; Function definitions
(list . (atom) @keyword.function
  (#eq? @keyword.function "defn")
  (atom) @function)

(list . (atom) @keyword.function
  (#eq? @keyword.function "def")
  (atom) @variable)

; Macro definitions  
(list . (atom) @keyword.function
  (#eq? @keyword.function "defmacro")
  (atom) @function.macro)

; Boolean and nil literals
(atom) @constant.builtin
  (#match? @constant.builtin "^(true|false|nil)$")

; Type annotations (atoms starting with uppercase)
(atom) @type
  (#match? @type "^[A-Z][a-zA-Z0-9_+\\-*\\/=<>!?]*$")

; Keywords (atoms starting with :)
(atom) @string.special
  (#match? @string.special "^:")

; Built-in functions (common Lisp functions)
(atom) @function.builtin
  (#match? @function.builtin "^(\\+|\\-|\\*|\\/|=|<|>|<=|>=|not=|and|or|not|cons|car|cdr|list|vector|map|filter|reduce|apply|concat|str|print|println|read|eval|load|type|instance\\?)$")

; Variables and general atoms
(atom) @variable

; Quoted expressions
(quote) @string.special
(quasiquote) @string.special  
(unquote) @string.special
(unquote_slicing) @string.special