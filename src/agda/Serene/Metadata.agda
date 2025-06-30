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
module Serene.Metadata where

open import Agda.Builtin.Nat
open import Agda.Builtin.String

data Location : Set where
  At : Nat -> Nat -> Location
{-# COMPILE AGDA2HS Location #-}

data Metadata : Set where
  MkMetadata : String -> Location -> Metadata
{-# COMPILE AGDA2HS Metadata deriving (Show, Eq) #-}

record HasLocation {n} (a : Set n) : Set n where
  field
    location : a -> Location
open HasLocation {{...}} public
{-# COMPILE AGDA2HS HasLocation class #-}

record HasMetadata {n} (a : Set n) : Set n where
  field
    metadata : a -> Metadata
open HasMetadata {{...}} public
{-# COMPILE AGDA2HS HasMetadata class #-}

instance
  MetadataItSelf : ∀ {n} { a : Set n} -> HasMetadata Metadata
  metadata {{MetadataItSelf}} x = x
{-# COMPILE AGDA2HS MetadataItSelf #-}

instance
  MetadataLocation : ∀ {n} { a : Set n} -> HasLocation Metadata
  location ⦃ MetadataLocation ⦄ (MkMetadata x x₁) = x₁
{-# COMPILE AGDA2HS MetadataLocation #-}

-- metadataAt :: Text -> Int -> Int -> Metadata
-- metadataAt ns_ pos len = Metadata ns_ $ At pos len


-- absurdMetadata :: Metadata
-- absurdMetadata = Metadata "serene.internals" $ At 0 0
