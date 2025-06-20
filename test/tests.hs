{-# LANGUAGE OverloadedStrings #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Main where

import Serene.ErrorsTests
import Test.Tasty


main = defaultMain tests


tests :: TestTree
tests =
  testGroup
    "Tests"
    [errorTests]
