-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  alpha
-- Portability :  portable
module Serene.Reader where

import Data.Char (isPrint, isSpace)
import Data.Void
import Text.Megaparsec
import Text.Megaparsec.Char
import Text.Megaparsec.Char.Lexer qualified as L
import Prelude hiding (many)

type Parser = Parsec Void Text

data Expr
  = Atom !Text
  | String !Text
  | Int !Integer
  | Keyword !Text
  | Quote !Expr
  | List ![Expr]
  deriving stock (Eq, Ord, Show)

sc :: Parser ()
sc =
  L.space
    space1
    (L.skipLineComment ";")
    empty

symbol :: Text -> Parser Text
symbol = L.symbol sc

lexeme :: Parser a -> Parser a
lexeme = L.lexeme sc

stringLiteral :: Parser [Char]
stringLiteral = char '\"' *> manyTill L.charLiteral (char '\"')

stringExpr :: Parser Expr
stringExpr = String . toText <$> stringLiteral

integer :: Parser Integer
integer = lexeme L.decimal

integerExpr :: Parser Expr
integerExpr = Int <$> integer

atom :: Parser Text
atom = lexeme (toText <$> str)
  where
    firstChar = toText <$> ((: []) <$> letterChar)
    str = (<>) <$> firstChar <*> atom1

atom1 :: Parser Text
atom1 = lexeme $ takeWhileP (Just "legal atom char") isValid
  where
    isValid t = isPrint t && notElem t terminators && not (isSpace t)
    terminators =
      [ ')',
        '(',
        '\'',
        '\"',
        '\n',
        ' '
      ]

atomExpr :: Parser Expr
atomExpr = Atom <$> atom

keyword :: Parser Text
keyword = lexeme (char ':' *> atom)

keywordExpr :: Parser Expr
keywordExpr = Keyword <$> keyword

quote :: Parser Expr
quote = Quote <$> lexeme (char '\'' *> expr)

parens :: Parser a -> Parser a
parens = between (symbol "(") (symbol ")")

listExpr :: Parser Expr
listExpr = List <$> lexeme elems
  where
    elems = parens $ many expr

expr :: Parser Expr
expr =
  lexeme $
    choice
      [ atomExpr,
        integerExpr,
        stringExpr,
        keywordExpr,
        quote,
        listExpr
      ]

allExprs :: Parser [Expr]
allExprs = many expr
