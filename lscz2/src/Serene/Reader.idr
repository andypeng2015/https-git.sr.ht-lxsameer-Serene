module Serene.Reader

import Data.Nat
import Data.List
import Data.List1
import Data.String
import Data.Vect
import Text.Parser

%default covering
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
  showSyntax (SList xs)   = "[" ++ showSyntaxList xs ++ "]"
  showSyntax (SSymbol s)  = s
  showSyntax (SFloat d)   = show d
  showSyntax (SString s)  = show s
  showSyntax (SNumber n)  = show n
  showSyntax (SQuote s)  = showSyntax s

  showSyntaxList : List Syntax -> String
  showSyntaxList []        = ""
  showSyntaxList [x]       = showSyntax x
  showSyntaxList (x :: xs) = showSyntax x ++ ", " ++ showSyntaxList xs


public export
Show Syntax where
  show = showSyntax

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------
isDelimiter : Char -> Bool
isDelimiter c =
     isSpace c
  || c == '('
  || c == ')'
  || c == '"'
  || c == '\''
  || c == ';'

--------------------------------------------------------------------------------
-- Parser
--------------------------------------------------------------------------------
-- ||| The Parser data type - takes a string argument
-- ||| and produces a result and the unconsumed string
-- public export
-- data Parser : Type -> Type where
--   MkParser : (String -> List (a, String)) -> Parser a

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
