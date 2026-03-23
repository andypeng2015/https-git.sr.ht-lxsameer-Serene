{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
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
  | OutOfRangeIndex
  | Can'tCall
  | Can'tParse
  | ArityMismatch
  | TypeMismatch
  | UnboundVariable
  | UniverseLevelMismatch
  | NotAType
  | InferenceFailure
  | NotImplemented
  | WrongNumberOfArguments
  | MalformedSpecialForm
  | MalformedPattern
  | NoExpressionToMatch
  | NoMatchFound
  deriving stock (Eq, Show)


data Error = forall m. (HasMetadata m) => Error !m !ErrorType !Text


instance Eq Error where
  (Error _ ty txt) == (Error _ ty' txt') = ty == ty' && txt == txt'


instance Show Error where
  show :: Error -> String
  show (Error _ t msg) = show t <> ": " <> toString msg


instance Exception Error
type ErrorList = NonEmpty Error


showErrors :: ErrorList -> Text
showErrors (x :| []) = show x
showErrors es = foldl' showErr "" es
  where
    showErr :: Text -> Error -> Text
    showErr acc e = acc <> " > " <> show e


concatErrors :: ErrorList -> ErrorList -> ErrorList
concatErrors (x :| xs) (y :| ys) = x :| (xs ++ (y : ys))
