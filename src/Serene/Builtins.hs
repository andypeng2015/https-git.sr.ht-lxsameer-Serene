-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Builtins where

import Serene.Errors
import Serene.Expression qualified as E
import Serene.Metadata
import Prelude hiding (absurd)


type BuiltinFunction = E.Env -> [E.Expr] -> Result (E.Env, E.Expr)


definition :: E.BuiltinFn
definition = E.BuiltinFn "definition" define_
  where
    defineWithType :: E.Env -> Text -> E.Expr -> E.Expr -> Result (E.Env, E.Expr)
    defineWithType env name sym expr = do
      ty <- E.typeCheck env expr
      ok (E.define env name (E.refineExprType ty expr), sym)
    define_ :: BuiltinFunction
    define_ env [sym@(E.Symbol _ name), expr] = do
      case E.lookup env name of
        Just e -> case E.getAnnotation e of
          E.Ann E.Unknown' _ -> do
            defineWithType env name sym expr
          E.Ann t _ -> do
            ty <- E.typeCheck env expr
            if t == ty
              then ok (E.define env name expr, sym)
              else E.failWithTypeMismatch (E.getMetadata expr) t ty
        Nothing -> defineWithType env name sym expr
    define_ _ (x : xs) =
      failure (E.getMetadata x) WrongNumberOfArguments $
        "Expected 2, got " <> (show . (+) 1 . length) xs
    define_ _ [] = absurd absurdMetadata

-- fn :: E.Env -> [E.Expr] -> Result (E.Env, E.Expr)
