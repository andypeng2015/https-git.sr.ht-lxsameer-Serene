{-# LANGUAGE DataKinds #-}
{-# LANGUAGE TypeFamilies #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Core where

import Data.Text (intercalate)
import Serene.Errors
import Serene.Evaluation
import Serene.Expression
import Serene.Expression qualified as E
import Serene.Metadata
import Serene.Reader (parseText)
import Serene.Semantics (rewriteToExprs)
import Prelude hiding (intercalate, read)


type BFn = Metadata -> Env -> [Expr] -> Result (Env, Value)


coreMetadata :: Metadata
coreMetadata = metadataAt "serene.core" 0 0


mkBuiltinFn :: Identifier -> BFn -> Value
mkBuiltinFn name impl = VBuiltinFn coreMetadata $ BuiltinFn name impl


string :: (Identifier, Value)
string = ("string", mkBuiltinFn "string" toStr_)
  where
    toStr_ :: BFn
    toStr_ _ env args = do
      (env', evaluatedArgs) <- mapEval env args
      ok (env', (str . Str . intercalate " ") $ map (strToText . E.print) evaluatedArgs)

    strToText (Str s) = s
    str = VString coreMetadata


fn :: (Identifier, Value)
fn = ("fn", mkBuiltinFn "fn" fn_)
  where
    fn_ :: BFn
    fn_ m env [EList _ elements, body] = ok (env, VFn m env (Fn elements body))
    fn_ m _ _ = failure m Can'tParse "'fn' requires exactly 2 arguments."

-- TODO: We need to decide on the spec of the `read` function
-- read :: Value
-- read = mkBuiltinFn "read" read_
--   where
--     read_ :: BFn
--     read_ m env (VString _ (Str t)) =
--       -- TODO: Use the current NS
--       case parseText "serene.core" t of
--         Left e -> failure m Can'tParse "TODO"
--         Right ast -> do
--           exprs <- rewriteToExprs ast
--           case exprs of
--             [] -> ok (env, VNil m)
--             [e] -> ok (env, VQuote m e)
--             _ -> ok (env, VQuote m (EList m exprs))
--     read_ _ env nil@(VNil _) = ok (env, nil)
--     read_ m _ v = failWithTypeMismatch m TString (typeOf v)
