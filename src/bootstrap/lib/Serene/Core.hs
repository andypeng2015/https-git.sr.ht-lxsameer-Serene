{-# LANGUAGE DataKinds #-}
{-# LANGUAGE TypeFamilies #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2025,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Core where

import Data.Text (intercalate)
import Serene.Errors
import Serene.Evaluation qualified as Eval
import Serene.Expression
import Serene.Expression qualified as E
import Serene.Metadata
import Serene.Result
import Prelude hiding (absurd, intercalate)


-- type BFn = Metadata -> Env -> [Expr] -> Result (Env, Value)

-- coreMetadata :: Metadata
-- coreMetadata = metadataAt "serene.core" 0 0

-- mkBuiltinFn :: Identifier -> BFn -> Value
-- mkBuiltinFn name impl = VBuiltinFn coreMetadata $ BuiltinFn name impl

-- stringType :: (Identifier, Value)
-- stringType = ("String", VType coreMetadata TString)

-- atomType :: (Identifier, Value)
-- atomType = ("Atom", VType coreMetadata TAtom)

-- string :: (Identifier, Value)
-- string = ("string", mkBuiltinFn "string" toStr_)
--   where
--     toStr_ :: BFn
--     toStr_ _ env args = do
--       (env', evaluatedArgs) <- Eval.mapEval env args
--       ok (env', (str . Str . intercalate " ") $ map (strToText . E.print) evaluatedArgs)

--     strToText (Str s) = s
--     str = VString coreMetadata

-- fn :: (Identifier, Value)
-- fn = ("fn", mkBuiltinFn "fn" fn_)
--   where
--     fn_ :: BFn
--     fn_ m env [EList _ elements, body] = ok (env, VFn m env (Fn elements body))
--     fn_ m _ _ = failure m ArityMismatch "'fn' requires exactly 2 arguments."

-- eval :: (Identifier, Value)
-- eval = ("eval", mkBuiltinFn "eval" eval_)
--   where
--     eval_ :: BFn
--     eval_ m _ [] = failure m ArityMismatch "'eval' requires at least 1 arguments."
--     eval_ m env exprs = do
--       (env', evaluatedArgs) <- Eval.mapEval env exprs
--       (env'', values) <- Eval.mapEvalV env' evaluatedArgs
--       let lastValue = viaNonEmpty last values
--       case lastValue of
--         Nothing -> absurd m
--         Just x -> ok (env'', x)

-- quote :: (Identifier, Value)
-- quote = ("quote", mkBuiltinFn "quote" quote_)
--   where
--     quote_ :: BFn
--     quote_ m env [expr] = ok (env, VQuote m expr)
--     quote_ m _ _ = failure m ArityMismatch "'quote' requires exactly 1 arguments."

-- apply :: (Identifier, Value)
-- apply = ("apply", mkBuiltinFn "apply" apply_)
--   where
--     apply_ :: BFn
--     apply_ m _ [] = failure m ArityMismatch "'apply' requires at least 1 arguments."
--     apply_ m env exprs = do
--       Eval.eval env (EList m exprs)

-- TODO: We need to decide on the spec of the `read` function
-- read :: Value
-- read = mkBuiltinFn "read" read_
--   where
--     read_ :: BFn
--     read_ m env (VString _ (Str t)) =
--       -- TODO: Use the current NS
--       case parseText "serene.core" t of
--         Left e -> failure m ArityMismatch "TODO"
--         Right ast -> do
--           exprs <- rewriteToExprs ast
--           case exprs of
--             [] -> ok (env, VNil m)
--             [e] -> ok (env, VQuote m e)
--             _ -> ok (env, VQuote m (EList m exprs))
--     read_ _ env nil@(VNil _) = ok (env, nil)
--     read_ m _ v = failWithTypeMismatch m TString (typeOf v)
