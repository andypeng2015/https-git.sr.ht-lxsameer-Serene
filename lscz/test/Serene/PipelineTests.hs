{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Serene.PipelineTests where

import Serene.Core
import Serene.Pipeline
import Test.Tasty
import Test.Tasty.HUnit


passA :: Pass Int Text
passA = makePass show


passB :: Pass Text Text
passB = makePass (<> "!!")


passC :: PassT Text IO Text
passC = Pass $ \a -> return a


pipelineTests :: TestTree
pipelineTests =
  testGroup
    "PassT"
    [ testCase "runPass" $
        let a = runResult $ runPass passA 4
         in case a of
              Right x -> x @=? "4"
              _otherwise -> assertFailure "Should not happen",
      testCase "Pass composition with the same inner monad" $
        let comp = passA |> passB
         in case runResult $ runPass comp 4 of
              Right x -> x @=? "4!!"
              _otherwise -> assertFailure "Should not happen",
      testCase "Pass composition with different inner monads" $
        let comp = passA |> passB |>> passC
         in do
              v <- runResultIO $ runPass comp 4
              case v of
                Right x -> x @=? "4!!"
                _otherwise -> assertFailure "Should not happen"
    ]
