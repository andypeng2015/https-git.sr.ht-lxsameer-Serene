{-# LANGUAGE DerivingStrategies #-}
-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-2.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  experimental
-- Portability :  portable

module Serene.Core where

import Data.Text
import Serene.Config (Config)
import Serene.DB.SQLite (DBPool, mkPool)
import Serene.Logs qualified as L

data Env = Env
  { config :: !Config,
    logLevel :: !L.LogLevel,
    logFormatter :: !Text,
    dbPool :: !DBPool
  }

class Environment r where
  getConfig :: r -> Config

class Pool r where
  getPool :: r -> DBPool

instance Environment Env where
  getConfig = config

instance L.Logger Env where
  getLogLevel = logLevel
  getLogFormatter = logFormatter

mkEnvironment :: Config -> Env
mkEnvironment c =
  Env
    { config = c,
      logLevel = L.DEBUG,
      logFormatter = pack "",
      dbPool = mkPool c
    }
