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
import Serene.CoreTT.Semantics qualified as CoreTT
import Serene.Expression
import Serene.Pipeline
import Serene.Reader
import Serene.Semantics qualified as High
import Serene.ULC.Semantics qualified as ULC


-- evalPass :: [Expr] -> PassT IO (Env, [Value])
-- evalPass exprs = StateT $ \st -> evaluate st
--   where
--     evaluate :: CompilerState -> ResultIO ((Env, [Value]), CompilerState)
--     evaluate compilerState = do
--       res <- mapEval (root compilerState) exprs
--       ok (res, compilerState)

-- analysisPipeline :: Pass (NamespaceName, Text) Text
-- analysisPipeline = Pass pipeline
--   where
--     pipeline :: (NamespaceName, Text) -> Result Text
--     pipeline =
--       runPass
--         ( readStringPass
--             |> makePass snd
--             |> analyzePass
--             |> printerPass
--         )

highAnalyzePass :: Pass (a, [Syntax]) (a, [Expr])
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
        ( readStringPass
            |> highAnalyzePass
            |> CoreTT.elaboratePass
        )


analysisPipelineULC :: Pass (ULC.Env, Text) (ULC.Env, Text)
analysisPipelineULC = Pass pipeline
  where
    pipeline :: (ULC.Env, Text) -> Result (ULC.Env, Text)
    pipeline =
      runPass
        ( readStringPass
            |> ULC.analyzePass
            |> makePass (second ULC.print) -- ULC.printerPass
        )


evalPipelineCoreTT :: Pass (CoreTT.Env, Text) (CoreTT.Env, Text)
evalPipelineCoreTT = Pass pipeline
  where
    pipeline :: (CoreTT.Env, Text) -> Result (CoreTT.Env, Text)
    pipeline =
      runPass
        ( readStringPass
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
        ( readStringPass
            |> ULC.analyzePass
            |> ULC.evalPass
            |> makePass (second ULC.print) -- Pass (\(env, es) -> ok (env, ULC.print es))
        )


-- -- evalPipeline :: CompilerState -> Text -> ResultIO (Text, CompilerState)
-- -- evalPipeline compilerState input =
-- --   runStateT
-- --     ( do
-- --         stxs <- mapStateT transform $ readStringPass input
-- --         exprs <- mapStateT transform $ analyzePass stxs
-- --         (env, values) <- evalPass exprs
-- --         withStateT (\cstate -> cstate {root = env}) $ printerPass values
-- --     )
-- --     compilerState

-- -- debugEvalPipeline :: CompilerState -> Text -> ResultIO (Text, CompilerState)
-- -- debugEvalPipeline compilerState input =
-- --   runStateT
-- --     ( do
-- --         stxs <- mapStateT transform $ readStringPass input
-- --         exprs <- mapStateT transform $ analyzePass stxs
-- --         (env, values) <- evalPass exprs
-- --         withStateT (\cstate -> cstate {root = env}) $
-- --           case viaNonEmpty last values of
-- --             Just v -> debugPrinterPass v
-- --             Nothing -> pure ""
-- --     )
-- --     compilerState

printError :: (Show a) => Text -> a -> IO ()
printError _ = putTextLn . show @Text

-- -- Load the given file and runs the main function in it.
-- runMain :: FilePath -> CompilerState -> IO ()
-- runMain file state_ = do
--   content <- readFileBS file
--   code <- wrapper content
--   result <- runResultIO $ run state_ analysisPipeline code
--   case result of
--     Left err -> printError (decodeUtf8 content) err
--     Right (output, _) -> putTextLn output
--   where
--     wrapper :: ByteString -> IO Text
--     wrapper cnt = do
--       args <- getArgs
--       let ts = map toText args
--       return $ decodeUtf8 cnt <> "(main " <> unwords ts <> ")"
