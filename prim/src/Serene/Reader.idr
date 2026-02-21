-- Serene programming language
-- Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <https://www.gnu.org/licenses/>.
module Serene.Reader

import Data.String
import Data.Vect
import Data.Maybe
import Data.List

import Serene.Core

%default total

{-
  Serene Parser
  ======================

  This module implements a parser for Serene, producing
  an AST (Syntax) with location information for each node.

  Syntaxes will be used to create Exprs later on in the pipeline.
-}

public export
data Syntax : Type where
  Atom : Location -> String -> Syntax            -- e.g., foo, +, lambda
  List : Location -> List Syntax -> Syntax       -- e.g., (+ 1 2)
  Quote : Location -> Syntax -> Syntax           -- e.g., 'x or '(a b c)
  QuasiQuote : Location -> Syntax -> Syntax      -- e.g., `x or `(a ,b c)
  Unquote : Location -> Syntax -> Syntax         -- e.g., ,x
  UnquoteSplice : Location -> Syntax -> Syntax   -- e.g., ,@x
  Seq : Location -> List Syntax -> Syntax        -- e.g., [x y z]
  Str : Location -> String -> Syntax             -- e.g., "hello world"

{-
  Parser State
  ============
  Tracks our position in the input string and current line/column
  for error reporting and location tracking.
-}
record ParserState where
  constructor MkState
  input : String  -- The full input string
  pos : Nat       -- Current position (0-indexed)
  line : Nat      -- Current line number (1-indexed)
  col : Nat       -- Current column number (0-indexed)

{-
  Parser Type
  ===========
  A parser is a function from state to a result containing either:
  - Success: the parsed value and new state
  - Error: an error message
-}
data Parser a = MkParser (ParserState -> Result (a, ParserState))

runParser : Parser a -> ParserState -> Result (a, ParserState)
runParser (MkParser f) = f

Functor Parser where
  map f p = MkParser $ \st => case runParser p st of
    Ok (x, st') => Ok (f x, st')
    Err e => Err e

Applicative Parser where
  pure x = MkParser $ \st => Ok (x, st)
  pf <*> px = MkParser $ \st => case runParser pf st of
    Ok (f, st') => case runParser px st' of
      Ok (x, st'') => Ok (f x, st'')
      Err e => Err e
    Err e => Err e

Monad Parser where
  p >>= f = MkParser $ \st => case runParser p st of
    Ok (x, st') => runParser (f x) st'
    Err e => Err e

{-
  Basic Parser Combinators
  ========================
-}

-- Fail with an error message
fail : Location -> String -> Parser a
fail loc msg = MkParser $ \_ => Err $ ParserError loc $ Just msg

-- Get the current source location
getLocation : Parser Location
getLocation = MkParser $ \st => Ok (At st.line st.col, st)

-- Look at the next character without consuming it
-- Returns Nothing at end of input
peek : Parser (Maybe Char)
peek = MkParser $ \st =>
  if st.pos < length st.input
    then Ok (Just (assert_total $ strIndex st.input (cast st.pos)), st)
    else Ok (Nothing, st)

-- Consume one character and update line/column tracking
advance : Parser ()
advance = MkParser $ \st =>
  if st.pos < length st.input
    then let c = assert_total $ strIndex st.input (cast st.pos)
             newLine = c == '\n'
             newSt = { pos := st.pos + 1
                     , line := if newLine then st.line + 1 else st.line
                     , col := if newLine then 0 else st.col + 1
                     } st
         in Ok ((), newSt)
    else Err $ ParserError (At (length st.input) 0) $ Just "Unexpected end of input"

-- Parse a specific character
parseChar : Char -> Parser ()
parseChar c = do
  loc <- getLocation
  mc <- peek
  case mc of
    Just c' => if c == c' then advance else fail loc $ "Expected '" ++ singleton c ++ "' got: " ++ singleton c'
    Nothing => fail loc "Unexpected end of input"

{-
  Whitespace and Comment Handling
  ================================
-}

isWhitespace : Char -> Bool
isWhitespace c = c == ' ' || c == '\t' || c == '\n' || c == '\r'

-- Skip any amount of whitespace
-- Note: marked 'covering' as it's recursively defined
covering
skipWhitespace : Parser ()
skipWhitespace = do
  mc <- peek
  case mc of
    Just c => if isWhitespace c
              then advance >> skipWhitespace
              else pure ()
    Nothing => pure ()

-- Skip a comment from ; to end of line
covering
skipComment : Parser ()
skipComment = do
  mc <- peek
  case mc of
    Just ';' => skipToEndOfLine
    _ => pure ()
  where
    covering
    skipToEndOfLine : Parser ()
    skipToEndOfLine = do
      mc <- peek
      case mc of
        Just '\n' => advance         -- Stop at newline
        Just _ => advance >> skipToEndOfLine  -- Skip character and continue
        Nothing => pure ()           -- Stop at end of input

-- Skip whitespace and comments in any order
covering
skipWhitespaceAndComments : Parser ()
skipWhitespaceAndComments = do
  skipWhitespace
  mc <- peek
  case mc of
    Just ';' => skipComment >> skipWhitespaceAndComments  -- After comment, check for more whitespace
    _ => pure ()

covering
parseString : Parser Syntax
parseString = do
  loc <- getLocation
  parseChar '"'
  str <- parseStringContent
  parseChar '"'
  pure $ Str loc str
  where
    covering
    parseStringContent : Parser String
    parseStringContent = go ""
      where
        covering
        go : String -> Parser String
        go acc = do
          mc <- peek
          loc <- getLocation
          case mc of
            Just '"' => pure acc  -- End of string
            Just '\\' => do       -- Escape sequence
              advance
              mc' <- peek
              case mc' of
                Just 'n' => advance >> go (acc ++ "\n")
                Just 't' => advance >> go (acc ++ "\t")
                Just 'r' => advance >> go (acc ++ "\r")
                Just '\\' => advance >> go (acc ++ "\\")
                Just '"' => advance >> go (acc ++ "\"")
                _ => fail loc "Invalid escape sequence"
            Just c => advance >> go (acc ++ singleton c)  -- Regular character
            Nothing => fail loc "Unterminated string"

-- Check if a character can be part of an atom
isAtomChar : Char -> Bool
isAtomChar c = not (isWhitespace c) && c /= '(' && c /= ')' &&
  c /= '"' && c /= '\'' && c /= '`' && c /= ';' && c /= '[' && c /= ']' &&
  c /= '{' && c /= '}'

covering
parseAtom : Parser Syntax
parseAtom = do
  loc <- getLocation
  first <- peek
  case first of
    Just c => if isAtomChar c
              then do
                atom <- parseAtomChars
                pure $ Atom loc atom
              else fail loc "Expected atom"
    Nothing => fail loc "Expected atom"
  where
    -- Collect all atom characters into a string
    covering
    parseAtomChars : Parser String
    parseAtomChars = go ""
      where
        covering
        go : String -> Parser String
        go acc = do
          mc <- peek
          case mc of
            Just c => if isAtomChar c
                     then advance >> go (acc ++ singleton c)
                     else pure acc
            Nothing => pure acc

{-
  Main Expression Parser
  ======================
  This is the main entry point for parsing any expression.
  It dispatches to the appropriate parser based on the next character.
-}

covering
parseSyntax : Parser Syntax -- Forward declaration for mutual recursion

{-
  List Parsing
  ============
  Parses parenthesized lists of expressions.

  Example: (+ 1 2) -> List _ [Atom _ "+", Atom _ "1", Atom _ "2"]
-}
covering
parseList : Parser Syntax
parseList = do
  loc <- getLocation
  parseChar '('
  skipWhitespaceAndComments
  elements <- parseListElements
  parseChar ')'
  pure $ List loc elements
  where
    -- Parse zero or more list elements
    covering
    parseListElements : Parser (List Syntax)
    parseListElements = do
      mc <- peek
      case mc of
        Just ')' => pure []  -- Empty list or end of list
        _ => do
          elem <- parseSyntax
          skipWhitespaceAndComments
          rest <- parseListElements
          pure (elem :: rest)

{-
  Seq Parsing
  ============
  Parses square brackets into sequences.

  Example: [+ 1 2] -> Seq _ [Atom _ "+", Atom _ "1", Atom _ "2"]
-}
covering
parseSeq : Parser Syntax
parseSeq = do
  loc <- getLocation
  parseChar '['
  skipWhitespaceAndComments
  elements <- parseElements
  parseChar ']'
  pure $ Seq loc elements
  where
    -- Parse zero or more list elements
    covering
    parseElements : Parser (List Syntax)
    parseElements = do
      mc <- peek
      case mc of
        Just ']' => pure []  -- Empty seq or end of list
        _ => do
          elem <- parseSyntax
          skipWhitespaceAndComments
          rest <- parseElements
          pure (elem :: rest)

{-
  Quote Parsing
  =============
  Parses quoted expressions with the ' prefix.

  Example: 'x -> Quote _ (Atom _ "x")
           '(a b) -> Quote _ (List _ [Atom _ "a", Atom _ "b"])
-}
covering
parseQuote : Parser Syntax
parseQuote = do
  loc <- getLocation
  parseChar '\''
  expr <- parseSyntax
  pure $ Quote loc expr

{-
  Quasiquote Parsing
  ==================
  Parses quasiquoted expressions with the ` prefix.

  Example: `x -> QuasiQuote _ (Atom _ "x")
-}
covering
parseQuasiQuote : Parser Syntax
parseQuasiQuote = do
  loc <- getLocation
  parseChar '`'
  expr <- parseSyntax
  pure $ QuasiQuote loc expr

covering
parseUnquote : Parser Syntax
parseUnquote = do
  loc <- getLocation
  parseChar ','
  mc <- peek
  case mc of
    Just '@' => do
      advance
      expr <- parseSyntax
      pure $ UnquoteSplice loc expr
    _ => do
      expr <- parseSyntax
      pure $ Unquote loc expr

-- Main syntax parser - dispatches based on next character
parseSyntax = do
  skipWhitespaceAndComments
  mc <- peek
  loc <- getLocation
  case mc of
    Just '(' => parseList       -- List
    Just '[' => parseSeq        -- Sequences
    Just '"' => parseString     -- String literal
    Just '\'' => parseQuote     -- Quote form
    Just '`' => parseQuasiQuote -- Quasiquote form
    Just ',' => parseUnquote    -- Unquote / unquote splice
    Just _ => parseAtom         -- Default: parse as atom
    Nothing => fail loc "Unexpected end of input"

covering
parseMany : Parser (List Syntax)
parseMany = do
  skipWhitespaceAndComments
  mc <- peek
  case mc of
    Nothing => pure []  -- End of input
    _ => do
      expr <- parseSyntax
      skipWhitespaceAndComments
      rest <- parseMany
      pure (expr :: rest)

{-
  Public API
  ==========
-}

-- Parse a string containing potentially multiple expressions
-- Returns every top-level expression from the given input
public export
covering
parse : String -> Result (List Syntax)
parse input =
  let initState = MkState input 0 1 0
  in case runParser parseMany initState of
       Ok (tree, state) => Ok tree
       Err e => Err e
