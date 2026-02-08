{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}
{-# OPTIONS_GHC -Wno-orphans #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Reader where

import Control.Monad.Reader qualified as R
import Data.Char (isPrint, isSpace)
import Data.Set qualified as Set
import Data.Text qualified as T
import Data.Void
import Serene.Compiler.State
import Serene.Errors
import Serene.Metadata
import Serene.Pipeline
import Serene.Result
import Text.Megaparsec hiding (failure)
import Text.Megaparsec.Char
import Text.Megaparsec.Char.Lexer qualified as L
import Prelude hiding (all, many, print, some)


{- | Syntax represent the first layer of abstraction
after parsing the input text. List and Vector here
only refer to the syntactic concepts and not the implementation.
Thus, they are just tagged Haskell Lists under the hood.

Same goes for Atoms as well. Quotes, numbers, symbols and
the rest are just atoms.

Later in the pass pipeline, the Syntax type will be converted
to Expressions.
-}
data Syntax
  = Atom Metadata Text
  | List Metadata [Syntax]
  | Quote Metadata Syntax
  | QuasiQuote Metadata Syntax
  | Unquote Metadata Syntax
  | UnquoteSplice Metadata Syntax
  | Vector Metadata [Syntax]
  | String Metadata Text
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Syntax where
  metadata (Atom m _) = m
  metadata (List m _) = m
  metadata (Quote m _) = m
  metadata (QuasiQuote m _) = m
  metadata (Unquote m _) = m
  metadata (UnquoteSplice m _) = m
  metadata (Vector m _) = m
  metadata (String m _) = m


type Parser = ParsecT Void Text (R.Reader ParserEnv)


newtype ParserEnv = ParserEnv
  {locator :: Int -> Int -> Metadata}


{- | A quick helper to halt the process and throw out a fancy parser
error. Have a look at Megaparsec's docs to learn about FancyErrors.
-}
fancyParseError :: (MonadParsec e s m) => Text -> m a
fancyParseError = fancyFailure . Set.singleton . ErrorFail . toString


-- Space consumer
sc :: Parser ()
sc = L.space space1 (L.skipLineComment ";") empty


lexeme :: Parser a -> Parser a
lexeme = L.lexeme sc


glyph :: Text -> Parser Text
glyph = L.symbol sc


stringLiteral :: Parser Syntax
stringLiteral = lexeme $ do
  loc <- getOffset
  str <- toText <$> (char '"' *> manyTill L.charLiteral (char '"'))
  env <- ask
  let at = locator env
  return $ String (at loc (T.length str)) str


atom :: Parser Syntax
atom = lexeme $ do
  env <- ask
  offset <- getOffset
  p <- parts
  let at = locator env
  return $ Atom (at offset (T.length p)) p
  where
    parts = (<>) <$> firstChar <*> readRest
    firstChar :: Parser Text
    firstChar = toText . (: []) <$> satisfy (`notElem` terminators)
    readRest :: Parser Text
    readRest = takeWhileP (Just "legal Symbol char") isValid
    isValid t = isPrint t && notElem t terminators && not (isSpace t)


quote :: Parser Syntax
quote = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  Quote (at offset 1) <$> (char '\'' *> expr)


quasiquote :: Parser Syntax
quasiquote = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  QuasiQuote (at offset 1) <$> (char '`' *> expr)


unquote :: Parser Syntax
unquote = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  Unquote (at offset 1) <$> (char ',' *> expr)


unquoteSplice :: Parser Syntax
unquoteSplice = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  UnquoteSplice (at offset 2) <$> (string ",@" *> expr)


parens :: Parser a -> Parser a
parens = between (glyph "(") (glyph ")")


brackets :: Parser a -> Parser a
brackets = between (glyph "[") (glyph "]")


list :: Parser Syntax
list = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  List (at offset 1) <$> parens (many expr)


vector :: Parser Syntax
vector = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  Vector (at offset 1) <$> brackets (many expr)


expr :: Parser Syntax
expr =
  lexeme $
    choice
      [ stringLiteral,
        unquoteSplice,
        unquote,
        quote,
        quasiquote,
        atom,
        vector,
        list
      ]


allExprs :: Parser [Syntax]
allExprs = optional space *> many expr <* eof


{- | Terminator characters will force a parser change.
When the parser reaches any of these chars, it will stop
the current parser and start looking for a new match.
-}
terminators :: [Char]
terminators = "()[]{}'\"\n~# "


parseText :: Text -> Text -> Either (ParseErrorBundle Text Void) [Syntax]
parseText ns content =
  let pe = ParserEnv {locator = metadataAt ns}
   in R.runReader (runParserT allExprs (toString ns) content) pe


readStringPass :: Text -> Pass [Syntax]
readStringPass input = StateT $ \st -> readString st
  where
    readString :: CompilerState -> Result ([Syntax], CompilerState)
    readString compilerState = case parseText (inNS compilerState) input of
      Right syntaxes -> ok (syntaxes, compilerState)
      Left err -> failure absurdMetadata Can'tParse $ show @Text err

-- readStringPass :: Pass Text [Syntax]
-- readStringPass = Pass "Read String" runPass
--   where
--     runPass :: PassFn Text [Syntax]
--     runPass compilerState input =
--       case parseText (inNS compilerState) input of
--         Right syntaxes -> ok (compilerState, syntaxes)
--         Left err -> failure absurdMetadata Can'tParse $ show @Text err
