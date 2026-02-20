{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.HighLevel.Passes (
  analyzePass,
  elaboratePass,
) where

import Serene.Core
import Serene.CoreTT qualified as CoreTT
import Serene.HighLevel.Elab
import Serene.HighLevel.Expression
import Serene.HighLevel.Semantics
import Serene.Pipeline
import Serene.Reader (Syntax)


{- | A compiler pass to convert the Syntax type from the reader
to the high level Serene expressions.
-}
analyzePass :: Pass [Syntax] [Expr]
analyzePass = Pass analyze
  where
    analyze :: [Syntax] -> Result [Expr]
    analyze syntaxes = do
      exprs <- toExprs syntaxes
      ok exprs


elaboratePass :: Pass [Expr] [CoreTT.Term]
elaboratePass = Pass elaborate
  where
    elaborate :: [Expr] -> Result [CoreTT.Term]
    elaborate = mapM elaborateExpr
