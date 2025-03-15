-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Repl where

import Data.List
import Serene.Compiler
import Serene.Errors
import Serene.Expression
import Serene.Metadata
import Serene.Reader
import Serene.Semantics
import System.Console.Haskeline
import Prelude hiding (print)


settings :: (MonadIO m) => Settings m
settings =
  Settings
    { complete = completeFilename,
      historyFile = Just "~/.serene.history",
      autoAddHistory = True
    }


evalAndPrint :: Env -> [Expr] -> Result (Env, Expr)
evalAndPrint env =
  foldl' evaluate init
  where
    init = ok (env, NoDef $ Ann Unknown' $ metadataAt "placeholder" 0 0)
    evaluate :: Result (Env, Expr) -> Expr -> Result (Env, Expr)
    evaluate acc x = do
      (env', _) <- acc
      eval env' x


handleResult :: Env -> Result (Env, Text) -> (Env, Text)
handleResult env result =
  case getResult result of
    Right (env', txt) -> (env', txt)
    Left err -> (env, show err)


main :: CompilerState -> IO ()
main compiler = runInputT settings $ loop compiler
  where
    handle env ast = handleResult env $ analyzeAndPrint env ast
    analyzeAndPrint :: Env -> [AST] -> Result (Env, Text)
    analyzeAndPrint env ast = do
      exprs <- analyze "user.core" ast
      (env', result) <- evalAndPrint env exprs
      ok (env', print result)

    loop :: CompilerState -> InputT IO ()
    loop s = do
      minput <- getInputLine . toString $ inNS s <> "> "
      case minput of
        Nothing -> return ()
        Just "quit" -> return ()
        Just input -> do
          case parseText (inNS s) (toText input) of
            Left err -> do
              lift $ printParserErrors (toText input) err
              loop s
            Right ast -> do
              let (env', out) = handle (rootEnv s) ast
              lift $ putTextLn out
              loop (s {rootEnv = env'})
