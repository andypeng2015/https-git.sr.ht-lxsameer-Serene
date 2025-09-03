{-# LANGUAGE LambdaCase #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Repl where

import Serene.Compiler
import Serene.Compiler.State
import Serene.Expression

import Serene.Pipeline qualified as P
import Serene.Result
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


-- TODO: Print diagnostics.
printError :: (Show a) => Text -> a -> IO ()
printError _ = putTextLn . show @Text


type TextPipeline = CompilerState -> Text -> ResultIO (Text, CompilerState)


main :: TextPipeline -> CompilerState -> IO ()
main pipeline compiler = do
  home <- getEnv "HOME"
  let settings :: Settings IO = mkSettings $ home </> ".serene.history"
  runInputT settings $ loop compiler
  where
    -- TODO: Choose the correct pipeline based on the command line arguments.
    loop :: CompilerState -> InputT IO ()
    loop s = do
      minput <- getInputLine . toString $ inNS s <> "> "
      case minput of
        Nothing -> return ()
        Just ":quit" -> return ()
        Just input -> do
          res <- lift $ runResultIO $ P.run s pipeline (toText input)
          case res of
            Left err -> do
              lift $ printError (toText input) err
              loop s
            Right (output, compilerState) -> do
              lift $ putTextLn output
              loop compilerState


evalMain :: CompilerState -> IO ()
evalMain = main evalPipeline


analysisMain :: CompilerState -> IO ()
analysisMain = main analysisPipeline


debugMain :: CompilerState -> IO ()
debugMain = main debugEvalPipeline
