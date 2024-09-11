{-# LANGUAGE DerivingStrategies #-}
{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE ViewPatterns #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-2.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Serene.ErrorsTests (
  errorTests,
  genFunc,
)
where

import Data.Functor.Identity
import Data.Int
import Debug.Trace
import Hedgehog
import Hedgehog.Classes
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range
import Serene.Errors qualified as E
import Test.Tasty
import Test.Tasty.HUnit
import Test.Tasty.Hedgehog

import Text.Show qualified

prop :: TestName -> PropertyT IO () -> TestTree
prop a b = testProperty a $ property b

errorTests :: TestTree
errorTests =
  testGroup
    "Serene.Errors Tests"
    [props]

props :: TestTree
props =
  testGroup
    "Properties"
    [ prop_err_type_preserved
    ]

genFunc :: (Num a) => Gen a -> Gen (a -> a)
genFunc genA =
  Gen.choice
    [ (+) <$> genA
    , (*) <$> genA
    ]

genFunc2 :: (Num a) => Gen (a -> a -> a)
genFunc2 =
  Gen.choice
    [ pure (+)
    , pure (*)
    ]

instance (Show a) => Show ((->) a b) where
  show a = "(func)"

genErrType :: Gen E.ErrType
genErrType =
  Gen.choice
    [ pure E.Can'tConnectToDB
    , E.QueryFailed <$> Gen.text (Range.linear 0 100) Gen.alpha
    , E.EmptyStatement <$> Gen.text (Range.linear 0 100) Gen.alpha
    ]

genError :: Gen E.Error
genError = do E.throwE <$> genErrType

prop_err_type_preserved :: TestTree
prop_err_type_preserved = prop "ErrType equality" $ do
  errType <- forAll genErrType
  let error = E.throwE errType
  show (E.err error) === show errType
