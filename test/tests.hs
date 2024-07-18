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

import Serene.ErrorsTests
import Test.Tasty

main = defaultMain tests

tests :: TestTree
tests =
  testGroup
    "Tests"
    [ errorTests,
    ]
