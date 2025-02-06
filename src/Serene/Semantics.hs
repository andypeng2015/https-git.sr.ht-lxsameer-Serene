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


-- createDefExpr :: Metadata -> Expr -> [Exprs] -> Expr
-- createDefExpr m (Symbol m' "def") [] = undefined
-- createDefExpr m (Symbol m' "def") exprs
--   | length exprs == 1 = undefined
--   | length exprs == 2 =
rewrite :: AST -> Result E.Expr
rewrite (Symbol m Nothing name) = ok $ E.Symbol m name
rewrite (Symbol m (Just _) name) = ok $ E.Symbol m name
rewrite (Number m _) = undefined
rewrite (Keyword m _) = undefined
rewrite (String m s) = ok $ E.Str m s
rewrite (Quote _ _) = undefined
rewrite (QuasiQuote _ _) = undefined
rewrite (List m []) = ok $ E.Nil m
-- rewrite (List m (sym@(Symbol _ Nothing "def") : xs)) = createDefExpr m sym xs
-- rewrite (List m (sym@(Symbol _ Nothing "assume") : xs)) = createAssumeExpr m sym xs
-- rewrite (List m (sym@(Symbol _ Nothing "let") : xs)) = undefined
-- rewrite (List m (sym@(Symbol _ Nothing "fn") : xs)) = createFnExpr m sym xs

rewrite (List m ((Symbol _ Nothing "define") : xs)) = do
  args <- foldResults rewrite xs
  ok $ E.Builtin m (E.Fn' [E.Symbol', E.U' 0] E.Symbol') B.define args
rewrite (List m (x : xs)) = do
  f <- rewrite x
  args <- foldResults rewrite xs
  ok $ E.App m f args


rewriteToExprs :: [AST] -> Result [E.Expr]
rewriteToExprs = foldResults rewrite


analyze :: Text -> [AST] -> Result [E.Expr]
analyze _ ast = do
  rewriteToExprs ast
