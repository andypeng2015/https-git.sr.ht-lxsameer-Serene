{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Repl where

import Data.List
import Serene.Compiler
import Serene.Compiler.State
import Serene.Errors
import Serene.Evaluation
import Serene.Expression
import Serene.Metadata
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


evalAndPrint :: Env -> [Expr] -> Result (Env, Value)
evalAndPrint env =
  foldl' evaluate init_
  where
    init_ = ok (env, VNil $ metadataAt "placeholder" 0 0)
    evaluate :: Result (Env, Value) -> Expr -> Result (Env, Value)
    evaluate acc x = do
      (env', _) <- acc
      eval env' x


handleResult :: Env -> Result (Env, Text) -> (Env, Text)
handleResult env result =
  case runResult result of
    Right (env', txt) -> (env', txt)
    Left err -> (env, show err)


-- TODO: Print diagnostics.
printError :: (Show a) => Text -> a -> IO ()
printError _ err = (putTextLn . show @Text) err


main :: CompilerState -> IO ()
main compiler = do
  home <- getEnv "HOME"
  let settings :: Settings IO = mkSettings $ home </> ".serene.history"
  runInputT settings $ loop compiler
  where
    -- TODO: Choose the correct pipeline based on the command line arguments.
    pipeline = P.run compiler debugPipeline

    loop :: CompilerState -> InputT IO ()
    loop s = do
      minput <- getInputLine . toString $ inNS s <> "> "
      case minput of
        Nothing -> return ()
        Just ":quit" -> return ()
        Just input -> do
          case runResult $ pipeline (toText input) of
            Left err -> do
              lift $ printError (toText input) err
              loop s
            Right (compilerState, output) -> do
              lift $ putTextLn output
              loop compilerState
