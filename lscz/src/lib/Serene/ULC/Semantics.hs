{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.ULC.Semantics (
  analyzePass,
  printerPass,
  module Serene.ULC.Expression,
) where

import Data.List qualified as L
import Data.Text qualified as T
import Serene.Compiler.State
import Serene.Errors
import Serene.Metadata
import Serene.Pipeline hiding (printerPass)
import Serene.Reader (Syntax)
import Serene.Reader qualified as R
import Serene.Result
import Serene.ULC.Expression
import Prelude hiding (absurd, print)


{-
General Notes:
- The output of the semantic analysis should be a valid Serene code. E.g. Expr should
  have the correct form and no need for validation
-}

defExpr :: Metadata -> [Syntax] -> Result Expr
defExpr _ [R.Atom m' name, stx] = do
  expr <- syntaxToExpr stx
  ok $ EDef m' name expr
defExpr m _ = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"


lambdaExpr :: Metadata -> [Syntax] -> Result Expr
lambdaExpr m [R.Atom _ name, body] = do
  body' <- syntaxToExpr body
  ok $ ELambda m name body'
lambdaExpr m _ = failure m ArityMismatch "'λ' expects exactly two arguments"


syntaxToExpr :: Syntax -> Result Expr
syntaxToExpr (R.Atom m atom) = ok $ EAtom m atom
-- Create the Expr nodes for the special forms. There is absolutely
-- no reason to have special form in Serene. In fact all of these
-- can be modeled with regular functions. But the goal of the bootstrap
-- version is to reach to a working Serene implementation as soon
-- as possible, and having some functions defined in Haskell, help us
-- with that
syntaxToExpr (R.List m (R.Atom _ "def" : xs)) = defExpr m xs
syntaxToExpr (R.List m (R.Atom _ "λ" : xs)) = lambdaExpr m xs
syntaxToExpr (R.List m syntaxes) = do
  elems <- toExprs syntaxes
  toApp m elems
  where
    toApp :: Metadata -> [Expr] -> Result Expr
    toApp meta [] = ok $ ENil meta
    toApp meta (e1 : [e2]) = ok $ EApp meta e1 e2
    toApp meta es = failure meta ArityMismatch $ "got: " <> (show . L.length) es
syntaxToExpr stx = todo (metadata stx) "is not supported in ULC"


toExprs :: [Syntax] -> Result [Expr]
toExprs = mapM syntaxToExpr


analyzePass :: [Syntax] -> Pass [Expr]
analyzePass syntaxes = StateT $ \st -> analyze st
  where
    analyze :: CompilerState -> Result ([Expr], CompilerState)
    analyze compilerState = do
      exprs <- toExprs syntaxes
      ok (exprs, compilerState)


printerPass :: (Printable a) => a -> PassT IO Text
printerPass x = StateT $ \st -> printInput st
  where
    printEntry :: (Printable a) => a -> Text
    printEntry = print
    printInput :: CompilerState -> ResultIO (Text, CompilerState)
    printInput compilerState = ok (printEntry x, compilerState)


evalPass :: [Expr] -> PassT Identity (Env, [Value])
evalPass exprs = StateT $ \st -> evaluate st
  where
    evaluate :: CompilerState -> Result ((Env, [Value]), CompilerState)
    evaluate compilerState = do
      res <- mapEval (root compilerState) exprs
      ok (res, compilerState)
