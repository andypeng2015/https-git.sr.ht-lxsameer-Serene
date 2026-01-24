{-# LANGUAGE PatternSynonyms #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE ViewPatterns #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Semantics (
  analyzePass,
) where

import Data.Char (isDigit)
import Data.List.Split
import Data.Text qualified as T
import Serene.Compiler.State
import Serene.Errors
import Serene.Expression
import Serene.Metadata
import Serene.Pipeline
import Serene.Reader (Syntax)
import Serene.Reader qualified as R
import Serene.Result
import Prelude hiding (absurd)


{-
General Notes:
- The output of the semantic analysis should be a valid Serene code. E.g. Expr should
  have the correct form and no need for validation
-}

pattern (:>) :: Char -> Text -> Text
pattern x :> xs <- (T.uncons -> Just (x, xs))


pattern EmptyText :: Text
pattern EmptyText <- (T.uncons -> Nothing)


splitTheAtom :: Metadata -> Text -> Result Expr
splitTheAtom m EmptyText = failure m Can'tParse "Expected an atom, got an empty string"
splitTheAtom m atom@(x :> _)
  | x == '-' && x == '+' && isDigit x = failure m TODO "No numbers yet"
  | x == ':' && T.length atom > 1 = failure m TODO "No keywords yet"
  | x == '?' = failure m TODO "No holes yet"
splitTheAtom m atom = ok $ EAtom m $ Atom atom


defExpr :: Metadata -> [Syntax] -> Result Expr
defExpr m [R.Atom m' name, stx] = do
  expr <- syntaxToExpr stx
  ok $ EDef m (EAtom m' (Atom name)) expr
defExpr m _ = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"


-- Since we chose to change the bootstrapping process, we will stick to simple
-- lambda representation. Will keep it here for reference.
-- lambdaExpr :: Metadata -> [Syntax] -> Result Expr
-- lambdaExpr m elems
--   | odd (length elems) = failure m ArityMismatch "'λ' expects even number of arguments"
--   | otherwise = do
--       exprs <- toExprs elems
--       defs <- pairup (chunksOf 2 exprs)
--       ok $ ELambda m defs
--   where
--     pairup :: [[Expr]] -> Result [(Expr, Expr)]
--     pairup [] = ok []
--     pairup ([e, b] : defs) = do
--       rest <- pairup defs
--       ok $ (e, b) : rest
--     pairup _ = $absurd m

lambdaExpr :: Metadata -> [Syntax] -> Result Expr
lambdaExpr m [params, body] = do
  params' <- syntaxToExpr params
  body' <- syntaxToExpr body
  ok $ ELambda m params' body'
lambdaExpr m _ = failure m ArityMismatch "'λ' expects exactly two arguments"


muExpr :: Metadata -> [Syntax] -> Result Expr
muExpr m [params, body] = do
  params' <- syntaxToExpr params
  body' <- syntaxToExpr body
  ok $ EMu m params' body'
muExpr m _ = failure m ArityMismatch "'μ' expects exactly two arguments"


letExpr :: Metadata -> [Syntax] -> Result Expr
letExpr m [params, body] = do
  params' <- syntaxToExpr params
  body' <- syntaxToExpr body
  ok $ ELet m params' body'
letExpr m _ = failure m ArityMismatch "'let' expects exactly two arguments"


readAtomAsNumber :: Text -> Maybe Number
readAtomAsNumber t =
  case (readMaybe . T.unpack) t :: Maybe Integer of
    Just n -> Just $ NI n
    Nothing ->
      case (readMaybe . T.unpack) t :: Maybe Double of
        Nothing -> Nothing
        Just x -> Just $ NF x


syntaxToExpr :: Syntax -> Result Expr
syntaxToExpr (R.Atom m atom) = do
  case firstChar atom of
    Nothing -> $(absurd) m
    Just x ->
      if x `elem` ['-', '+'] || isDigit x
        then do
          case readAtomAsNumber atom of
            Just n -> ok $ ENumber m n
            Nothing -> splitTheAtom m atom
        else splitTheAtom m atom
  where
    firstChar :: Text -> Maybe Char
    firstChar txt =
      if T.null txt
        then Nothing
        else Just (T.head txt)
syntaxToExpr (R.String m s) = ok $ EString m s
syntaxToExpr (R.Quote m expr) = do
  expr' <- syntaxToExpr expr
  ok $ EQuote m expr'
syntaxToExpr (R.QuasiQuote m expr) = do
  expr' <- syntaxToExpr expr
  ok $ EQuasiQuote m expr'
syntaxToExpr (R.Vector m es) = do
  elems <- toExprs es
  ok $ ESeq m elems
-- Create the Expr nodes for the special forms. There is absolutely
-- no reason to have special form in Serene. In fact all of these
-- can be modeled with regular functions. But the goal of the bootstrap
-- version is to reach to a working Serene implementation as soon
-- as possible, and having some functions defined in Haskell, help us
-- with that
syntaxToExpr (R.List m (R.Atom _ "def" : xs)) = defExpr m xs
syntaxToExpr (R.List m (R.Atom _ "λ" : xs)) = lambdaExpr m xs
syntaxToExpr (R.List m (R.Atom _ "μ" : xs)) = muExpr m xs
syntaxToExpr (R.List m (R.Atom _ "let" : xs)) = letExpr m xs
-- Now, just a function application
syntaxToExpr (R.List m syntaxes) = do
  elems <- toExprs syntaxes
  ok $ EList m elems
syntaxToExpr (R.Unquote m stx) = do
  e <- syntaxToExpr stx
  ok $ EUnquote m e
syntaxToExpr (R.UnquoteSplice m stx) = do
  e <- syntaxToExpr stx
  ok $ EUnquoteSplice m e
toExprs :: [Syntax] -> Result [Expr]
toExprs = mapM syntaxToExpr


analyzePass :: [Syntax] -> Pass [Expr]
analyzePass syntaxes = StateT $ \st -> analyze st
  where
    analyze :: CompilerState -> Result ([Expr], CompilerState)
    analyze compilerState = do
      exprs <- toExprs syntaxes
      ok (exprs, compilerState)

-- analyzePass :: Pass [Syntax] [Expr]
-- analyzePass = Pass "Analysis" runPass
--   where
--     runPass :: PassFn [Syntax] [Expr]
--     runPass compilerState syntaxes = do
--       exprs <- toExprs syntaxes
--       ok (compilerState, exprs)
