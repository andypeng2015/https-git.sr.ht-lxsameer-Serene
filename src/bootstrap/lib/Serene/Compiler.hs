{-# LANGUAGE StrictData #-}
{-# LANGUAGE TemplateHaskell #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2025,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Serene.Compiler.Core
import Serene.Compiler.State
import Serene.Core
import Serene.Expression
import Serene.Pipeline
import Serene.Reader
import Serene.Semantics


rootEnvironment :: Env
rootEnvironment = mempty


-- mkEnv
--   Nothing
--   []

-- Serene.Core.stringType,
-- Serene.Core.atomType,
-- Serene.Core.string,
-- Serene.Core.fn,
-- Serene.Core.quote,
-- Serene.Core.apply,
-- Serene.Core.eval
-- Serene.Core.read

makeCompilerState :: CompilerState
makeCompilerState =
  CompilerState
    { root = rootEnvironment,
      inNS = "serene.core"
    }


evalPass :: Pass [Expr] (Env, [Value])
evalPass = Pass "Evaluation Pass" runPass
  where
    runPass :: PassFn [Expr] (Env, [Value])
    runPass compilerState exprs = join $ mapEval (root compilerState)


analysisPipeline :: Pass Text Text
analysisPipeline =
  readStringPass
    |> analyzePass
    |> printerPass
