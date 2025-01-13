-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  alpha
-- Portability :  portable
module Serene.Config where

newtype Config = Config
  { formatter :: !Text
  }
  deriving stock (Show)

mkDefaultConfig :: IO Config
mkDefaultConfig = do
  return
    Config
      { -- TODO: Empty formatter for now. Fix this.
        formatter = ""
      }
