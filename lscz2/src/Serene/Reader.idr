{- Serene programming language
Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
-}
module Serene.Reader

import Data.Nat
import Data.List
import Data.List1
import Data.String

import Serene.Core


--------------------------------------------------------------------------------
-- Syntax
--------------------------------------------------------------------------------
public export
data Number
 = I64 Integer


public export
data Syntax
  = SList   Metadata (List Syntax)
  | SSeq    Metadata (List Syntax)
  | SSymbol Metadata String
  | SFloat  Metadata Double
  | SString Metadata String
  | SNumber Metadata Number
  | SQuote         Metadata Syntax
  | SQuasiquote    Metadata Syntax
  | SUnquote       Metadata Syntax
  | SUnquoteSplice Metadata Syntax
  | SKeyword       Metadata String


public export
Show Number where
  show (I64 n) = show n


mutual
  showSyntax : Syntax -> String
  showSyntax (SList   _ xs) = "(\{showSyntaxList xs})"
  showSyntax (SSeq    _ xs) = "[\{showSyntaxList xs}]"
  showSyntax (SSymbol _ s)  = s
  showSyntax (SFloat  _ d)  = show d
  showSyntax (SString _ s)  = show s
  showSyntax (SNumber _ n)  = show n
  showSyntax (SQuote         _ s) = "'\{showSyntax s}"
  showSyntax (SQuasiquote    _ s) = "`\{showSyntax s}"
  showSyntax (SUnquote       _ s) = ",\{showSyntax s}"
  showSyntax (SUnquoteSplice _ s) = ",@\{showSyntax s}"
  showSyntax (SKeyword       _ s) = ":\{s}"

  showSyntaxList : List Syntax -> String
  showSyntaxList []        = ""
  showSyntaxList [x]       = showSyntax x
  showSyntaxList (x :: xs) = "\{showSyntax x} \{showSyntaxList xs}"


export
Show Syntax where
  show = showSyntax


public export
HasMetadata Syntax where
  metadata (SList   m _) = m
  metadata (SSeq    m _) = m
  metadata (SSymbol m _) = m
  metadata (SFloat  m _) = m
  metadata (SString m _) = m
  metadata (SNumber m _) = m
  metadata (SQuote         m _) = m
  metadata (SQuasiquote    m _) = m
  metadata (SUnquote       m _) = m
  metadata (SUnquoteSplice m _) = m
  metadata (SKeyword       m _) = m


-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
isDelimiter : Char -> Bool
isDelimiter c =
     isSpace c
  || c == '('
  || c == ')'
  || c == '['
  || c == ']'
  || c == '{'
  || c == '}'
  || c == '"'
  || c == '\''
  || c == ';'
  || c == '#'
  || c == ','
  || c == '`'


||| Characters allowed at the start of a symbol.
isillegalSymbolStart : Char -> Bool
isillegalSymbolStart c =
   c == '#'
  || c == '?'
  || c == '\''
  || c == '`'
  || c == '@'
  || c == '!'


||| Characters allowed in the tail of a symbol.
isSymbolChar : Char -> Bool
isSymbolChar c = not (isDelimiter c) && (not (isillegalSymbolStart c) || isDigit c)
-------------------------------------------------------------------------------
-- Parser
-------------------------------------------------------------------------------
||| Parser state tracks the remaining input, the current source
||| position (line and column), and the namespace of the source.
public export
record PState where
  constructor MkPState
  ns     : String
  line   : Nat
  col    : Nat
  offset : Nat
  rest   : String


||| A parse error bundled with the position where it occurred.
public export
record ParseError where
  constructor MkParseError
  errLine : Nat
  errCol  : Nat
  errType : ErrorType
  errMsg  : String


public export
Show ParseError where
  show e = "\{show e.errLine}:\{show e.errCol}: \{show e.errType}: \{e.errMsg}"

||| Merge two errors, keeping the one that occurred furthest into
||| the input (longest match heuristic). When positions are equal
||| we keep the left error — the caller can refine this policy.
mergeError : ParseError -> ParseError -> ParseError
mergeError e1 e2 =
  case compare (e1.errLine, e1.errCol) (e2.errLine, e2.errCol) of
    GT => e1
    _  => e2


||| Convert a ParseError to the Serene Error type for downstream use.
public export
toSereneError : ParseError -> Error
toSereneError e =
  MkError (metadataAt "reader" (cast e.errLine) (cast e.errCol) 0)
          e.errType e.errMsg
-------------------------------------------------------------------------------
-- CPS Parser
--
-- Modelled after Megaparsec's ParsecT.  Four continuations encode the
-- four possible outcomes:
--
--   cok  — consumed input, succeeded         (commit & produce value)
--   cerr — consumed input, failed            (no backtracking by default)
--   eok  — consumed nothing, succeeded       (e.g. `pure`, `lookAhead`)
--   eerr — consumed nothing, failed          (backtrackable)
--
-- This representation avoids allocating intermediate Maybe/Result like the prev
-- implementation
-------------------------------------------------------------------------------
||| Type of each continuation: takes the result (or error), the
||| current state, and produces the final answer `r`.
||| @ a - The result of a the parser
||| @ r - The state
public export
Ok : Type -> Type -> Type
Ok a r = a -> PState -> r


public export
Err : Type -> Type
Err r = ParseError -> r


||| A CPS parser parameterised over:
|||   `a` — the value it produces on success
|||   `r` — the answer type threaded through the continuations
|||
||| The parser receives the current state and four continuations.
public export
record Parser a where
  constructor MkParser
  unParser : {0 r : Type}
           -> PState
           -> Ok a r     -- consumed-ok
           -> Err r      -- consumed-error
           -> Ok a r     -- empty-ok
           -> Err r      -- empty-error
           -> r
-------------------------------------------------------------------------------
-- Running
-------------------------------------------------------------------------------
||| Run a parser on an input string, producing either a ParseError
||| or the parsed value together with the remaining state.
public export
runParser : Parser a -> String -> String -> Either ParseError (a, PState)
runParser p ns input =
  let st = MkPState ns 1 1 0 input
  in p.unParser st
       (\x, s => Right (x, s))   -- cok
       (\e    => Left e)          -- cerr
       (\x, s => Right (x, s))   -- eok
       (\e    => Left e)          -- eerr


-------------------------------------------------------------------------------
-- Functor / Applicative / Monad
-------------------------------------------------------------------------------
public export
Functor Parser where
  map f p = MkParser $ \st, cok, cerr, eok, eerr =>
    p.unParser st
      (\x, s => cok (f x) s)
      cerr
      (\x, s => eok (f x) s)
      eerr


public export
Applicative Parser where
  pure x = MkParser $ \st, _, _, eok, _ => eok x st

  pf <*> pa = MkParser $ \st, cok, cerr, eok, eerr =>
    let -- If pf consumed, any result from pa is also "consumed"
        paCok = \f, s =>
          pa.unParser s
            (\a, s' => cok (f a) s')
            cerr
            (\a, s' => cok (f a) s')   -- pf consumed, so overall consumed
            cerr                       -- pf consumed, pa empty-err → consumed-err

        -- If pf was empty, pa determines consumed/empty status
        paEok = \f, s =>
          pa.unParser s
            (\a, s' => cok (f a) s')
            cerr
            (\a, s' => eok (f a) s')
            eerr
    in pf.unParser st paCok cerr paEok eerr


public export
Monad Parser where
  pa >>= f = MkParser $ \st, cok, cerr, eok, eerr =>
    let -- pa consumed: everything downstream is "consumed"
        paCok = \a, s =>
          (f a).unParser s cok cerr cok cerr

        -- pa empty: downstream determines consumed/empty
        paEok = \a, s =>
          (f a).unParser s cok cerr eok eerr
    in pa.unParser st paCok cerr paEok eerr


-------------------------------------------------------------------------------
-- Alternative / choice
--
-- `<|>` only backtracks when the left branch consumed nothing (eerr).
-- If the left branch consumed input and failed (cerr), the error is
-- propagated — use `try` to allow backtracking in that case.
-------------------------------------------------------------------------------
public export
Alternative Parser where
  empty = MkParser $ \st, _, _, _, eerr =>
    eerr (MkParseError st.line st.col EmptyParser "empty parser")

  p1 <|> p2 = MkParser $ \st, cok, cerr, eok, eerr =>
    let -- p1 failed without consuming: try p2, merging errors
        p1Eerr = \e1 =>
          let p2Eerr = \e2 => eerr (mergeError e1 e2)
              p2Eok  = \x, s => eok x s
          in p2.unParser st cok cerr p2Eok p2Eerr
    in p1.unParser st cok cerr eok p1Eerr


-------------------------------------------------------------------------------
-- Core combinators
-------------------------------------------------------------------------------
||| `try p` behaves like `p`, but if `p` fails after consuming input
||| the failure is converted to an empty failure, allowing `<|>` to
||| backtrack.
public export
try : Parser a -> Parser a
try p = MkParser $ \st, cok, _, eok, eerr =>
  p.unParser st cok eerr eok eerr


||| `lookAhead p` runs `p` without consuming any input.  If `p`
||| succeeds (consuming or not), the state is rewound and the result
||| is returned as an empty success.
public export
lookAhead : Parser a -> Parser a
lookAhead p = MkParser $ \st, _, cerr, eok, eerr =>
  p.unParser st
    (\x, _ => eok x st)   -- consumed-ok  → rewind, empty-ok
    cerr
    (\x, _ => eok x st)   -- empty-ok     → stay empty-ok
    eerr


||| `notFollowedBy p` succeeds (producing `()`) only when `p` fails.
||| Never consumes input.
public export
notFollowedBy : Parser a -> Parser ()
notFollowedBy p = MkParser $ \st, _, _, eok, eerr =>
  p.unParser st
    (\_, _ => eerr (MkParseError st.line st.col CantParse "unexpected"))
    (\_ => eok () st)
    (\_, _ => eerr (MkParseError st.line st.col CantParse "unexpected"))
    (\_ => eok () st)


||| Fail with a custom error message at the current position.
public export
fail : ErrorType -> String -> Parser a
fail t msg = MkParser $ \st, _, _, _, eerr =>
  eerr (MkParseError st.line st.col t msg)


||| Label a parser — replaces the error message on empty failure,
||| which improves 'expected ...' diagnostics.
public export
label : String -> Parser a -> Parser a
label l p = MkParser $ \st, cok, cerr, eok, eerr =>
  -- update the err record, with errMsg set to l
   p.unParser st cok cerr eok (eerr . { errMsg := l })


-------------------------------------------------------------------------------
-- Character-level primitives
-------------------------------------------------------------------------------
||| Advance the position by one character, updating line/col.
advancePos : PState -> Char -> PState -> PState
advancePos _ '\n' st = { line $= S, col := 1, offset $= S } st
advancePos _ _    st = { col $= S, offset $= S } st


||| Consume a single character that satisfies the predicate.
public export
satisfy : (Char -> Bool) -> Parser Char
satisfy pred = MkParser $ \st, cok, _, _, eerr =>
  case strUncons st.rest of
    Nothing     => eerr (MkParseError st.line st.col CantParse "unexpected end of input")
    Just (c, cs) =>
      if pred c
        then let st' = advancePos st c ({ rest := cs } st)
             in cok c st'
        else eerr (MkParseError st.line st.col CantParse "unexpected '\{Data.String.singleton c}'")


||| Consume a specific character.
public export
char : Char -> Parser Char
char c = label "'\{Data.String.singleton c}'" (satisfy (== c))


||| Consume any single character.
public export
anyChar : Parser Char
anyChar = satisfy (const True)


||| Succeed with the current state without consuming input.
public export
getState : Parser PState
getState = MkParser $ \st, _, _, eok, _ => eok st st


||| Test for end of input.
public export
eof : Parser ()
eof = MkParser $ \st, _, _, eok, eerr =>
  case strUncons st.rest of
    Nothing => eok () st
    Just _  => eerr (MkParseError st.line st.col CantParse "expected end of input")


-------------------------------------------------------------------------------
-- Repetition combinators
-------------------------------------------------------------------------------
||| Parse zero or more occurrences, collecting results in a list.
||| Defined at the `Parser` level so the CPS plumbing is handled by
||| the Monad/Alternative instances — no need to wrestle with the
||| rank-2 `r` inside `unParser`.
public export
many : Parser a -> Parser (List a)
many p = go
  where
    go : Parser (List a)
    go = (do x  <- p
             xs <- go
             pure (x :: xs))
         <|> pure []


||| Parse one or more occurrences.
public export
some : Parser a -> Parser (List a)
some p = (::) <$> p <*> many p


||| Parse zero or more, discarding results.
public export
skipMany : Parser a -> Parser ()
skipMany p = map (const ()) (many p)


-------------------------------------------------------------------------------
-- Useful derived combinators
-------------------------------------------------------------------------------


||| Parse `p` separated by `sep`, zero or more times.
public export
sepBy : Parser a -> Parser sep -> Parser (List a)
sepBy p sep = (p >>= \x => map (x ::) (many (sep *> p))) <|> pure []


||| Parse `p` separated by `sep`, one or more times.
public export
sepBy1 : Parser a -> Parser sep -> Parser (List a)
sepBy1 p sep = p >>= (\x => map (x ::) (many (sep *> p)))


||| Parse `p` between an opening and closing parser.
public export
between : Parser o -> Parser c -> Parser a -> Parser a
between open' close' p = open' *> p <* close'


||| Optionally parse `p`, returning `Nothing` on failure.
public export
optional : Parser a -> Parser (Maybe a)
optional p = map Just p <|> pure Nothing


||| Parse `p`, or return a default value.
public export
option : a -> Parser a -> Parser a
option x p = p <|> pure x


-------------------------------------------------------------------------------
-- S-Expression Grammar
--
-- The grammar we parse:
--
--   program  ::= ws* (sexpr ws*)* eof
--   sexpr    ::= list | quote | string | number | symbol
--   list     ::= '(' ws* (sexpr ws*)* ')'
--   seq      ::= '[' ws* (sexpr ws*)* ']'
--   quote    ::= '\'' sexpr
--   string   ::= '"' strchar* '"'
--   number   ::= '-'? digit+ ('.' digit+)?
--   symbol   ::= symstart symchar*
--   comment  ::= ';' [^\n]* '\n'
--   ws       ::= ' ' | '\n' | '\t' | '\r' | comment
--
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- Whitespace & comments
-------------------------------------------------------------------------------
||| Skip a line comment: ';' through end of line (or end of input).
comment : Parser ()
comment = do
  _ <- char ';'
  skipMany (satisfy (\c => c /= '\n'))
  _ <- optional (char '\n')
  pure ()


||| Skip zero or more whitespace characters and/or comments.
ws : Parser ()
ws = skipMany (map (const ()) (satisfy isSpace) <|> comment)


||| Run a parser, then skip trailing whitespace.
lexeme : Parser a -> Parser a
lexeme p = p <* ws


-------------------------------------------------------------------------------
-- Strings
-------------------------------------------------------------------------------
||| Parse a single character inside a string literal, handling
||| escape sequences.
strChar : Parser Char
strChar = (char '\\' *> escapeChar) <|> satisfy (\c => c /= '"' && c /= '\\')
  where
    escapeChar : Parser Char
    escapeChar =
          (char '"'  *> pure '"')
      <|> (char '\\' *> pure '\\')
      <|> (char 'n'  *> pure '\n')
      <|> (char 't'  *> pure '\t')
      <|> (char 'r'  *> pure '\r')


||| Parse a string literal: `"..."`.
pString : Parser Syntax
pString = label "string" $ do
  start <- getState
  _ <- char '"'
  cs <- many strChar
  _ <- char '"'
  end <- getState
  let m = metadataAt start.ns (cast start.line) (cast start.col)
                     (cast (end.offset `minus` start.offset))
  pure (SString m (pack cs))


-------------------------------------------------------------------------------
-- Numbers
-------------------------------------------------------------------------------
||| Parse one or more digit characters and return them as a list.
digits : Parser (List Char)
digits = some (satisfy isDigit)


||| Parse a number literal.  Supports:
|||   - Integers:  42, -7
|||   - Floats:    3.14, -0.5
|||
||| A sign is only accepted if it is immediately followed by a digit
||| (so that bare `-` or `+` can still be parsed as symbols).
pNumber : Parser Syntax
pNumber = label "number" $ do
  start <- getState
  sign <- option [] (map pure (try signBeforeDigit))
  whole <- digits
  mFrac <- optional (char '.' *> digits)
  -- Make sure the number isn't followed by a symbol character,
  -- which would mean this is actually a symbol like `3x`.
  notFollowedBy (satisfy isSymbolChar)
  end <- getState
  let m        = metadataAt start.ns (cast start.line) (cast start.col)
                             (cast (end.offset `minus` start.offset))
      wholePart = pack (sign ++ whole)
  case mFrac of
    Just frac =>
      let unsigned = pack whole ++ "." ++ pack frac
          negative = sign == ['-']
      in case parseDouble unsigned of
           Just d  => pure (SFloat m (if negative then -d else d))
           Nothing => fail CantParse "invalid float: \{unsigned}"
    Nothing =>
      case parseInteger wholePart of
        Just n  => pure (SNumber m (I64 n))
        Nothing => fail CantParse "invalid integer: \{wholePart}"
  where
    ||| Parse a sign character only when the next char is a digit.
    ||| Uses `try` so that on failure we backtrack and leave the
    ||| sign for the symbol parser.
    signBeforeDigit : Parser Char
    signBeforeDigit = try $ do
      s <- satisfy (\c => c == '-' || c == '+')
      _ <- lookAhead (satisfy isDigit)
      pure s


-------------------------------------------------------------------------------
-- Symbols
-------------------------------------------------------------------------------
||| Parse a symbol: an identifier-like token.
pSymbol : Parser Syntax
pSymbol = label "symbol" $ do
  start <- getState
  c  <- satisfy (\c => not (isDelimiter c) && not (isillegalSymbolStart c))
  cs <- many (satisfy isSymbolChar)
  end <- getState
  let m = metadataAt start.ns (cast start.line) (cast start.col)
                     (cast (end.offset `minus` start.offset))
      raw = pack (c :: cs)
      name = case raw of
               "fn" => "λ"
               "Π" => "∀"
               "Σ" => "∃"
               _   => raw
  case c of
    ':' => case cs of
             (_ :: _) => pure (SKeyword m (pack cs))
             _        => pure (SSymbol m name)
    _   => pure (SSymbol m name)


mutual
  -------------------------------------------------------------------------------
  -- Quote / Quasiquote / Unquote
  -------------------------------------------------------------------------------
  ||| Parse a quoted form: `'expr` → `SQuote expr`.
  pQuote : Parser Syntax
  pQuote = label "quote" $ do
    start <- getState
    _ <- char '\''
    e <- pExpr
    end <- getState
    let m = metadataAt start.ns (cast start.line) (cast start.col)
                       (cast (end.offset `minus` start.offset))
    pure (SQuote m e)


  ||| Parse a quasiquoted form: `` `expr `` → `SQuasiquote expr`.
  pQuasiquote : Parser Syntax
  pQuasiquote = label "quasiquote" $ do
    start <- getState
    _ <- char '`'
    e <- pExpr
    end <- getState
    let m = metadataAt start.ns (cast start.line) (cast start.col)
                       (cast (end.offset `minus` start.offset))
    pure (SQuasiquote m e)


  ||| Parse an unquote-splice or unquote:
  |||   `,@expr` → `SUnquoteSplice expr`
  |||   `,expr`  → `SUnquote expr`
  |||
  ||| `,@` is tried first so that `,@` is never mistaken for `,` followed by `@`.
  pUnquote : Parser Syntax
  pUnquote = label "unquote" $ do
    start <- getState
    _ <- char ','
    splice <- optional (char '@')
    e <- pExpr
    end <- getState
    let m = metadataAt start.ns (cast start.line) (cast start.col)
                       (cast (end.offset `minus` start.offset))
    pure $ case splice of
      Just _  => SUnquoteSplice m e
      Nothing => SUnquote m e


  -------------------------------------------------------------------------------
  -- List
  -------------------------------------------------------------------------------
  ||| Parse a list: `(expr ...)`.
  pList : Parser Syntax
  pList = label "list" $ do
    start <- getState
    _ <- lexeme (char '(')
    xs <- many (lexeme pExpr)
    _ <- char ')'
    end <- getState
    let m = metadataAt start.ns (cast start.line) (cast start.col)
                       (cast (end.offset `minus` start.offset))
    pure (SList m xs)

  -------------------------------------------------------------------------------
  -- Seq
  -------------------------------------------------------------------------------
  ||| Parse a Sequence: `[expr ...]`.
  pSeq : Parser Syntax
  pSeq = label "seq" $ do
    start <- getState
    _ <- lexeme (char '[')
    xs <- many (lexeme pExpr)
    _ <- char ']'
    end <- getState
    let m = metadataAt start.ns (cast start.line) (cast start.col)
                       (cast (end.offset `minus` start.offset))
    pure (SSeq m xs)


  -------------------------------------------------------------------------------
  -- Top-level expression
  -------------------------------------------------------------------------------
  ||| Parse a single S-expression.
  pExpr : Parser Syntax
  pExpr = label "expression" $
        pList
    <|> pSeq
    <|> pQuote
    <|> pQuasiquote
    <|> pUnquote
    <|> pString
    <|> try pNumber
    <|> pSymbol

||| Parse a complete program: zero or more S-expressions surrounded
||| by optional whitespace, followed by end of input.
public export
pProgram : Parser (List Syntax)
pProgram = do
  ws
  xs <- many (lexeme pExpr)
  eof
  pure xs


-------------------------------------------------------------------------------
-- Public entry point
-------------------------------------------------------------------------------
||| Read a source string into a list of S-expressions.
||| Returns either a Serene `ErrorList` (for integration with the
||| rest of the pipeline) or the parsed syntax forms.
public export
readSrc : String -> Either ErrorList (List Syntax)
readSrc src =
  case runParser pProgram "reader" src of
    Left e  => Left (toSereneError e ::: [])
    Right (xs, _) => Right xs


||| Read a source string into a list of S-expressions in the given namespace.
||| @ ns The name of namespace that this source belongs to
||| @ src The actual source code
public export
read : String -> String -> Result (List Syntax)
read ns src =
  case runParser pProgram ns src of
    Left e  => failure (metadataAt ns (cast e.errLine) (cast e.errCol) 0) e.errType e.errMsg
    Right (xs, _) => ok xs
