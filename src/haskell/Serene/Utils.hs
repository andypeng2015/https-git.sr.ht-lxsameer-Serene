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
module Serene.Utils (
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


newtype Result t = Result {getResult :: Either ErrorList t}


-- deriving stock (Eq)

failure :: (HasMetadata m) => m -> ErrorType -> Text -> Result a
failure m t msg = Result $ Left $ err :| []
  where
    err = Error m t msg


ok :: a -> Result a
ok = pure
{-# INLINE ok #-}


absurd :: (HasMetadata m) => m -> Result a
absurd m = failure m Absurd "This should never happens."


todo :: (HasMetadata m) => m -> Text -> Result a
todo m msg = failure m TODO msg


instance Functor Result where
  fmap f (Result {getResult = Right t}) = Result $ Right $ f t
  fmap _ (Result {getResult = Left e}) = Result $ Left e


instance Applicative Result where
  pure x = Result $ Right x
  Result {getResult = Right f} <*> r' = fmap f r'
  Result {getResult = Left e} <*> Result {getResult = Left e'} = Result $ Left (concatErrors e e')
  Result {getResult = Left e} <*> _ = Result $ Left e


instance Monad Result where
  return = pure
  Result {getResult = Right r} >>= f = f r
  Result {getResult = Left e} >>= _ = Result $ Left e


mapResults :: (a -> Result b) -> [a] -> Result [b]
mapResults = mapM
{-# INLINE mapResults #-}


instance (Show a) => Show (Result a) where
  show :: Result a -> String
  show r = case getResult r of
    Left e -> show e
    Right a -> show a
