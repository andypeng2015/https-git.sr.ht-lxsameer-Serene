{-# LANGUAGE DataKinds #-}
{-# LANGUAGE ImportQualifiedPost #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable

This module provides a wrapper for the different Error
types.
-}
module Serene.Result (
  module Serene.Errors,
  Result (..),
  failure,
  ok,
  absurd,
  todo,
  mapResults,
) where

import Serene.Errors
import Serene.Metadata
import Text.Show qualified
import Prelude hiding (absurd)


newtype ResultT m a = ResultT {runResult :: m (Either ErrorList a)}


instance (Functor m) => Functor (ResultT m) where
  -- Use fmap of inner Either
  fmap f (ResultT {runResult = r}) = ResultT $ fmap (fmap f) r


instance (Monad m) => Applicative (ResultT m) where
  pure = ResultT . pure . Right
  (ResultT {runResult = f}) <*> (ResultT {runResult = r}) = ResultT $ do
    f' <- f
    r' <- r
    case f' of
      Right g -> pure $ fmap g r'
      Left e -> case r' of
        Left e' -> pure $ Left $ concatErrors e e'
        _otherwise -> pure $ Left e


instance (Monad m) => Monad (ResultT m) where
  return = pure
  ResultT ma >>= f = ResultT $ do
    ea <- ma
    case ea of
      Left e -> return $ Left e
      Right a -> runResult (f a)


type Result a = ResultT Identity a


-- newtype Result t = Result {getResult :: Either ErrorList t}

failure :: (HasMetadata m) => m -> ErrorType -> Text -> Result a
failure m t msg = ResultT . pure $ Left $ err :| []
  where
    err = Error m t msg


ok :: a -> Result a
ok = pure
{-# INLINE ok #-}


absurd :: (HasMetadata m) => m -> Result a
absurd m = failure m Absurd "This should never happens."


todo :: (HasMetadata m) => m -> Text -> Result a
todo m = failure m TODO


-- instance Functor Result where
--   fmap f (Result {getResult = Right t}) = Result $ Right $ f t
--   fmap _ (Result {getResult = Left e}) = Result $ Left e

-- instance Applicative Result where
--   pure x = Result $ Right x
--   Result {getResult = Right f} <*> r' = fmap f r'
--   Result {getResult = Left e} <*> Result {getResult = Left e'} = Result $ Left (concatErrors e e')
--   Result {getResult = Left e} <*> _ = Result $ Left e

-- instance Monad Result where
--   return = pure
--   Result {getResult = Right r} >>= f = f r
--   Result {getResult = Left e} >>= _ = Result $ Left e

mapResults :: (a -> Result b) -> [a] -> Result [b]
mapResults = mapM
{-# INLINE mapResults #-}

-- instance (Show a) => Show (Result a) where
--   show :: Result a -> String
--   show r = case getResult r of
--     Left e -> show e
--     Right a -> show a
