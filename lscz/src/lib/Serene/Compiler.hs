{-# LANGUAGE StrictData #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2025,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Control.Monad.State.Strict (mapStateT, withStateT)
import Serene.Core
import Serene.Expression
import Serene.Pipeline
import Serene.Reader
import Serene.Semantics
import Serene.ULC.Semantics qualified as ULC


-- evalPass :: [Expr] -> PassT IO (Env, [Value])
-- evalPass exprs = StateT $ \st -> evaluate st
--   where
--     evaluate :: CompilerState -> ResultIO ((Env, [Value]), CompilerState)
--     evaluate compilerState = do
--       res <- mapEval (root compilerState) exprs
--       ok (res, compilerState)

-- analysisPipeline :: CompilerState -> Text -> ResultIO (Text, CompilerState)
-- analysisPipeline compilerState input =
--   runStateT
--     ( do
--         stxs <- mapStateT transform $ readStringPass input
--         exprs <- mapStateT transform $ analyzePass stxs
--         withStateT id $ printerPass exprs
--     )
--     compilerState

-- analysisPipelineULC :: CompilerState -> Text -> ResultIO (Text, CompilerState)
-- analysisPipelineULC compilerState input =
--   runStateT
--     ( do
--         stxs <- mapStateT transform $ readStringPass input
--         exprs <- mapStateT transform $ ULC.analyzePass stxs
--         withStateT id $ ULC.printerPass exprs
--     )
--     compilerState

evalPipelineULC :: Pass (NamespaceName, Text) Text
evalPipelineULC = Pass pipeline
  where
    pipeline :: (NamespaceName, Text) -> Result Text
    pipeline =
      runPass
        ( readStringPass
            |> makePass snd
            |> ULC.analyzePass
            |> ULC.evalPass
            |> makePass snd
            |> ULC.printerPass
        )

-- runStateT
--   ( do
--       stxs <- mapStateT transform $ readStringPass input
--       exprs <- mapStateT transform $ analyzePass stxs
--       (env, values) <- ULC.evalPass exprs
--       withStateT (\cstate -> cstate {root = env}) $ printerPass values
--   )
--   compilerState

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

-- printError :: (Show a) => Text -> a -> IO ()
-- printError _ = putTextLn . show @Text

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
