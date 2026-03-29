# Idris2 Coding Style Guide — lscz2

## 1. File Structure

### 1.1 License Header

Use a `{- -}` block comment for the GPL header. It must be the very first
thing in the file, before the `module` line.

```idris
{- Serene programming language
Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>

This program is free software: ...
-}
module Serene.Foo
```

### 1.2 Imports

Group imports in this order, each group separated by one blank line:

1. Standard library (`Data.*`, `System.*`, etc.)
2. Project imports (`Serene.*`)

```idris
import Data.Nat
import Data.List
import Data.String

import Serene.Core
import Serene.Core.Errors
```

## 2. Section Banners

Divide a file into named sections using this banner styles.

```idris
-------------------------------------------------------------------------------
-- Section Name
-------------------------------------------------------------------------------
```

Sub-sections or closely related groups of definitions may use a single-line
comment instead of a full banner:

```idris
-- Helpers
```

Place one blank line before a banner and one blank line after it.

Why? It helps people like me who struggle with dyslexia.

## 3. Indentation & Line Length

- **2 spaces** per indent level. No tabs.
- Target a soft limit of **120 columns**. Exceed it only when breaking a line
  would hurt readability more than it helps.
- Continuation lines for multi-line expressions are indented **2 spaces**
  beyond the start of the construct they continue.

---


## 4. Types and Data Declarations

### 4.1 `data` declarations

Each constructor on its own line, indented 2 spaces, `=` or `|` aligned:

```idris
public export
data Number
  = I64 Integer


public export
data Syntax
  = SList   Metadata (List Syntax)
  | SSeq    Metadata (List Syntax)
  | SSymbol Metadata String
  | SFloat  Metadata Double
```

Align constructor arguments when the constructors share the same leading
fields, as shown with `SList` / `SSeq` above.

### 4.2 `record` declarations

Field names aligned with spaces so that `:` lines up:

```idris
public export
record PState where
  constructor MkPState
  ns     : String
  line   : Nat
  col    : Nat
  offset : Nat
  rest   : String
```

### 4.3 Type aliases

```idris
public export
Result : Type -> Type
Result a = ResultT Identity a
```

---

## 5. Interface Implementations

Place each interface implementation (`Eq`, `Show`, `Functor`, etc.) directly
after the type it implements, separated by one blank line. Each one begins with
`public export`:

```idris
public export
Show Number where
  show (I64 n) = show n


public export
Eq Location where
  (At l1 c1 n1) == (At l2 c2 n2) = l1 == l2 && c1 == c2 && n1 == n2
```

When a `Show` or `Eq` instance spans many constructors, align the `=` signs
across all clauses:

```idris
public export
Show ErrorType where
  show Absurd                 = "Absurd"
  show TODO                   = "TODO"
  show NoDefinition           = "NoDefinition"
  ...
```

---

## 6. Functions

### 6.1 Type signatures

Always provide an explicit type signature for every top-level definition.
The signature and the body are on consecutive lines with no blank line between:

```idris
mergeError : ParseError -> ParseError -> ParseError
mergeError e1 e2 = ...
```

For long signatures, break after `->`, aligning the next argument under the
first:

```idris
public export
metadataAt : String -> Int -> Int -> Int -> Metadata
metadataAt ns line col len = MkMetadata ns (At line col len)
```

### 6.2 `where` clauses

Indent the `where` keyword 2 spaces. Definitions inside `where` are indented
2 spaces beyond `where`:

```idris
pNumber : Parser Syntax
pNumber = label "number" $ do
  ...
  where
    signBeforeDigit : Parser Char
    signBeforeDigit = try $ do
      s <- satisfy (\c => c == '-' || c == '+')
      _ <- lookAhead (satisfy isDigit)
      pure s
```

### 6.3 `case` expressions

Align the `=>` arrows:

```idris
case compare (e1.errLine, e1.errCol) (e2.errLine, e2.errCol) of
  GT => e1
  _  => e2
```

### 6.4 `let` bindings

Use `let` for intermediate names inside `do` blocks. Align `=` when binding
multiple names in one `let`:

```idris
let m        = metadataAt start.ns (cast start.line) (cast start.col)
                           (cast (end.offset `minus` start.offset))
    wholePart = pack (sign ++ whole)
```

---

## 7. `do` Notation

Use `do` notation for sequencing effectful computations. Bind results to
named variables with `<-`; use `_ <-` for discarded results:

```idris
pList : Parser Syntax
pList = label "list" $ do
  start <- getState
  _ <- lexeme (char '(')
  xs <- many (lexeme pExpr)
  _ <- char ')'
  end <- getState
  let m = metadataAt ...
  pure (SList m xs)
```

---

## 8. Operator Style

- `<|>` — choice; break before the operator when the line is long.
- `<*>`, `*>`, `<*` — applicative sequencing.
- `>>=` — monadic bind, preferring `do` for multi-step chains.
- `$` — low-precedence application to avoid parentheses.
- String interpolation: `"\{expr}"` (no space around braces).

---

## 9. `mutual` Blocks

Use `mutual` to group mutually recursive definitions. Place a section banner
immediately before the `mutual` keyword explaining why the mutual block
exists:

```idris
mutual
  pList : Parser Syntax
  pList = ...

  pExpr : Parser Syntax
  pExpr = ... <|> pList <|> ...
```

---

## 10. Documentation Comments

Use `|||` for Idris doc-comments. Write them on the line(s) immediately above
the definition they document. Prefer full sentences. The first sentence is a
short summary; additional paragraphs provide details.

```idris
||| Parse a single S-expression.
pExpr : Parser Syntax
```

```idris
||| Merge two errors, keeping the one that occurred furthest into
||| the input (longest match heuristic). When positions are equal
||| we keep the left error — the caller can refine this policy.
mergeError : ParseError -> ParseError -> ParseError
```

Use `@ param` tags for non-obvious arguments:

```idris
||| Read a source string into a list of S-expressions.
||| @ ns  The name of namespace that this source belongs to
||| @ src The actual source code
public export
read : String -> String -> Result (List Syntax)
```

Use `--` inline comments sparingly — only when the logic is non-obvious and a
doc-comment on the definition would not suffice.

---

## 11. Blank Lines

| Between | Blank lines |
|---|---|
| Top-level definitions | 2 |
| `public export` annotation and its definition | 0 |
| Section banner and first definition | 1 |
| Last definition and next section banner | 1 |
| Clauses of the same function | 0 |
| `where` keyword and first local definition | 0 |

---

## 12. Totality

Prefer total functions.
