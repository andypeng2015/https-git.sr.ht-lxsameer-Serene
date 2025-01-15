-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Main where

import Options.Applicative
import Serene.Config
import Serene.Core

data Command = Repl | Build
  deriving stock (Eq, Ord, Show)

replParser :: Parser Command
replParser = pure Repl

buildParser :: Parser Command
buildParser = pure Build

commandParser :: Parser Command
commandParser =
  subparser
    ( command "repl" (info replParser (progDesc "Spawn a Serene Repl."))
        <> command "bulid" (info buildParser (progDesc "Nothing for now."))
    )

opts :: ParserInfo Command
opts = info (commandParser <**> helper) idm

main :: IO ()
main = execParser opts >>= run

run :: Command -> IO ()
run Repl = do
  c <- mkDefaultConfig
  let env = mkEnvironment c
  putTextLn "Repl"
run Build = do putTextLn "Build"
