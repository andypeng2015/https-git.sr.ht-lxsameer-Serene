{-# LANGUAGE StrictData #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2026,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Control.Monad.State.Strict (mapStateT, withStateT)
import Data.Bifunctor
import Serene.Core
import Serene.CoreTT.LLVM qualified as CoreTTLLVM
import Serene.CoreTT.Semantics qualified as CoreTT
import Serene.Expression
import Serene.Pipeline
import Serene.Reader qualified as Reader
import Serene.Semantics qualified as High
import Serene.ULC.Semantics qualified as ULC


highAnalyzePass :: Pass (a, [Reader.Syntax]) (a, [Expr])
highAnalyzePass = Pass analyze
  where
    analyze (state, stxs) = do
      exprs <- runPass High.analyzePass stxs
      ok (state, exprs)


preparePipelineCoreTT :: Pass (CoreTT.Env, Text) (CoreTT.Env, [CoreTT.ElaboratedProgram])
preparePipelineCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, Text) -> Result (CoreTT.Env, [CoreTT.ElaboratedProgram])
    pipeline =
      runPass
        ( Reader.readStringPass
            |> highAnalyzePass
            |> CoreTT.elaboratePass
        )


llvmPipelineExprCoreTT :: Pass (CoreTT.Env, [Expr]) (CoreTT.Env, Text)
llvmPipelineExprCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, [Expr]) -> Result (CoreTT.Env, Text)
    pipeline =
      runPass
        ( CoreTT.elaboratePass
            |> CoreTTLLVM.codegenPass
        )


llvmPipelineCoreTT :: Pass (CoreTT.Env, Text) (CoreTT.Env, Text)
llvmPipelineCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, Text) -> Result (CoreTT.Env, Text)
    pipeline =
      runPass
        ( Reader.readStringPass
            |> highAnalyzePass
            |> llvmPipelineExprCoreTT
        )


analysisPipelineULC :: Pass (ULC.Env, Text) (ULC.Env, Text)
analysisPipelineULC = Pass pipeline
  where
    pipeline :: (ULC.Env, Text) -> Result (ULC.Env, Text)
    pipeline =
      runPass
        ( Reader.readStringPass
            |> ULC.analyzePass
            |> makePass (second ULC.print) -- ULC.printerPass
        )


elaboratePipelineCoreTT :: Pass (CoreTT.Env, Text) (CoreTT.Env, Text)
elaboratePipelineCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, Text) -> Result (CoreTT.Env, Text)
    pipeline =
      runPass
        ( Reader.readStringPass
            |> makePass snd
            |> High.analyzePass
            |> elaboratePass
            |> makePass (\terms -> (CoreTT.emptyEnv, CoreTT.print terms))
        )


elaboratePass :: Pass [Expr] [CoreTT.Term]
elaboratePass = Pass elaborate
  where
    elaborate :: [Expr] -> Result [CoreTT.Term]
    elaborate = mapM elaborateExpr


elaborateExpr :: Expr -> Result CoreTT.Term
elaborateExpr expr = case expr of
  EAtom m (Atom "U") -> ok $ CoreTT.Universe m 0
  EAtom m (Atom idxTxt) -> CoreTT.Var m <$> parseIndex m idxTxt
  ELiteral m (LNum (NI n)) -> CoreTT.Var m <$> parseNaturalIndex m n
  EApp m (EAtom _ (Atom ":")) [tm, ty] -> CoreTT.Ann m <$> elaborateExpr tm <*> elaborateExpr ty
  EApp m (EAtom _ (Atom "l")) [body] -> CoreTT.Lam m <$> elaborateExpr body
  EApp m (EAtom _ (Atom "pi")) [a, b] -> CoreTT.Pi m <$> elaborateExpr a <*> elaborateExpr b
  EApp m (EAtom _ (Atom "sigma")) [a, b] -> CoreTT.Sigma m <$> elaborateExpr a <*> elaborateExpr b
  EApp m (EAtom _ (Atom "pair")) [x, y] -> CoreTT.Pair m <$> elaborateExpr x <*> elaborateExpr y
  EApp m (EAtom _ (Atom "fst")) [p] -> CoreTT.Fst m <$> elaborateExpr p
  EApp m (EAtom _ (Atom "snd")) [p] -> CoreTT.Snd m <$> elaborateExpr p
  EApp m (EAtom _ (Atom "U")) [level] -> CoreTT.Universe m <$> elaborateUniverseLevel level
  EApp m f [x] -> CoreTT.App m <$> elaborateExpr f <*> elaborateExpr x
  EApp m _ xs ->
    failure m ArityMismatch $ "CoreTT application expects exactly 1 argument, got: " <> show (length xs)
  _ ->
    failure (metadata expr) NotImplemented "Unsupported high-level Serene form for CoreTT elaboration"


parseIndex :: Metadata -> Text -> Result Int
parseIndex m t =
  maybe
    (failure m TypeMismatch $ "Expected a de Bruijn index integer, got: " <> t)
    ok
    (readMaybe $ toString t)


parseNaturalIndex :: Metadata -> Integer -> Result Int
parseNaturalIndex m n
  | n < 0 = failure m TypeMismatch $ "Expected a non-negative integer index, got: " <> show n
  | n > toInteger (maxBound @Int) = failure m TypeMismatch $ "Index is too large: " <> show n
  | otherwise = ok (fromInteger n)


elaborateUniverseLevel :: Expr -> Result Int
elaborateUniverseLevel expr = case expr of
  EAtom m (Atom lvlTxt) -> parseIndex m lvlTxt
  ELiteral m (LNum (NI n)) -> parseNaturalIndex m n
  _ -> failure (metadata expr) TypeMismatch "Universe level should be an integer"


evalPipelineCoreTT :: Pass (CoreTT.Env, Text) (CoreTT.Env, Text)
evalPipelineCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, Text) -> Result (CoreTT.Env, Text)
    pipeline =
      runPass
        ( Reader.readStringPass
            |> CoreTT.analyzePass
            |> CoreTT.evalPass
            |> makePass (second CoreTT.print)
        )
evalPipelineULC :: Pass (ULC.Env, Text) (ULC.Env, Text)
evalPipelineULC = Pass pipeline
  where
    pipeline :: (ULC.Env, Text) -> Result (ULC.Env, Text)
    pipeline =
      runPass
        ( Reader.readStringPass
            |> ULC.analyzePass
            |> ULC.evalPass
            |> makePass (second ULC.print) -- Pass (\(env, es) -> ok (env, ULC.print es))
        )


printError :: (Show a) => Text -> a -> IO ()
printError _ = putTextLn . show @Text
