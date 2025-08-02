{-# LANGUAGE StrictData #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2025,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Main where

import Options.Applicative
import Serene.Compiler
import Serene.Repl qualified as R (main)


data CommonOpts = CommonOpts
  { verbosity :: Int8,
    pipeline :: Text
  }
  deriving stock (Eq, Ord, Show)


data Command = Repl CommonOpts | Build
  deriving stock (Eq, Ord, Show)


commonOptsParser :: Parser CommonOpts
commonOptsParser =
  CommonOpts
    <$> option
      auto
      ( long "verbosity"
          <> short 'v'
          <> metavar "LEVEL"
          <> value 10
          <> help "Set the verbosity level to LEVEL (default 10)"
      )
    <*> strOption
      ( long "pipeline"
          <> metavar "PIPELINE"
          <> value "serene"
          <> help "What pipeline to use (default 'serene)"
      )


replParser :: Parser Command
replParser = Repl <$> commonOptsParser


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
run (Repl copts) = R.main makeCompilerState
run Build = do putTextLn "Build"
