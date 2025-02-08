{-# LANGUAGE DataKinds #-}
{-# OPTIONS_GHC -Wno-orphans #-}

module Serene.Reader where

import Control.Monad.Reader qualified as R
import Data.Char (isPrint, isSpace)
import Data.Scientific
import Data.Set qualified as Set
import Data.Text qualified as T
import Data.Void
import Error.Diagnose
import Error.Diagnose.Compat.Megaparsec
import Serene.Metadata
import Text.Megaparsec
import Text.Megaparsec.Char
import Text.Megaparsec.Char.Lexer qualified as L
import Prelude hiding (all, many, print, some)


data Number' = I' !Int | F' !Double
  deriving stock (Eq, Show)


data AST
  = Symbol !Metadata !(Maybe Text) !Text
  | List !Metadata ![AST]
  | Number !Metadata !Number'
  | Keyword !Metadata !Text
  | String !Metadata !Text
  | Quote !Metadata !AST
  | QuasiQuote !Metadata !AST
  deriving stock (Eq, Show)


type Parser = ParsecT Void Text (R.Reader ParserEnv)


newtype ParserEnv = ParserEnv
  {locator :: Int -> Int -> Metadata}


-- A quick helper to halt the process and throw out a fancy parser
-- error. Have a look at Megaparsec's docs to learn about FancyErrors.
fancyParseError :: (MonadParsec e s m) => Text -> m a
fancyParseError = fancyFailure . Set.singleton . ErrorFail . toString


-- Space consumer
sc :: Parser ()
sc = L.space space1 (L.skipLineComment ";") empty


lexeme :: Parser a -> Parser a
lexeme = L.lexeme sc


stringLiteral :: Parser AST
stringLiteral = lexeme $ do
  loc <- getOffset
  str <- toText <$> (char '"' *> manyTill L.charLiteral (char '"'))
  env <- ask
  let at = locator env
  return $ String (at loc (T.length str)) str


numericExpr :: Parser AST
numericExpr = lexeme $ do
  loc <- getOffset
  value <- numericSign L.scientific
  let v = case floatingOrInteger value of
        Left d -> F' d
        Right i -> I' i
  env <- ask
  let at = locator env
  return $ Number (at loc (T.length (show value))) v
  where
    numericSign :: Parser Scientific -> Parser Scientific
    numericSign p = option id ((id <$ char '+') <|> (negate <$ char '-')) <*> p


symbolExpr :: Parser AST
symbolExpr = lexeme $ do
  offset <- getOffset
  p <- parts
  dissectSymbol offset p
  where
    parts = T.splitOn "/" <$> ((<>) <$> firstChar <*> symRest)
    firstChar :: Parser Text
    firstChar = toText <$> ((: []) <$> satisfy (`notElem` terminators))
    symRest :: Parser Text
    symRest = takeWhileP (Just "legal Symbol char") isValid
    isValid t = isPrint t && notElem t terminators && not (isSpace t)


dissectSymbol :: Int -> [Text] -> Parser AST
dissectSymbol _ [] = fancyParseError "Empty Symbol??!!"
dissectSymbol offset [x] = do
  env <- ask
  let at = locator env
  return $ Symbol (at offset (T.length x)) Nothing x
dissectSymbol offset [ns, sym] = do
  env <- ask
  let at = locator env
  return $ Symbol (at offset (T.length $ ns <> sym)) (Just ns) sym
dissectSymbol _ _ = fancyParseError "Multiple namespace delimiters?"


keywordExpr :: Parser AST
keywordExpr = lexeme $ do
  offset <- getOffset
  kw <- char ':' *> takeWhileP (Just "keyword char") isValid
  env <- ask
  let at = locator env
  return $ Keyword (at offset (T.length kw)) kw
  where
    isValid t = isPrint t && notElem t terminators && not (isSpace t)


quoteExpr :: Parser AST
quoteExpr = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  Quote (at offset 1) <$> (char '\'' *> expr)


quasiQuoteExpr :: Parser AST
quasiQuoteExpr = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  QuasiQuote (at offset 1) <$> (char '`' *> expr)


listExpr :: Parser AST
listExpr = lexeme $ do
  offset <- getOffset
  env <- ask
  let at = locator env
  List (at offset 1) <$> parens (many expr)


parens :: Parser a -> Parser a
parens = between (_symbol "(") (_symbol ")")


expr :: Parser AST
expr =
  lexeme $
    choice
      [ quasiQuoteExpr,
        try numericExpr,
        keywordExpr,
        symbolExpr,
        stringLiteral,
        quoteExpr,
        listExpr
      ]


allExprs :: Parser [AST]
allExprs = optional space *> many expr


_symbol :: Text -> Parser Text
_symbol = L.symbol sc


terminators :: [Char]
terminators = "()[]{}'\"\n~# "


parseText :: Text -> Text -> Either (ParseErrorBundle Text Void) [AST]
parseText ns content =
  let pe = ParserEnv {locator = metadataAt ns}
   in R.runReader (runParserT allExprs (toString ns) content) pe


printParserErrors :: Text -> ParseErrorBundle Text Void -> IO ()
printParserErrors txt bundle =
  let diag = errorDiagnosticFromBundle Nothing ("Error: " :: String) Nothing bundle
      --   Creates a new diagnostic with no default hints from the bundle returned by megaparsec
      diag' = addFile diag "user namespace " $ toString txt
   in do
        --   Add the file used when parsing with the same filename given to 'MP.runParser'
        printDiagnostic stderr WithUnicode (TabSize 4) defaultStyle diag'


instance HasHints Void String where
  hints _ = []
