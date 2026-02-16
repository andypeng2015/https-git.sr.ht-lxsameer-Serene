{-# LANGUAGE StrictData #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2026,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Main where

import Options.Applicative
import Serene.Compiler
import Serene.Repl qualified as R


data CommonOpts = CommonOpts
  { verbosity :: Int8,
    pipeline :: Text
  }
  deriving stock (Eq, Ord, Show)


data Command = Repl CommonOpts | Run FilePath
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
          <> showDefault
          <> value "analysis"
          <> help "What pipeline to use (default 'serene)"
      )


replParser :: Parser Command
replParser = Repl <$> commonOptsParser


runParser :: Parser Command
runParser =
  Run
    <$> argument
      str
      ( metavar "FILEPATH"
          <> help "The file to run"
      )


commandParser :: Parser Command
commandParser =
  hsubparser
    ( command "repl" (info replParser (progDesc "Spawn a Serene Repl."))
        <> command "run" (info runParser (progDesc "Run the main file"))
    )


opts :: ParserInfo Command
opts =
  info
    (commandParser <**> helper)
    ( fullDesc
        <> progDesc "Stage0 interpreter/compiler for Serene"
        <> header "Lxsameer's Serene Compiler Stage 0 (lsc0)"
    )


main :: IO ()
main = execParser opts >>= run


run :: Command -> IO ()
run (Repl (CommonOpts {pipeline = p}))
  -- \| p == "analysis" = R.analysisMain
  -- \| p == "ULC.analysis" = R.analysisULCMain
  | p == "ULC.eval" = R.evalULCMain
  | p == "CoreTT.elaborate" = R.elaborateCoreTTMain
  | p == "CoreTT.eval" = R.evalCoreTTMain
  | p == "CoreTT.llvm" = R.llvmCoreTTMain
  | p == "CoreTT.llvm.expr" = R.llvmExprCoreTTMain
  -- \| p == "evaluation" = R.evalMain makeCompilerState
  -- \| p == "debug" = R.debugMain makeCompilerState
  | otherwise = putTextLn "Error: The give pipeline does not exist"
run (Run file) = putTextLn "Not implemented yet"
