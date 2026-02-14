{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Main where

import Serene.CoreTTTests
import Serene.ExpressionTests
import Serene.PipelineTests
import Serene.ResultTests
import Test.Tasty


main = defaultMain tests


tests :: TestTree
tests =
  testGroup
    "Tests"
    [ resultTests,
      pipelineTests,
      expressionTests,
      coreTTTests
    ]
