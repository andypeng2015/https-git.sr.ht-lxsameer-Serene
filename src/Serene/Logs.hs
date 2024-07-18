{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DerivingStrategies #-}
{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE QuasiQuotes #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE UndecidableInstances #-}
{-# OPTIONS_GHC -Wno-orphans #-}

-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-2.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  experimental
-- Portability :  portable
--
-- This module declares very simple and dumb Logger functionality that
-- that just formats the logs and sends them to stdout.
module Serene.Logs where

import Control.Monad (when)
import Data.String.Interpolate (i)
import Data.Text (Text)
import Data.Text.IO qualified as TIO
import Data.Time.Clock
import Prelude hiding (log)

data LogLevel = DEBUG | INFO | WARN | ERROR deriving stock (Show, Read, Eq, Ord)

class Logger a where
  getLogLevel :: a -> LogLevel
  getLogFormatter :: a -> Text

log :: LogLevel -> (Logger l) => l -> Text -> IO ()
log level logger msg =
  when (getLogLevel logger <= level) $
    do
      now <- getCurrentTime
      TIO.putStrLn [i|[#{show level}][#{now}]: #{msg}|]

debug :: (Logger l) => l -> Text -> IO ()
debug = log DEBUG

info :: (Logger l) => l -> Text -> IO ()
info = log INFO

warn :: (Logger l) => l -> Text -> IO ()
warn = log WARN

err :: (Logger l) => l -> Text -> IO ()
err = log ERROR
