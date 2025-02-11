{-# LANGUAGE DataKinds #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Semantics where

import Serene.Builtins qualified as B
import Serene.Errors
import Serene.Expression qualified as E
import Serene.Reader


rewrite :: AST -> Result E.Expr
rewrite (Symbol m Nothing name) = ok $ E.Symbol (E.Ann E.Unknown' m) name
rewrite (Symbol m (Just _) name) = ok $ E.Symbol (E.Ann E.Unknown' m) name
rewrite (Number m _) = undefined
rewrite (Keyword m _) = undefined
rewrite (String m s) = ok $ E.Str (E.Ann E.String' m) s
rewrite (Quote _ _) = undefined
rewrite (QuasiQuote _ _) = undefined
rewrite (List m []) = ok $ E.Nil (E.Ann E.Nil' m)
rewrite (List m ((Symbol _ Nothing "definition") : xs)) = do
  args <- foldResults rewrite xs
  ok $ E.Builtin (E.Ann ty m) ty B.definition args
  where
    ty = E.Fn' [E.Symbol', E.U' 0] E.Symbol'
rewrite (List m (x : xs)) = do
  f <- rewrite x
  args <- foldResults rewrite xs
  ok $ E.App (E.Ann E.Unknown' m) f args


rewriteToExprs :: [AST] -> Result [E.Expr]
rewriteToExprs = foldResults rewrite


analyze :: Text -> [AST] -> Result [E.Expr]
analyze _ ast = do
  rewriteToExprs ast
