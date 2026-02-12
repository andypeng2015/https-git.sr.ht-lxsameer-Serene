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
import Serene.Pipeline ((|>), (|>>))
import Serene.Pipeline qualified as P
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


main :: (HasNamespace state) => P.Pass (NamespaceName, Text) (Text, a) -> state -> IO ()
main pipeline st = do
  home <- getEnv "HOME"
  let settings :: Settings IO = mkSettings $ home </> ".serene.history"
  runInputT settings $ loop st
  where
    -- TODO: Choose the correct pipeline based on the command line arguments.
    loop :: state -> InputT IO ()
    loop s = do
      minput <- getInputLine . toString $ getNamespaceName st <> "> "
      case minput of
        Nothing -> return ()
        Just ":quit" -> return ()
        Just input -> do
          let res = runIdentity $ runResultT $ P.runPass pipeline (getNamespaceName st, toText input)
          case res of
            Left err -> do
              lift $ printError (toText input) err
              loop s
            Right (output, s') -> do
              lift $ putTextLn output
              loop s'


-- A Dummy ns type for pipelines that don't need a namespace
-- like untyped lambda calculus
newtype DummyNS = DummyNS NamespaceName


instance HasNamespace DummyNS where
  getNamespaceName (DummyNS ns) = ns


constNSPass :: (HasNamespace a) => a -> P.Pass Text (Text, a)
constNSPass x = P.Pass $ \y -> ok (y, x)


-- analysisMain :: IO ()
-- analysisMain = main (analysisPipeline)

analysisULCMain :: IO ()
analysisULCMain =
  let ns = DummyNS "seren.ulc"
   in main (analysisPipelineULC |> constNSPass ns) ns


evalULCMain :: IO ()
evalULCMain =
  let ns = DummyNS "seren.ulc"
   in main (evalPipelineULC |> constNSPass ns) ns

-- debugMain :: CompilerState -> IO ()
-- debugMain = main debugEvalPipeline

-- evalMain :: CompilerState -> IO ()
-- evalMain = main evalPipeline
