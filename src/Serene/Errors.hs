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
module Serene.Errors where

import Serene.Metadata
import Text.Show qualified
import Prelude hiding (absurd)


{- | This data structure contains all the error types
of Serene as constructors.
-}
data ErrorType
  = Absurd
  | TODO
  | NoDefinition
  | Can'tResolveSymbol
  | Can'tCall
  | Can'tParse
  | ArityMismatch
  | TypeMismatch
  | NotImplemented
  | WrongNumberOfArguments
  deriving stock (Eq, Show)


data Error = forall m. (HasMetadata m) => Error !m !ErrorType !Text


instance Eq Error where
  (Error _ ty txt) == (Error _ ty' txt') = ty == ty' && txt == txt'


instance Show Error where
  show :: Error -> String
  show (Error _ t msg) = show t <> ": " <> toString msg


instance Exception Error
type ErrorList = NonEmpty Error


concatErrors :: ErrorList -> ErrorList -> ErrorList
concatErrors (x :| xs) (y :| ys) = x :| (xs ++ (y : ys))


newtype Result t = Result {getResult :: Either ErrorList t}


-- deriving stock (Eq)

failure :: (HasMetadata m) => m -> ErrorType -> Text -> Result a
failure m t msg = Result $ Left $ err :| []
  where
    err = Error m t msg


ok :: a -> Result a
ok = pure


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


-- mapResults :: (a -> Result b) -> [a] -> Result [b]
-- mapResults f = foldr reducer (ok [])
--   where
--     reducer x acc = do
--       e <- f x
--       fmap (e :) acc

mapResults :: (a -> Result b) -> [a] -> Result [b]
mapResults = mapM


instance (Show a) => Show (Result a) where
  show :: Result a -> String
  show r = case getResult r of
    Left e -> show e
    Right a -> show a
