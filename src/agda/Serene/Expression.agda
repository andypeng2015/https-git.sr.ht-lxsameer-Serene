-- Serene programming language
-- Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <https://www.gnu.org/licenses/>.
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
