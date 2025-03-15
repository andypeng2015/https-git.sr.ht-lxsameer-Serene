-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Builtins where

import Serene.Errors
import Serene.Expression
import Serene.Metadata
import Prelude hiding (absurd)


assumption :: BuiltinFn
assumption = BuiltinFn "assumption" assumption_
  where
    assumption_ :: BuiltinFunction
    assumption_ _ env [sym@(Symbol _ name), tyExpr] = do
      (env', ty) <- eval env tyExpr
      case ty of
        Type (Ann _ m) t -> ok (define env' name (NoDef (Ann t m)), sym)
        e -> do
          ty' <- typeOf env e
          failWithTypeMismatch (getMetadata e) (U' $ Level 0) ty'
    assumption_ _ env (x : []) = do
      ty <- typeOf env x
      failWithTypeMismatch (getMetadata x) Symbol' ty
    assumption_ meta _ xs = failure meta WrongNumberOfArguments $ "Expected 2, got " <> (show . length) xs


definition :: BuiltinFn
definition = BuiltinFn "definition" define_
  where
    defineWithType :: Env -> Text -> Expr -> Expr -> Result (Env, Expr)
    defineWithType env name sym expr = do
      ty <- typeCheck env expr
      ok (define env name (refineExprType ty expr), sym)
    define_ :: BuiltinFunction
    define_ _ env [sym@(Symbol _ name), expr] = do
      case lookup env name of
        Just e -> case getAnnotation e of
          Ann Unknown' _ -> do
            defineWithType env name sym expr
          Ann t _ -> do
            ty <- typeCheck env expr
            if t == ty
              then ok (define env name expr, sym)
              else failWithTypeMismatch (getMetadata expr) t ty
        Nothing -> defineWithType env name sym expr
    define_ _ _ (x : xs) =
      failure (getMetadata x) WrongNumberOfArguments $
        "Expected 2, got " <> (show . (+) 1 . length) xs
    define_ m _ [] = absurd m

-- arrow :: BuiltinFn
-- arrow = BuiltinFn "->" define_
--   where
--     arrow_ :: BuiltinFunction
--     arrow_ m env [] =
--       failure m WrongNumberOfArguments $
--         "Expected >0, got " <> (show . (+) 1 . length) xs
--     arrow_ meta env xs = do
--       args <- mapEval env xs
--       tys <- map (typeOf env) args
--       if all (== U' 0)
--       case args of
--         [x] -> Type (Ann (Fn' [] x)  meta)
--         _gt_one ->
--         Just e -> case getAnnotation e of
--           Ann Unknown' _ -> do
--             defineWithType env name sym expr
--           Ann t _ -> do
--             ty <- typeCheck env expr
--             if t == ty
--               then ok (define env name expr, sym)
--               else failWithTypeMismatch (getMetadata expr) t ty
--         Nothing -> defineWithType env name sym expr
--     define_ _ _ (x : xs) =
--       failure (getMetadata x) WrongNumberOfArguments $
--         "Expected 2, got " <> (show . (+) 1 . length) xs
--     define_ m _ [] = absurd m

-- fn :: BuiltinFn
-- fn = BuiltinFn "definition" define_
--   where
--     defineWithType :: Env -> Text -> Expr -> Expr -> Result (Env, Expr)
--     defineWithType env name sym expr = do
--       ty <- typeCheck env expr
--       ok (define env name (refineExprType ty expr), sym)
--     define_ :: BuiltinFunction
--     define_ _ env [sym@(Symbol _ name), expr] = do
--       case lookup env name of
--         Just e -> case getAnnotation e of
--           Ann Unknown' _ -> do
--             defineWithType env name sym expr
--           Ann t _ -> do
--             ty <- typeCheck env expr
--             if t == ty
--               then ok (define env name expr, sym)
--               else failWithTypeMismatch (getMetadata expr) t ty
--         Nothing -> defineWithType env name sym expr
--     define_ _ _ (x : xs) =
--       failure (getMetadata x) WrongNumberOfArguments $
--         "Expected 2, got " <> (show . (+) 1 . length) xs
--     define_ m _ [] = absurd m
