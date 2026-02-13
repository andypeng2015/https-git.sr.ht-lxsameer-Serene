{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.ULC.Semantics (
  analyzePass,
  printerPass,
  evalPass,
  module Serene.ULC.Expression,
) where

import Data.List qualified as L
import Data.Text qualified as T
import Serene.Errors
import Serene.Metadata
import Serene.Pipeline hiding (printerPass)
import Serene.Reader (Syntax)
import Serene.Reader qualified as R
import Serene.Result
import Serene.ULC.Expression
import Prelude hiding (absurd, print)


{-
General Notes:
- The output of the semantic analysis should be a valid Serene code. E.g. Expr should
  have the correct form and no need for validation
-}

defExpr :: Metadata -> [Syntax] -> Result Expr
defExpr _ [R.Atom m' name, stx] = do
  expr <- syntaxToExpr stx
  ok $ EDef m' name expr
defExpr m _ = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"


lambdaExpr :: Metadata -> [Syntax] -> Result Expr
lambdaExpr m [R.Atom _ name, body] = do
  body' <- syntaxToExpr body
  ok $ ELambda m name body'
lambdaExpr m _ = failure m ArityMismatch "'λ' expects exactly two arguments"


syntaxToExpr :: Syntax -> Result Expr
syntaxToExpr (R.Atom m atom) = ok $ EAtom m atom
-- Create the Expr nodes for the special forms. There is absolutely
-- no reason to have special form in Serene. In fact all of these
-- can be modeled with regular functions. But the goal of the bootstrap
-- version is to reach to a working Serene implementation as soon
-- as possible, and having some functions defined in Haskell, help us
-- with that
syntaxToExpr (R.List m (R.Atom _ "def" : xs)) = defExpr m xs
syntaxToExpr (R.List m (R.Atom _ "l" : xs)) = lambdaExpr m xs
syntaxToExpr (R.List m syntaxes) = do
  elems <- toExprs syntaxes
  toApp m elems
  where
    toApp :: Metadata -> [Expr] -> Result Expr
    toApp meta [] = ok $ ENil meta
    toApp meta (e1 : [e2]) = ok $ EApp meta e1 e2
    toApp meta es = failure meta ArityMismatch $ "got: " <> (show . L.length) es
syntaxToExpr stx = todo (metadata stx) "is not supported in ULC"


toExprs :: [Syntax] -> Result [Expr]
toExprs = mapM syntaxToExpr


analyzePass :: Pass (a, [Syntax]) (a, [Expr])
analyzePass = Pass analyze
  where
    analyze :: (a, [Syntax]) -> Result (a, [Expr])
    analyze (env, stxs) = do
      exprs <- toExprs stxs
      ok (env, exprs)


-- Just because the Printable typeclass here is different than the original one
printerPass :: (Printable a) => Pass a Text
printerPass = makePass printEntry
  where
    printEntry :: (Printable a) => a -> Text
    printEntry e = "Repr: \n" <> show e <> "\n\n" <> (toText . print) e


evalPass :: Pass (Env, [Expr]) (Env, [Value])
evalPass = Pass evaluate
  where
    evaluate :: (Env, [Expr]) -> Result (Env, [Value])
    evaluate (env, exprs) = do
      res <- mapEval env exprs
      ok res
