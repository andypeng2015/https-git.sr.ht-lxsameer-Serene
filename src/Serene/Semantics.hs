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
import Serene.Reader


-- rewrite :: Syntax -> Result Expr
-- rewrite (Symbol m Nothing name) = ok $ EAtom m $ Atom name
-- rewrite (Symbol m (Just _) name) = ok $ EAtom m $ Atom name
-- rewrite (Number m _) = todo m "rewrite numbers"
-- rewrite (Keyword m _) = todo m "rewrite kewords"
-- rewrite (String m s) = ok $ EString m s
-- rewrite (Quote m e) = do
--   e' <- rewrite e
--   ok $ EQuote m e'
-- rewrite (QuasiQuote m _) = todo m "rewrite quasi quotes"
-- rewrite (List m exprs) = do
--   es <- rewriteToExprs exprs
--   ok $ EList m es

-- rewriteToExprs :: [Syntax] -> Result [Expr]
-- rewriteToExprs = mapResults rewrite

analyze :: Text -> [Syntax] -> Result [Expr]
analyze _ _ = ok []

-- analyze _ ast = do
--   rewriteToExprs ast
