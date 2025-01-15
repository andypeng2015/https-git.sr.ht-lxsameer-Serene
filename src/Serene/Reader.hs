{-# LANGUAGE DataKinds #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Reader where

import Control.Monad.Reader qualified as R
import Data.Char (isPrint, isSpace)
import Data.Scientific
import Data.Set qualified as Set
import Data.Text qualified as T
import Data.Void
import Error.Diagnose
import Error.Diagnose.Compat.Megaparsec
import Serene.Expr
import Text.Megaparsec
import Text.Megaparsec.Char
import Text.Megaparsec.Char.Lexer qualified as L
import Prelude hiding (all, many, print, some)

type Parser = ParsecT Void Text (R.Reader ParserEnv)

newtype ParserEnv = ParserEnv
    {locator :: Int -> Int -> Metadata}

-- A quick helper to halt the process and throw out a fancy parser
-- error. Have a look at Megaparsec's docs to learn about FancyErrors.
fancyParseError :: (MonadParsec e s m) => Text -> m a
fancyParseError = fancyFailure . Set.singleton . ErrorFail . toString

-- All the chars that will end the parsing process of an entity
terminators :: [Char]
terminators =
    [ ')'
    , '('
    , '['
    , ']'
    , '{'
    , '}'
    , '`'
    , '\''
    , '\"'
    , '\n'
    , ' '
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

stringExpr :: Parser Expr
stringExpr = lexeme $ do
    loc <- getOffset
    str <- toText <$> stringLiteral
    env <- ask
    let at = locator env
    return $ Str (at loc (T.length str)) str

numericSign ::
    (MonadParsec e s m, Token s ~ Char, Num a) =>
    -- | How to parse the number itself
    m a ->
    -- | Parser for signed numbers
    m a
numericSign p =
    option id ((id <$ char '+') <|> (negate <$ char '-')) <*> p

numericExpr :: Parser Expr
numericExpr = do
    loc <- getOffset
    value <- numericSign L.scientific
    let v = fst $ num value
    let l = snd $ num value

    env <- ask
    let at = locator env

    return $ Num (at loc l) v
  where
    num v = case floatingOrInteger v of
        Left d -> (F64 d, (T.length . show @Text) d)
        Right i -> (I64 i, (T.length . show @Text) i)

dissectSymbol :: Int -> [Text] -> Parser Expr
dissectSymbol _ [] = fancyParseError "Empty Symbol??!!"
dissectSymbol offset (x1 : xs)
    | null xs = do
        env <- ask
        let at = locator env
        return $ Sym (at offset (T.length x1)) $ Symbol Nothing x1
    | length xs > 1 = do
        setOffset offset
        fancyParseError "Symbols can't contain more than one '/'."
    | otherwise = case viaNonEmpty head xs of
        Nothing -> fancyParseError "This should never happen"
        Just x -> do
            env <- ask
            let at = locator env
            return $ Sym (at offset (T.length x1 + T.length x + 1)) $ Symbol (Just x1) x

symRest :: Parser Text
symRest = takeWhileP (Just "legal Symbol char") isValid
  where
    isValid t = isPrint t && notElem t terminators && not (isSpace t)

nonTerminatorAnd :: [Char] -> Parser Char
nonTerminatorAnd chars = satisfy (`notElem` (terminators ++ chars)) <?> "Non-terminator character"

symFirstChar :: Parser Text
symFirstChar = toText <$> ((: []) <$> nonTerminatorAnd ['0' .. '9'])

symbolExpr :: Parser Expr
symbolExpr = do
    offset <- getOffset
    p <- parts

    dissectSymbol offset p
  where
    str = (<>) <$> symFirstChar <*> symRest
    parts = T.splitOn "/" <$> str

keyword :: Parser Text
-- TODO: Add support for double colon keywords
keyword = lexeme (char ':' *> takeWhileP (Just "legal Symbol char") isValid)
  where
    isValid t = isPrint t && notElem t terminators && not (isSpace t)

keywordExpr :: Parser Expr
keywordExpr = lexeme $ do
    offset <- getOffset
    kw <- keyword
    env <- ask
    let at = locator env

    Keyword (at offset (T.length kw)) <$> keyword

quote :: Parser Expr
quote = lexeme $ do
    offset <- getOffset
    env <- ask
    let at = locator env

    -- TODO: Calculate the correct length instead of 1
    Quote (at offset 1) <$> (char '\'' *> expr)

parens :: Parser a -> Parser a
parens = between (_symbol "(") (_symbol ")")

listExpr :: Parser Expr
listExpr = lexeme $ do
    offset <- getOffset
    env <- ask
    let at = locator env

    -- TODO: Calculate the correct length instead of 1
    List (at offset 1) <$> elems
  where
    elems = parens $ many expr

expr :: Parser Expr
expr =
    lexeme $
        choice
            [ try numericExpr
            , symbolExpr
            , stringExpr
            , keywordExpr
            , quote
            , listExpr
            ]

allExprs :: Parser [Expr]
allExprs = optional space *> many expr

-- parseFile :: Parser a -> Text -> IO (Either (ParseErrorBundle Text Void) a)
-- parseFile p file = runParser p path <$> fileContent
--   where
--     path = toString file
--     fileContent = decodeUtf8 <$> readFileLBS (toString file) :: IO Text

parseText :: Text -> Text -> Either (ParseErrorBundle Text Void) [Expr]
parseText ns content =
    let pe = ParserEnv{locator = metadataAt ns}
     in R.runReader parser pe
  where
    parser = runParserT allExprs (toString ns) content

instance HasHints Void msg where
    hints _ = []

printParserResult :: Text -> Either (ParseErrorBundle Text Void) [Expr] -> IO ()
printParserResult txt (Left bundle) =
    let diag = errorDiagnosticFromBundle Nothing ("Error: " :: String) Nothing bundle
        --   Creates a new diagnostic with no default hints from the bundle returned by megaparsec
        diag' = addFile diag "user namespace " $ toString txt
     in do
            --   Add the file used when parsing with the same filename given to 'MP.runParser'
            printDiagnostic stderr WithUnicode (TabSize 4) defaultStyle diag'
printParserResult _ (Right []) = do putTextLn ""
printParserResult txt (Right (x : xs)) = do
    putText $ print x <> " "
    printParserResult txt $ Right xs
