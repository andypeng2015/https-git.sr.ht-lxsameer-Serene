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
  = SList   (List Syntax)
  | SSymbol String
  | SFloat  Double
  | SString String
  | SNumber Number
  | SQuote  Syntax


public export
Show Number where
  show (I64 n) = show n


mutual
  showSyntax : Syntax -> String
  showSyntax (SList xs)   = "(\{showSyntaxList xs})"
  showSyntax (SSymbol s)  = s
  showSyntax (SFloat d)   = show d
  showSyntax (SString s)  = show s
  showSyntax (SNumber n)  = show n
  showSyntax (SQuote s)  = showSyntax s

  showSyntaxList : List Syntax -> String
  showSyntaxList []        = ""
  showSyntaxList [x]       = showSyntax x
  showSyntaxList (x :: xs) = "\{showSyntax x} \{showSyntaxList xs}"


public export
Show Syntax where
  show = showSyntax


-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
isDelimiter : Char -> Bool
isDelimiter c =
     isSpace c
  || c == '('
  || c == ')'
  || c == '"'
  || c == '\''
  || c == ';'

-------------------------------------------------------------------------------
-- Parser
-------------------------------------------------------------------------------
record State where
  constructor MkState
  line, col : Nat
  rest : String


||| The Parser data type - takes a string argument
||| and produces a result and the unconsumed string
record Parser a where
  constructor MkParser
  -- The Maybe Monad is used to let us create empty parsers
  runParser : State -> Maybe (State, Result a)


||| Helper function to apply a parser
parse : Parser a -> State -> Maybe (State, Result a)
parse (MkParser p) inp = p inp


Functor Parser where
  map f p = MkParser go
    where
      go st = do
        (st', result_p) <- parse p st
        Just (st', map f result_p)


Applicative Parser where
  pure v = MkParser $ \st => Just (st, ok v)
  pf <*> p = MkParser go
    where
      go st = do
        (st', result_pf) <- parse pf st
        (st'', result_p) <- parse p st'
        Just (st'', result_pf <*> result_p)


Monad Parser where
  p >>= f = MkParser go
    where
      go st = do
        (st', result_p) <- parse p st
        case runResult result_p of
          Left err => Just (st', MkResultT $ pure $ Left err)
          Right x => parse (f x) st'


Alternative Parser where
  empty = MkParser $ \_ => Nothing

  p1 <|> p2 = MkParser $ \st => do
    (st', r1) <- parse p1 st
    case runResult r1 of
        Right _ => Just (st', r1)
        Left _  => parse p2 st
