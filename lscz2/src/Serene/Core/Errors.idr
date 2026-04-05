{- Serene programming language
Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
-}
module Serene.Core.Errors

import Serene.Core.Metadata
import Data.List1

%default total

-- ------------------------------------------------------------------ --
-- ErrorType
-- ------------------------------------------------------------------ --
public export
data ErrorType
  = Absurd
  | TODO
  | NoDefinition
  | CantResolveSymbol
  | OutOfRangeIndex
  | CantCall
  | CantParse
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
  | EmptyParser
  | CyclicDependency
  | NotReady

public export
Eq ErrorType where
  Absurd                 == Absurd                 = True
  TODO                   == TODO                   = True
  NoDefinition           == NoDefinition           = True
  CantResolveSymbol      == CantResolveSymbol      = True
  OutOfRangeIndex        == OutOfRangeIndex        = True
  CantCall               == CantCall               = True
  CantParse              == CantParse              = True
  ArityMismatch          == ArityMismatch          = True
  TypeMismatch           == TypeMismatch           = True
  UnboundVariable        == UnboundVariable        = True
  UniverseLevelMismatch  == UniverseLevelMismatch  = True
  NotAType               == NotAType               = True
  InferenceFailure       == InferenceFailure       = True
  NotImplemented         == NotImplemented         = True
  WrongNumberOfArguments == WrongNumberOfArguments = True
  MalformedSpecialForm   == MalformedSpecialForm   = True
  MalformedPattern       == MalformedPattern       = True
  NoExpressionToMatch    == NoExpressionToMatch    = True
  NoMatchFound           == NoMatchFound           = True
  EmptyParser            == EmptyParser            = True
  CyclicDependency       == CyclicDependency       = True
  NotReady               == NotReady               = True
  _                      == _                      = False

public export
Show ErrorType where
  show Absurd                 = "Absurd"
  show TODO                   = "TODO"
  show NoDefinition           = "NoDefinition"
  show CantResolveSymbol      = "Can'tResolveSymbol"
  show OutOfRangeIndex        = "OutOfRangeIndex"
  show CantCall               = "Can'tCall"
  show CantParse              = "Can'tParse"
  show ArityMismatch          = "ArityMismatch"
  show TypeMismatch           = "TypeMismatch"
  show UnboundVariable        = "UnboundVariable"
  show UniverseLevelMismatch  = "UniverseLevelMismatch"
  show NotAType               = "NotAType"
  show InferenceFailure       = "InferenceFailure"
  show NotImplemented         = "NotImplemented"
  show WrongNumberOfArguments = "WrongNumberOfArguments"
  show MalformedSpecialForm   = "MalformedSpecialForm"
  show MalformedPattern       = "MalformedPattern"
  show NoExpressionToMatch    = "NoExpressionToMatch"
  show NoMatchFound           = "NoMatchFound"
  show EmptyParser            = "EmptyParser"
  show CyclicDependency       = "CyclicDependency"
  show NotReady               = "NotReady"

-- ------------------------------------------------------------------ --
-- Error
-- ------------------------------------------------------------------ --
||| A single error value.
|||
||| The metadata carrier `m` is existentially quantified — any type
||| satisfying 'HasMetadata' can be used at construction time.
public export
data Error : Type where
  MkError : HasMetadata m => m -> ErrorType -> String -> Error

public export
Eq Error where
  (MkError _ ty txt) == (MkError _ ty' txt') = ty == ty' && txt == txt'

public export
Show Error where
  show (MkError _ t msg) = "\{show t}:\{msg}"

-- ------------------------------------------------------------------ --
-- ErrorList
-- ------------------------------------------------------------------ --

public export
ErrorList : Type
ErrorList = List1 Error

||| Render an 'ErrorList' as a single human-readable string.
public export
showErrors : ErrorList -> String
showErrors (x ::: []) = show x
showErrors es         = foldl showErr "" es
  where
    showErr : String -> Error -> String
    showErr acc e = "\{acc} > \{show e}"

||| Concatenate two 'ErrorList' values into one, preserving order.
public export
concatErrors : ErrorList -> ErrorList -> ErrorList
concatErrors (x ::: xs) (y ::: ys) = x ::: (xs ++ (y :: ys))
