{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Serene.ExpressionTests where

import Serene.HighLevel.Expression
import Serene.Metadata
import Serene.Result
import Test.Tasty
import Test.Tasty.HUnit


testMetadata :: Metadata
testMetadata = metadataAt "test" 0 0


expressionTests :: TestTree
expressionTests =
  testGroup
    "Expressions"
    []
