-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Main where

import Serene.Config
import Serene.Core

main :: IO ()
main = do
  c <- mkDefaultConfig
  let env = mkEnvironment c
  putText "Running the migrations..."
