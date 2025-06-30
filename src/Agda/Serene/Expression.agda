module Serene.Expression where

open import Agda.Builtin.Nat
open import Agda.Builtin.List
open import Haskell.Prelude

data SType : Set where
  TAtom : SType
  TList : SType
  TUniverse : Nat -> SType
  TString : SType
  TFn : List SType -> SType
  TUnit : SType
  TQuote : SType
  TQuasiQuote : SType
  TVector : List SType -> SType
  TPlaceholder : SType

--agda2hs pragmas
{-# COMPILE AGDA2HS SType #-}
