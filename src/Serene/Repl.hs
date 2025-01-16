-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Repl where

import Serene.Compiler
import Serene.Reader
import System.Console.Haskeline


settings :: (MonadIO m) => Settings m
settings =
  Settings
    { complete = completeFilename,
      historyFile = Just "~/.serene.history",
      autoAddHistory = True
    }


main :: IO ()
main = runInputT settings loop
  where
    loop :: InputT IO ()
    loop = do
      let s = makeCompilerState
      minput <- getInputLine . toString $ inNS s <> "> "
      case minput of
        Nothing -> return ()
        Just "quit" -> return ()
        Just input -> do
          lift $ printParserResult (toText input) $ parseText (inNS s) (toText input)
          loop
