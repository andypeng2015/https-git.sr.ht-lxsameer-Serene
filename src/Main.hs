{-# LANGUAGE OverloadedStrings #-}

-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-2.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  experimental
-- Portability :  portable
module Main where

import Serene.Config
import Serene.Core
import Serene.Logs qualified as L

main :: IO ()
main = do
  c <- mkDefaultConfig
  let env = mkEnvironment c
  L.info env "Running the migrations..."
