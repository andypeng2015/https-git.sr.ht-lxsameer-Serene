{-# LANGUAGE DerivingStrategies #-}
-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-2.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  experimental
-- Portability :  portable

module Serene.Config where

import Data.Text as T
import System.Environment qualified as E
-- I'm aware of FilePath and String problems. But life is too short
-- to care about it while you're the only user :D
import System.FilePath

data Config = Config
  {
    formatter :: !T.Text
  }
  deriving stock (Show)

mkDefaultConfig :: IO Config
mkDefaultConfig = do
  return
    Config
      {
        -- TODO: Empty formatter for now. Fix this.
        formatter = T.pack ""
      }
