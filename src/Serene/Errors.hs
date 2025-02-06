{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable

This module provides a wrapper for the different Error
types.
-}
module Serene.Errors where

import Text.Show qualified
import Prelude hiding (absurd)


{- | This data structure contains all the error types
of Serene as constructors.
-}
data ErrorType
  = Can'tResolveSymbol
  | Can'tCall
  | TypeMismatch
  | NotImplemented
  | WrongNumberOfArguments
  | Absurd
  deriving stock (Eq, Show)


data Error = Error !ErrorType !Text
  deriving stock (Eq)


instance Show Error where
  show :: Error -> String
  show (Error t msg) = show t <> ": " <> toString msg


instance Exception Error
type ErrorList = NonEmpty Error


concatErrors :: ErrorList -> ErrorList -> ErrorList
concatErrors (x :| xs) (y :| ys) = x :| (xs ++ (y : ys))


newtype Result t = Result {getResult :: Either ErrorList t}
  deriving stock (Eq)


failure :: ErrorType -> Text -> Result a
failure t msg = Result $ Left $ err :| []
  where
    err = Error t msg


ok :: a -> Result a
ok = pure


absurd :: Result a
absurd = failure Absurd "This should never happens."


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


foldResults :: (a -> Result b) -> [a] -> Result [b]
foldResults f = foldl' reducer (ok [])
  where
    reducer acc x = do
      e <- f x
      fmap (e :) acc


instance (Show a) => Show (Result a) where
  show :: Result a -> String
  show r = case getResult r of
    Left e -> show e
    Right a -> show a
