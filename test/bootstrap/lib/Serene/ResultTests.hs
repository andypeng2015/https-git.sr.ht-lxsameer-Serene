{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Serene.ResultTests where

import Control.Monad.Reader
import Serene.Errors
import Serene.Metadata
import Serene.Result
import Test.Tasty
import Test.Tasty.HUnit


data Env = Env {getVal :: Int}


resultTests :: TestTree
resultTests =
  testGroup
    "ResultT"
    [ testCase "MonadIO support" $
        let (a :: ResultIO Int) = return 4
         in do
              res <- runResultT $ fmap (+ 1) a
              case res of
                Right x -> x @=? 5
                _ -> assertFailure "Should not happen",
      testCase "lift from ReaderT works" $
        let comp :: ResultT (Reader Int) Int
            comp = lift $ ask
            result = runIdentity $ runReaderT (runResultT comp) (123)
         in result @?= Right 123,
      testCase "liftIO works" $
        let comp :: ResultIO Int
            comp = do
              x <- liftIO (pure 99)
              pure (x + 1)
         in do
              res <- runResultT comp
              res @?= Right 100,
      testCase "failure short-circuits transformer stack" $
        let comp :: ResultT (Reader Env) Int
            comp = do
              _ <- failureT absurdMetadata Absurd "fail early"
              lift $ asks getVal
            result = runIdentity $ runReaderT (runResultT comp) (Env 42)
         in case result of
              Left (e :| []) -> show e @?= "Absurd: fail early"
              _ -> assertFailure "Expected short-circuit failure",
      testCase "MonadReader instance (ask + local)" $
        let comp :: ResultT (Reader Env) Int
            comp = do
              a <- asks getVal
              b <- local (\_ -> Env 200) $ asks getVal
              pure (a + b)
            result = runIdentity $ runReaderT (runResultT comp) (Env 100)
         in result @?= Right 300
    ]
