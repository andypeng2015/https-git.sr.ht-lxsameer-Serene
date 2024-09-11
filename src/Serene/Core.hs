{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Core where

import Data.Text
import Serene.Config (Config)

data Env = Env
  { config :: !Config
  }

class Environment r where
  getConfig :: r -> Config

instance Environment Env where
  getConfig = config

mkEnvironment :: Config -> Env
mkEnvironment c =
  Env
    { config = c
    }
