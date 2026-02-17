{-# LANGUAGE StrictData #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2026,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Serene.Core
import Serene.CoreTT.LLVM qualified as CoreTTLLVM
import Serene.CoreTT.Semantics qualified as CoreTT
import Serene.HighLevel qualified as High
import Serene.Pipeline
import Serene.Reader qualified as Reader
import Serene.ULC.Semantics qualified as ULC


highAnalyzePass :: Pass (a, [Reader.Syntax]) (a, [High.Expr])
highAnalyzePass = Pass analyze
  where
    analyze :: (a, [Reader.Syntax]) -> Result (a, [High.Expr])
    analyze (state_, stxs) = do
      exprs <- runPass High.analyzePass stxs
      ok (state_, exprs)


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


llvmPipelineExprCoreTT :: Pass (CoreTT.Env, [High.Expr]) (CoreTT.Env, Text)
llvmPipelineExprCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, [High.Expr]) -> Result (CoreTT.Env, Text)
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
            |> traceTapPass (ULC.print . snd)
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
            |> High.elaboratePass
            |> makePass (\terms -> (CoreTT.emptyEnv, CoreTT.print terms))
        )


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
