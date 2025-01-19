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
import Serene.Expr
import Serene.Reader
import System.Console.Haskeline
import Prelude hiding (print)


settings :: (MonadIO m) => Settings m
settings =
  Settings
    { complete = completeFilename,
      historyFile = Just "~/.serene.history",
      autoAddHistory = True
    }


evalAndPrint :: (Context ctx) => ctx -> [Expr] -> (ctx, Expr)
evalAndPrint env = foldl' evaluate (env, Nil $ metadataAt "placeholder" 0 0)
  where
    evaluate :: (Context ctx) => (ctx, Expr) -> Expr -> (ctx, Expr)
    evaluate acc e =
      let env' = fst acc
       in eval env' e


main :: CompilerState -> IO ()
main compiler = runInputT settings $ loop compiler
  where
    loop :: CompilerState -> InputT IO ()
    loop s = do
      minput <- getInputLine . toString $ inNS s <> "> "
      case minput of
        Nothing -> return ()
        Just "quit" -> return ()
        Just input -> do
          let res = parseText (inNS s) (toText input)
          case res of
            Left x -> do
              lift $ printParserResult (toText input) res
              loop s
            Right exprs -> do
              let (env', result) = evalAndPrint (rootEnv s) exprs
              lift $ putTextLn $ print result
              loop (s {rootEnv = env'})
