-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Builtins where

import Data.Map qualified as M
import Serene.Errors
import Serene.Expression qualified as E


type BuiltinFunction = E.Env -> [E.Expr] -> Result (E.Env, E.Expr)


define :: E.BuiltinFn
define = E.BuiltinFn "define" define_
  where
    define_ :: BuiltinFunction
    -- TODO: Type check
    define_ env [x, _, expr] = case x of
      sym@(E.Symbol _ name) -> ok (E.define env name expr, sym)
      _otherwise -> do
        tname <- E.typeOf env x
        failure WrongNumberOfArguments $ "Expected 3, got " <> E.typeName tname
    define_ _ xs = failure WrongNumberOfArguments $ "Expected 3, got " <> show (length xs)

-- fn :: E.Env -> [E.Expr] -> Result (E.Env, E.Expr)
