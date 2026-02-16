{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Repl where

import Serene.Compiler

import Serene.Core
import Serene.CoreTT.Expression qualified as CoreTT
import Serene.Pipeline ((|>), (|>>))
import Serene.Pipeline qualified as P
import Serene.Reader qualified as Reader
import Serene.ULC.Expression qualified as ULC
import System.Console.Haskeline
import System.Environment
import System.FilePath
import Prelude hiding (print)


mkSettings :: (MonadIO m) => FilePath -> Settings m
mkSettings home = do
  Settings
    { complete = completeFilename,
      historyFile = Just home,
      autoAddHistory = True
    }


main :: (HasNamespace state) => P.Pass (state, Text) (state, Text) -> state -> IO ()
main pipeline st = do
  home <- getEnv "HOME"
  let settings :: Settings IO = mkSettings $ home </> ".serene.history"
  runInputT settings $ loop st
  where
    loop s = do
      minput <- getInputLine . toString $ getNamespaceName s <> "> "
      case minput of
        Nothing -> return ()
        Just ":quit" -> return ()
        Just input -> do
          let res = runIdentity $ runResultT $ P.runPass pipeline (s, toText input)
          case res of
            Left err -> do
              lift $ printError (toText input) err
              loop s
            Right (s', output) -> do
              lift $ putTextLn output
              loop s'


-- A Dummy ns type for pipelines that don't need a namespace
-- like untyped lambda calculus
-- newtype DummyNS = DummyNS NamespaceName

-- instance HasNamespace DummyNS where
--   getNamespaceName (DummyNS ns) = ns

-- constNSPass :: (HasNamespace a) => a -> P.Pass (b, Text) (a, Text)
-- constNSPass x = P.Pass $ \() y -> ok (x, y)

-- analysisMain :: IO ()
-- analysisMain = main (analysisPipeline)

analysisULCMain :: IO ()
analysisULCMain = main analysisPipelineULC env
  where
    env :: ULC.Env
    env = mempty


-- let ns = DummyNS "serene.ulc"
--  in main (analysisPipelineULC |> constNSPass ns) ns

elaborateCoreTTMain :: IO ()
elaborateCoreTTMain = main elaboratePipelineCoreTT CoreTT.emptyEnv


evalCoreTTMain :: IO ()
evalCoreTTMain = main evalPipelineCoreTT CoreTT.emptyEnv


llvmCoreTTMain :: IO ()
llvmCoreTTMain = main llvmPipelineCoreTT CoreTT.emptyEnv


llvmExprCoreTTMain :: IO ()
llvmExprCoreTTMain = main (Reader.readStringPass |> highAnalyzePass |> llvmPipelineExprCoreTT) CoreTT.emptyEnv


evalULCMain :: IO ()
evalULCMain = main evalPipelineULC env
  where
    env :: ULC.Env
    env = mempty

-- let ns = DummyNS "serene.ulc"
--  in main (evalPipelineULC |> constNSPass ns) ns

-- debugMain :: CompilerState -> IO ()
-- debugMain = main debugEvalPipeline

-- evalMain :: CompilerState -> IO ()
-- evalMain = main evalPipeline
