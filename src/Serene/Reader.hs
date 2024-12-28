{-# LANGUAGE BlockArguments #-}
{-# LANGUAGE DataKinds #-}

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
import Data.Scientific
import Data.Set qualified as Set
import Data.Text (splitOn)
import Data.Void
import Error.Diagnose
import Text.Megaparsec
import Text.Megaparsec.Char
import Text.Megaparsec.Char.Lexer qualified as L
import Prelude hiding (all, many, some)

-- A simple wrapper around the offset value
-- of each token. This exist for a relatively
-- simple future proofing.
newtype Location = At Int
  deriving stock (Eq, Ord, Show)

data Number
  = NInt !Integer
  | NDouble !Double
  deriving stock (Eq, Ord, Show)

data Identifier
  = Identifier
      -- Namespace
      !(Maybe Text)
      -- Symbol itself
      Text
  deriving stock (Eq, Ord, Show)

-- Unchecked expressions. We will type check these and use another
-- datatype to represent well typed expressions
data UExpr
  = Symbol !Location !Identifier
  | String !Location !Text
  | Number !Location !Number
  | Keyword !Location !Text
  | Quote !Location !UExpr
  | List !Location ![UExpr]
  deriving stock (Eq, Ord, Show) -- Functor, Foldable, Traversable

type Parser = Parsec Void Text

-- A quick helper to halt the process and throw out a fancy parser
-- error. Have a look at Megaparsec's docs to learn about FancyErrors.
fancyParseError :: (MonadParsec e s m) => Text -> m a
fancyParseError = fancyFailure . Set.singleton . ErrorFail . toString

-- All the chars that will end the parsing process of an entity
terminators :: [Char]
terminators =
  [ ')',
    '(',
    '[',
    ']',
    '{',
    '}',
    '`',
    '\'',
    '\"',
    '\n',
    ' '
  ]

-- Space consumer. We don't care about multi-line comments
-- Since we do not have any.
sc :: Parser ()
sc =
  L.space
    space1
    (L.skipLineComment ";")
    empty

-- This is a lexer symbol and not a Lisp symbol
_symbol :: Text -> Parser Text
_symbol = L.symbol sc

lexeme :: Parser a -> Parser a
lexeme = L.lexeme sc

stringLiteral :: Parser [Char]
stringLiteral = char '\"' *> manyTill L.charLiteral (char '\"')

stringUExpr :: Parser UExpr
stringUExpr = lexeme $ do
  loc <- getOffset
  str <- toText <$> stringLiteral
  return $ String (At loc) str

numericSign ::
  (MonadParsec e s m, Token s ~ Char, Num a) =>
  -- | How to parse the number itself
  m a ->
  -- | Parser for signed numbers
  m a
numericSign p =
  option id ((id <$ char '+') <|> (negate <$ char '-')) <*> p

numericUExpr :: Parser UExpr
numericUExpr = do
  loc <- getOffset
  value <- numericSign L.scientific
  return $ Number (At loc) $ num value
  where
    num v = case floatingOrInteger v of
      Left d -> NDouble d
      Right i -> NInt i

dissectSymbol :: Int -> [Text] -> Parser Identifier
dissectSymbol _ [] = fancyParseError "Empty Symbol??!!"
dissectSymbol offset (x1 : xs)
  | null xs = return $ Identifier Nothing x1
  | length xs > 1 = do
      setOffset offset
      fancyParseError "Symbols can't contain more than one '/'."
  | otherwise = case viaNonEmpty head xs of
      Nothing -> fancyParseError "This should never happen"
      Just x -> return $ Identifier (Just x1) x

symRest :: Parser Text
symRest = takeWhileP (Just "legal Symbol char") isValid
  where
    isValid t = isPrint t && notElem t terminators && not (isSpace t)

nonTerminatorAnd :: [Char] -> Parser Char
nonTerminatorAnd chars = satisfy (`notElem` (terminators ++ chars)) <?> "Non-terminator character"

symFirstChar :: Parser Text
symFirstChar = toText <$> ((: []) <$> nonTerminatorAnd ['0' .. '9'])

symbol :: Parser Identifier
symbol = do
  offset <- getOffset
  p <- parts
  dissectSymbol offset p
  where
    str = (<>) <$> symFirstChar <*> symRest
    parts = splitOn "/" <$> str

symbolUExpr :: Parser UExpr
symbolUExpr = lexeme do
  offset <- getOffset
  Symbol (At offset) <$> symbol

keyword :: Parser Text
-- TODO: Add support for double colon keywords
keyword = lexeme $ (char ':' *> takeWhileP (Just "legal Symbol char") isValid)
  where
    isValid t = isPrint t && notElem t terminators && not (isSpace t)

keywordUExpr :: Parser UExpr
keywordUExpr = lexeme do
  offset <- getOffset
  Keyword (At offset) <$> keyword

quote :: Parser UExpr
quote = lexeme do
  offset <- getOffset
  Quote (At offset) <$> (char '\'' *> expr)

parens :: Parser a -> Parser a
parens = between (_symbol "(") (_symbol ")")

listUExpr :: Parser UExpr
listUExpr = lexeme do
  offset <- getOffset
  List (At offset) <$> elems
  where
    elems = parens $ many expr

expr :: Parser UExpr
expr =
  lexeme $
    choice
      [ try numericUExpr,
        symbolUExpr,
        stringUExpr,
        keywordUExpr,
        quote,
        listUExpr
      ]

allUExprs :: Parser [UExpr]
allUExprs = many expr

parseFile :: Parser a -> Text -> IO (Either (ParseErrorBundle Text Void) a)
parseFile p file = runParser p path <$> fileContent
  where
    path = toString file
    fileContent = decodeUtf8 <$> readFileLBS (toString file) :: IO Text
