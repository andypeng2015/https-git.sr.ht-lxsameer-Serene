{-# LANGUAGE DataKinds #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Semantics where

import Serene.Errors
import Serene.Expression
import Serene.Pipeline
import Serene.Reader (Syntax)
import Serene.Reader qualified as R


syntaxToExpr :: Syntax -> Result Expr
syntaxToExpr (R.Atom m atom) = ok $ EAtom m $ Atom atom
syntaxToExpr (R.String m s) = ok $ EString m s
syntaxToExpr (R.Quote m expr) = do
  expr' <- syntaxToExpr expr
  ok $ EQuote m expr'
syntaxToExpr (R.QuasiQuote m expr) = do
  expr' <- syntaxToExpr expr
  ok $ EQuasiQuote m expr'
syntaxToExpr (R.Vector m es) = do
  elems <- toExprs es
  ok $ EVector m elems
syntaxToExpr (R.List m syntaxes) = do
  elems <- toExprs syntaxes
  ok $ EList m elems


toExprs :: [Syntax] -> Result [Expr]
toExprs = mapResults syntaxToExpr


analyzePass :: Pass [Syntax] [Expr]
analyzePass = Pass "Analysis" run
  where
    run :: PassFn [Syntax] [Expr]
    run compilerState syntaxes = do
      exprs <- toExprs syntaxes
      ok (compilerState, exprs)
