{-# LANGUAGE DerivingStrategies #-}
{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE ViewPatterns #-}
-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-2.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  experimental
-- Portability :  portable
module Serene.ErrorsTests
  ( errorTests,
    genFunc,
  )
where

import Data.Functor.Identity
import Data.Int
import Debug.Trace
import Serene.Errors qualified as E
import Hedgehog
import Hedgehog.Classes
import Hedgehog.Gen qualified as Gen
import Hedgehog.Range qualified as Range
import Test.Tasty
import Test.Tasty.HUnit
import Test.Tasty.Hedgehog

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
    [ prop_err_type_preserved,
      prop_expect_functor,
      prop_expect_applicative,
      prop_expect_monad
    ]

genFunc :: (Num a) => Gen a -> Gen (a -> a)
genFunc genA =
  Gen.choice
    [ (+) <$> genA,
      (*) <$> genA
    ]

genFunc2 :: (Num a) => Gen (a -> a -> a)
genFunc2 =
  Gen.choice
    [ pure (+),
      pure (*)
    ]

instance (Show a) => Show ((->) a b) where
  show a = "(func)"

genErrType :: Gen E.ErrType
genErrType =
  Gen.choice
    [ pure E.Can'tConnectToDB,
      E.QueryFailed <$> Gen.text (Range.linear 0 100) Gen.alpha,
      E.EmptyStatement <$> Gen.text (Range.linear 0 100) Gen.alpha
    ]

genError :: Gen E.Error
genError = do E.throwE <$> genErrType

prop_err_type_preserved :: TestTree
prop_err_type_preserved = prop "ErrType equality" $ do
  errType <- forAll genErrType
  let error = E.throwE errType
  show (E.err error) === show errType

genExpect :: Gen a -> Gen (E.ExpectT Identity a)
genExpect genA =
  Gen.choice
    [ E.Success . pure <$> genA,
      E.Failure <$> genError
    ]

prop_expect_functor :: TestTree
prop_expect_functor =
  testGroup
    "Functor laws"
    [ prop "Identity" $ do
        a <- forAll $ genExpect (Gen.int (Range.linear 0 100))
        fmap id a === a,
      prop "Composition" $ do
        a <- forAll $ genExpect (Gen.int (Range.linear 0 100))
        let f = (+ 2)
        let g = (* 2)
        (fmap f . fmap g) a === fmap (f . g) a,
      prop "Const" $ do
        a <- forAll $ genExpect (Gen.int (Range.linear 0 100))
        fmap (const a) a === (a <$ a)
    ]

prop_expect_applicative :: TestTree
prop_expect_applicative =
  testGroup
    "Applicative laws"
    [ prop "Identity" $ do
        a <- forAll $ genExpect (Gen.int (Range.linear 0 100))
        (pure id <*> a) === a,
      prop "Composition" $
        do
          f <- forAll $ genExpect (genFunc (Gen.int (Range.linear 1 100)))
          g <- forAll $ genExpect (genFunc (Gen.int (Range.linear 1 100)))
          h <- forAll $ genExpect (Gen.int (Range.linear 1 100))
          (pure (.) <*> f <*> g <*> h) === (f <*> (g <*> h)),
      prop "Homomorphism" $ do
        f <- forAll $ genFunc (Gen.int (Range.linear 1 100))
        x <- forAll $ Gen.int (Range.linear 1 100)
        let f' = pure f :: E.ExpectT Identity (Int -> Int)
            x' = pure x :: E.ExpectT Identity Int
        (f' <*> x') === pure (f x),
      prop "Interchange" $ do
        f <- forAll $ genExpect (genFunc (Gen.int (Range.linear 1 100)))
        x <- forAll $ Gen.int (Range.linear 1 100)
        (f <*> pure x) === (pure ($ x) <*> f),
      prop "liftA2 1" $ do
        f <- forAll $ genExpect (genFunc (Gen.int (Range.linear 1 100)))
        x <- forAll $ genExpect (Gen.int (Range.linear 1 100))
        (liftA2 id f x) === (f <*> x),
      prop "liftA2 2" $ do
        a <- forAll $ Gen.int (Range.linear 1 100)
        f <- forAll genFunc2
        g <- forAll $ genExpect (Gen.int (Range.linear 1 100))
        x <- forAll $ genExpect (Gen.int (Range.linear 1 100))
        (liftA2 f g x) === (f <$> g <*> x)
    ]

prop_expect_monad :: TestTree
prop_expect_monad =
  testGroup
    "Monad laws"
    [ prop "Left Identity" $ do
        a <- forAll $ Gen.int (Range.linear 1 10)
        f <- forAll $ genFunc (Gen.int (Range.linear 1 10))
        let k = return . f :: Int -> E.Expect Int
            a' = return a :: E.Expect Int
        -- (a' >>= k) === k a
        return ()
    ]
