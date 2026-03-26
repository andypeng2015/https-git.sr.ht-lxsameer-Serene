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
  showSyntax (SList xs)   = "[\{showSyntaxList xs}]"
  showSyntax (SSymbol s)  = s
  showSyntax (SFloat d)   = show d
  showSyntax (SString s)  = show s
  showSyntax (SNumber n)  = show n
  showSyntax (SQuote s)  = showSyntax s

  showSyntaxList : List Syntax -> String
  showSyntaxList []        = ""
  showSyntaxList [x]       = showSyntax x
  showSyntaxList (x :: xs) = "\{showSyntax x}, \{showSyntaxList xs}"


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
||| The Parser data type - takes a string argument
||| and produces a result and the unconsumed string
public export
record Parser a where
  constructor MkParser
  runParser : String -> (String, Result a)


-- ||| Helper function to apply a parser
-- export
-- parse : Parser a -> String -> List (a, String)
-- parse (MkParser p) inp = p inp

-- ||| A parser that consumes a single character
-- export
-- item : Parser Char
-- item = MkParser (\inp => case (unpack inp) of
--                             [] => []
--                             (c :: cs) => [(c, pack cs)])

-- --- making the Parser types a monad so that we can
-- --- use the `do` notation

-- public export
-- Functor Parser where
--   -- fmap : (a -> b) -> Parser a -> Parser b
--    map f p = MkParser (\inp => case parse p inp of
--                                     [(v, out)] => [(f v, out)]
--                                     _ => [])

-- public export
-- Applicative Parser where
--   -- pure : a -> Parser a
--   pure v = MkParser (\inp => [(v, inp)])

--   -- (<*>) : Parser (a -> b) -> Parser a -> Parser b
--   pf <*> p = MkParser (\inp => case parse pf inp of
--                                   [(f, out)] => parse (map f p) out
--                                   _ => [])

-- public export
-- Monad Parser where
--   -- (>>=) : Parser a -> (a -> Parser b) -> Parser b
--   p >>= f = MkParser (\inp => case parse p inp of
--                                   [(v, out)] => parse (f v) out
--                                   _ => [])

-- -- make the Parser an instance of the Alternative class so that
-- -- we can use choice and epsilon (no choice) operators

-- public export
-- Alternative Parser where
--   -- empty : Parser a
--   empty = MkParser (\_ => [])

--   -- (<|>) : Parser a -> Parser a -> Parser a
--   p <|> q = MkParser (\inp => case parse p inp of
--                                 [(v, out)] => [(v, out)]
--                                 _ => parse q inp )
