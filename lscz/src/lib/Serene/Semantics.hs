{-# LANGUAGE PatternSynonyms #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE ViewPatterns #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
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
  | x == '-' || x == '+' || isDigit x = failure m TODO "No numbers yet"
  | x == ':' && T.length atom > 1 = failure m TODO "No keywords yet"
  | x == '?' = failure m TODO "No holes yet"
splitTheAtom m atom = ok $ EAtom m $ Atom atom


defExpr :: Metadata -> [Syntax] -> Result Expr
defExpr m [R.Atom m' name, stx] = do
  expr <- syntaxToExpr stx
  ok $ EDef m (EAtom m' (Atom name)) expr
defExpr m _ = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"


annExpr :: Metadata -> [Syntax] -> Result Expr
annExpr m [R.Atom _ name, ty] = do
  ty' <- syntaxToExpr ty
  ok $ EAnn m (Atom name) ty'
annExpr m _ = failure m MalformedSpecialForm "':' has the following form: '(: SYMBOL TYPE)'"


lambdaExpr :: Metadata -> [Syntax] -> Result Expr
lambdaExpr m [params, body] = do
  params' <- syntaxToExpr params
  body' <- syntaxToExpr body
  ok $ ELambda m params' body'
lambdaExpr m _ = failure m ArityMismatch "'λ' expects exactly two arguments"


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
            Just n -> ok $ ELiteral m $ LNum n
            Nothing -> splitTheAtom m atom
        else splitTheAtom m atom
  where
    firstChar :: Text -> Maybe Char
    firstChar txt =
      if T.null txt
        then Nothing
        else Just (T.head txt)
syntaxToExpr (R.String m s) = ok $ ELiteral m (LStr $ Str s)
syntaxToExpr (R.Quote m expr) = do
  expr' <- syntaxToExpr expr
  ok $ EQuote m expr'
syntaxToExpr (R.QuasiQuote m _) = todo m "quasiquote is not implemented yet"
syntaxToExpr (R.Vector m es) = do
  elems <- toExprs es
  ok $ ELiteral m $ LSeq elems
-- Create the Expr nodes for the special forms. There is absolutely
-- no reason to have special form in Serene. In fact all of these
-- can be modeled with regular functions. But the goal of the bootstrap
-- version is to reach to a working Serene implementation as soon
-- as possible, and having some functions defined in Haskell, help us
-- with that
syntaxToExpr (R.List m (R.Atom _ "def" : xs)) = defExpr m xs
syntaxToExpr (R.List m (R.Atom _ "λ" : xs)) = lambdaExpr m xs
syntaxToExpr (R.List m (R.Atom _ ":" : xs)) = annExpr m xs
-- Now, just a function application
syntaxToExpr (R.List m syntaxes) = do
  elems <- toExprs syntaxes
  ok $ toApp m elems
  where
    toApp :: Metadata -> [Expr] -> Expr
    toApp meta [] = ENil meta
    toApp meta (e1 : es) = EApp meta e1 es
syntaxToExpr (R.Unquote m _) = todo m "unquote is not implemented yet"
syntaxToExpr (R.UnquoteSplice m stx) = todo m "unquote-splice is not implemented yet"


toExprs :: [Syntax] -> Result [Expr]
toExprs = mapM syntaxToExpr


analyzePass :: Pass [Syntax] [Expr]
analyzePass = Pass analyze
  where
    analyze :: [Syntax] -> Result [Expr]
    analyze syntaxes = do
      exprs <- toExprs syntaxes
      ok exprs

-- analyzePass :: Pass [Syntax] [Expr]
-- analyzePass = Pass "Analysis" runPass
--   where
--     runPass :: PassFn [Syntax] [Expr]
--     runPass compilerState syntaxes = do
--       exprs <- toExprs syntaxes
--       ok (compilerState, exprs)
